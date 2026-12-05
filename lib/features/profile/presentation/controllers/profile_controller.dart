import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:astro_user/features/astrologers/data/datasources/astrologer_service.dart';
import '../../../../core/utils/custom_snackbar.dart';
import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/core/services/storage/shared_prefs.dart';
import 'package:astro_user/features/auth/presentation/controllers/auth_controller.dart';
import 'package:astro_user/features/auth/data/datasources/auth_service.dart';
import 'package:astro_user/features/profile/domain/usecases/get_plan_by_id_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/update_profile_photo_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/get_profile_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/update_profile_in_app_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/get_following_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/get_plans_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/upgrade_plan_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/verify_upgrade_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/submit_feedback_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/get_about_us_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/get_customer_support_usecase.dart';
import 'package:astro_user/features/profile/domain/usecases/submit_contact_us_usecase.dart';
import 'package:astro_user/features/profile/data/models/plan_model.dart';

import '../../../auth/data/models/user_model.dart';

class ProfileController extends GetxController {
  final UpdateProfilePhotoUseCase _updateProfilePhotoUseCase;
  final GetProfileUseCase _getProfileUseCase;
  final UpdateProfileInAppUseCase _updateProfileInAppUseCase;
  final GetFollowingUseCase _getFollowingUseCase;
  final GetPlansUseCase _getPlansUseCase;
  final GetPlanByIdUseCase _getPlanByIdUseCase;
  final UpgradePlanUseCase _upgradePlanUseCase;
  final VerifyUpgradeUseCase _verifyUpgradeUseCase;
  final SubmitFeedbackUseCase _submitFeedbackUseCase;
  final GetAboutUsUseCase _getAboutUsUseCase;
  final GetCustomerSupportUseCase _getCustomerSupportUseCase;
  final SubmitContactUsUseCase _submitContactUsUseCase;

  ProfileController({
    required UpdateProfilePhotoUseCase updateProfilePhotoUseCase,
    required GetProfileUseCase getProfileUseCase,
    required UpdateProfileInAppUseCase updateProfileInAppUseCase,
    required GetFollowingUseCase getFollowingUseCase,
    required GetPlansUseCase getPlansUseCase,
    required GetPlanByIdUseCase getPlanByIdUseCase,
    required UpgradePlanUseCase upgradePlanUseCase,
    required VerifyUpgradeUseCase verifyUpgradeUseCase,
    required SubmitFeedbackUseCase submitFeedbackUseCase,
    required GetAboutUsUseCase getAboutUsUseCase,
    required GetCustomerSupportUseCase getCustomerSupportUseCase,
    required SubmitContactUsUseCase submitContactUsUseCase,
  })
      : _updateProfilePhotoUseCase = updateProfilePhotoUseCase,
        _getProfileUseCase = getProfileUseCase,
        _updateProfileInAppUseCase = updateProfileInAppUseCase,
        _getFollowingUseCase = getFollowingUseCase,
        _getPlansUseCase = getPlansUseCase,
        _getPlanByIdUseCase = getPlanByIdUseCase,
        _upgradePlanUseCase = upgradePlanUseCase,
        _verifyUpgradeUseCase = verifyUpgradeUseCase,
        _submitFeedbackUseCase = submitFeedbackUseCase,
        _getAboutUsUseCase = getAboutUsUseCase,
        _getCustomerSupportUseCase = getCustomerSupportUseCase,
        _submitContactUsUseCase = submitContactUsUseCase;

  final isLoading = false.obs;
  final RxList<dynamic> followingList = <dynamic>[].obs;
  final RxList<dynamic> blockedList = <dynamic>[].obs;
  final RxList<PlanModel> plans = <PlanModel>[].obs;
  final Rx<PlanModel?> selectedPlan = Rx<PlanModel?>(null);
  PlanModel? activePlan;

  Future<UserModel?> getProfileData(int id) async {
    try {
      isLoading.value = true;
      final user = await _getProfileUseCase.execute(id);
      return user;
    } catch (e) {
      print('Error fetching profile: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateProfilePhoto(XFile imageFile) async {
    try {
      isLoading.value = true;
      final updatedUser = await _updateProfilePhotoUseCase.execute(imageFile);

      if (updatedUser != null) {
        await _syncUser(updatedUser);
        CustomSnackbar.showSuccess('Profile photo updated successfully');
      } else {
        CustomSnackbar.showError('Failed to update profile photo');
      }
    } catch (e) {
      CustomSnackbar.showError(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateProfileInApp(Map<String, dynamic> data) async {
    try {
      isLoading.value = true;
      final updatedUser = await _updateProfileInAppUseCase.execute(data);

      if (updatedUser != null) {
        await _syncUser(updatedUser);
        Get.back();
        CustomSnackbar.showSuccess('Profile updated successfully');
        return true;
      } else {
        CustomSnackbar.showError('Failed to update profile');
        return false;
      }
    } catch (e) {
      CustomSnackbar.showError(e.toString());
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _syncUser(UserModel updatedUser) async {
    final authController = Get.find<AuthController>();
    print('_syncUser: planId=${updatedUser.planId}, isMatrimony=${updatedUser.isMatrimony}');
    authController.currentUser.value = updatedUser;
    await Get.find<AuthService>().saveUserInfo(updatedUser);
    
    // Store user data in SharedPreferences
    SharedPrefs.setInt('user_id', updatedUser.id);
    SharedPrefs.setString('user_name', updatedUser.name);
    SharedPrefs.setString('user_mobile', updatedUser.mobile);
    SharedPrefs.setBool('profile_completed', updatedUser.profileCompleted);
    SharedPrefs.setBool('isMatrimony', updatedUser.isMatrimony);
    if (updatedUser.planId != null) {
      SharedPrefs.setInt('plan_id', updatedUser.planId!);
    }
    if (updatedUser.planStartedAt != null) {
      SharedPrefs.setString('plan_started_at', updatedUser.planStartedAt!);
    }
    if (updatedUser.planExpiresAt != null) {
      SharedPrefs.setString('plan_expires_at', updatedUser.planExpiresAt!);
    }
  }

  Future<void> fetchFollowing() async {
    try {
      isLoading.value = true;
      final result = await _getFollowingUseCase.execute();
      if (result.isSuccess && result.body != null) {
        final data = result.body as Map<String, dynamic>;
        final following = data['following'] as List? ?? [];
        followingList.assignAll(following);
      }
    } catch (e) {
      print('Error fetching following: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchBlocked({bool showLoader = true}) async {
    try {
      if (showLoader) isLoading.value = true;
      final astrologerService = Get.find<AstrologerService>();
      final result = await astrologerService.getBlockedAstrologers();
      if (result.isSuccess && result.body != null) {
        final data = result.body as Map<String, dynamic>;
        final blocked = data['blocked_astrologers'] as List? ?? data['data'] as List? ?? [];
        blockedList.assignAll(blocked);
      }
    } catch (e) {
      print('Error fetching blocked: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchPlans() async {
    try {
      isLoading.value = true;
      final result = await _getPlansUseCase.execute();
      if (result.isSuccess && result.body != null) {
        final data = result.body as Map<String, dynamic>;
        final plansList = data['plans'] as List?;
        if (plansList != null) {
          plans.assignAll(plansList.map((e) =>
              PlanModel.fromJson(e as Map<String, dynamic>)).toList());
        }
        activePlan = data['active_plan'] != null ? PlanModel.fromJson(
            data['active_plan'] as Map<String, dynamic>) : null;
      }
    } catch (e) {
      print('Error fetching plans: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchPlanById(int id) async {
    try {
      isLoading.value = true;
      final result = await _getPlanByIdUseCase.execute(id);
      if (result.isSuccess && result.body != null) {
        final data = result.body as Map<String, dynamic>;
        // The plan data is inside the 'data' field
        if (data.containsKey('data')) {
          selectedPlan.value =
              PlanModel.fromJson(data['data'] as Map<String, dynamic>);
        } else {
          selectedPlan.value = PlanModel.fromJson(data);
        }
      }
    } catch (e) {
      print('Error fetching plan: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshProfile() async {
    try {
      isLoading.value = true;
      final authController = Get.find<AuthController>();
      final userId = authController.currentUser.value?.id ?? 0;
      final updatedUser = await _getProfileUseCase.execute(userId);
      if (updatedUser != null) {
        await _syncUser(updatedUser);
      }
    } catch (e) {
      print('Error refreshing profile: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<ResponseModel> upgradePlan(int planId) async {
    try {
      isLoading.value = true;
      final result = await _upgradePlanUseCase.execute(planId);
      return result;
    } catch (e) {
      print('Error upgrading plan: $e');
      return ResponseModel(
          isSuccess: false, message: e.toString(), statusCode: 500);
    } finally {
      isLoading.value = false;
    }
  }

  Future<ResponseModel> verifyUpgrade({
    required String providerOrderId,
    required String providerPaymentId,
    required String signature,
  }) async {
    try {
      isLoading.value = true;
      final result = await _verifyUpgradeUseCase.execute(
        providerOrderId: providerOrderId,
        providerPaymentId: providerPaymentId,
        signature: signature,
      );
      
      // Refresh profile after successful upgrade
      if (result.isSuccess) {
        await refreshProfile();
      }
      
      return result;
    } catch (e) {
      print('Error verifying upgrade: $e');
      return ResponseModel(
          isSuccess: false, message: e.toString(), statusCode: 500);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> submitFeedback(int rating, String comment) async {
    try {
      isLoading.value = true;
      final result = await _submitFeedbackUseCase.execute(rating, comment);
      if (result.isSuccess) {
        Get.back();
        CustomSnackbar.showSuccess('Thank you! Your feedback has been submitted.');
      } else {
        CustomSnackbar.showError(result.message ?? 'Failed to submit feedback');
      }
    } catch (e) {
      CustomSnackbar.showError(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<String?> fetchAboutUs() async {
    try {
      isLoading.value = true;
      final result = await _getAboutUsUseCase.execute();
      if (result.isSuccess && result.body != null) {
        final body = result.body;
        print('AboutUs Body: $body');
        
        dynamic findContent(dynamic obj) {
          if (obj is Map) {
            if (obj.containsKey('content') && obj['content'] != null) {
              return obj['content'];
            }
            for (var value in obj.values) {
              final found = findContent(value);
              if (found != null) return found;
            }
          } else if (obj is List) {
            for (var item in obj) {
              final found = findContent(item);
              if (found != null) return found;
            }
          }
          return null;
        }

        final content = findContent(body);
        if (content != null) return content.toString();
        
        // Final fallback
        if (body is Map && body.containsKey('data')) {
           return body['data'].toString();
        }
        return body.toString();
      }
      return null;
    } catch (e) {
      print('Error fetching about us: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  Future<String?> fetchCustomerSupport() async {
    try {
      isLoading.value = true;
      final result = await _getCustomerSupportUseCase.execute();
      if (result.isSuccess && result.body != null) {
        final body = result.body;
        
        dynamic findContent(dynamic obj) {
          if (obj is Map) {
            if (obj.containsKey('content') && obj['content'] != null) {
              return obj['content'];
            }
            for (var value in obj.values) {
              final found = findContent(value);
              if (found != null) return found;
            }
          } else if (obj is List) {
            for (var item in obj) {
              final found = findContent(item);
              if (found != null) return found;
            }
          }
          return null;
        }

        final content = findContent(body);
        return content?.toString();
      }
      return null;
    } catch (e) {
      print('Error fetching customer support: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  Future<String?> submitContactUs({
    required String name,
    required String email,
    required String phone,
    required String message,
  }) async {
    try {
      isLoading.value = true;
      final result = await _submitContactUsUseCase.execute(
        name: name,
        email: email,
        phone: phone,
        message: message,
      );
      if (result.isSuccess) {
        return result.message.isNotEmpty
            ? result.message
            : 'Thank you for contacting us. We have received your query and will get back to you soon.';
      }
      final errorMessage = (result.errors != null && result.errors!.isNotEmpty)
          ? (result.errors!.first.message ?? result.message)
          : result.message;
      CustomSnackbar.showError(
        errorMessage.isNotEmpty ? errorMessage : 'Failed to send your message.',
      );
      return null;
    } catch (e) {
      CustomSnackbar.showError('Failed to send your message. Please try again.');
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}