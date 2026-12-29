import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:astro_user/core/utils/custom_snackbar.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/features/auth/data/models/user_model.dart';
import 'package:astro_user/routes/route_helper.dart';
import 'package:astro_user/features/language/presentation/controllers/localization_controller.dart';
import 'package:astro_user/features/auth/data/datasources/auth_service.dart';
import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/core/services/websocket/websocket_service.dart';
import 'package:astro_user/core/services/fcm_notification_service.dart';
import 'package:astro_user/core/services/permissions/app_permission_service.dart';
import 'package:astro_user/core/services/foreground_task_service.dart';


class AuthController extends GetxController {
  final LoginUseCase _loginUseCase;
  final RegisterUseCase _registerUseCase;
  final VerifyOtpUseCase _verifyOtpUseCase;
  final LogoutUseCase _logoutUseCase;
  final CheckLoginStatusUseCase _checkLoginStatusUseCase;
  final GetUserInfoUseCase _getUserInfoUseCase;
  final SendOtpUseCase _sendOtpUseCase;
  final ResendOtpUseCase _resendOtpUseCase;
  final UpdateProfileUseCase _updateProfileUseCase;
  final DeleteAccountUseCase _deleteAccountUseCase;


  AuthController({
    required LoginUseCase loginUseCase,
    required RegisterUseCase registerUseCase,
    required VerifyOtpUseCase verifyOtpUseCase,
    required LogoutUseCase logoutUseCase,
    required CheckLoginStatusUseCase checkLoginStatusUseCase,
    required GetUserInfoUseCase getUserInfoUseCase,
    required SendOtpUseCase sendOtpUseCase,
    required ResendOtpUseCase resendOtpUseCase,
    required UpdateProfileUseCase updateProfileUseCase,
    required DeleteAccountUseCase deleteAccountUseCase,
  })  : _loginUseCase = loginUseCase,
        _registerUseCase = registerUseCase,
        _verifyOtpUseCase = verifyOtpUseCase,
        _logoutUseCase = logoutUseCase,
        _checkLoginStatusUseCase = checkLoginStatusUseCase,
        _getUserInfoUseCase = getUserInfoUseCase,
        _sendOtpUseCase = sendOtpUseCase,
        _resendOtpUseCase = resendOtpUseCase,
        _updateProfileUseCase = updateProfileUseCase,
        _deleteAccountUseCase = deleteAccountUseCase;


  final isLoading = false.obs;
  final isSendingOtp = false.obs;
  final isVerifyingOtp = false.obs;
  bool _hasVerifiedOtpSuccess = false;
  final loginError = ''.obs;
  final otpError = ''.obs;
  final currentMobile = ''.obs;
  Rx<UserModel?> currentUser = Rx<UserModel?>(null);

  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final mobileController = TextEditingController();
  final otpController = TextEditingController();
  final selectedGender = ''.obs;

  Timer? _resendTimer;
  final resendTimerSeconds = 30.obs;
  final canResendOtp = false.obs;

  Timer? _sendOtpCooldownTimer;
  final sendOtpCooldownSeconds = 0.obs;

  void startSendOtpCooldown(int seconds) {
    _sendOtpCooldownTimer?.cancel();
    sendOtpCooldownSeconds.value = seconds;
    _sendOtpCooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (sendOtpCooldownSeconds.value > 0) {
        sendOtpCooldownSeconds.value--;
        if (sendOtpCooldownSeconds.value > 0) {
          loginError.value =
              'Please wait ${sendOtpCooldownSeconds.value} seconds before requesting a new OTP.';
        } else {
          loginError.value = '';
        }
      } else {
        timer.cancel();
      }
    });
  }

  int? _extractWaitSeconds(String message) {
    final match = RegExp(r'(\d+)\s*(?:second|sec|s)\b', caseSensitive: false)
        .firstMatch(message);
    if (match != null) {
      return int.tryParse(match.group(1) ?? '');
    }
    return null;
  }

  String _friendlyAuthError(String raw, {int? waitSeconds}) {
    final cleaned = raw.replaceAll('Exception: ', '').trim();
    final lower = cleaned.toLowerCase();

    if (waitSeconds != null && waitSeconds > 0) {
      return 'Too many attempts. Please wait $waitSeconds seconds and try again.';
    }
    if (lower.contains('too many') || lower.contains('429')) {
      return 'Too many OTP requests. Please wait a moment and try again.';
    }
    if (lower.contains('no internet') || lower.contains('connection error') || lower.contains('socket')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (lower.contains('timeout')) {
      return 'The server is taking too long to respond. Please try again.';
    }
    if (lower.contains('failed after retries') || lower.contains('bad response') || lower.contains('dioexception')) {
      return 'We could not reach the server right now. Please try again.';
    }
    if (lower.contains('server error')) {
      return 'Something went wrong on our side. Please try again shortly.';
    }
    if (cleaned.isEmpty || lower == 'something went wrong') {
      return 'Unable to complete your request. Please try again.';
    }
    return cleaned;
  }

  void clearLoginError() {
    if (loginError.value.isNotEmpty) loginError.value = '';
  }

  void startResendTimer() {
    _resendTimer?.cancel();
    resendTimerSeconds.value = 30;
    canResendOtp.value = false;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (resendTimerSeconds.value > 0) {
        resendTimerSeconds.value--;
      } else {
        canResendOtp.value = true;
        timer.cancel();
      }
    });
  }

  void cancelResendTimer() {
    _resendTimer?.cancel();
  }

  @override
  void onInit() {
    super.onInit();
    checkLoginStatus();
  }

  @override
  void onClose() {
    _resendTimer?.cancel();
    _sendOtpCooldownTimer?.cancel();
    super.onClose();
  }

  Future<void> checkLoginStatus() async {
    final isLoggedIn = await _checkLoginStatusUseCase.execute();
    if (isLoggedIn) {
      final user = await _getUserInfoUseCase.execute();
      if (user != null) currentUser.value = user;
    }
  }

  Future<void> signup() async {
    if (!formKey.currentState!.validate()) return;

    try {
      isLoading.value = true;
      final user = await _registerUseCase.execute(
        nameController.text.trim(),
        mobileController.text.trim(),
      );

      if (user != null) {
        currentUser.value = user;
        currentMobile.value = mobileController.text.trim();
        startResendTimer();
        Get.toNamed(RouteHelper.getOtpRoute());
        Future.delayed(const Duration(milliseconds: 300), () {
          CustomSnackbar.showSuccess('OTP sent to your mobile number');
        });
      } else {
        CustomSnackbar.showError('Signup failed. Please try again.');
      }
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      CustomSnackbar.showError(errorMsg.isNotEmpty ? errorMsg : 'Signup failed. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> login() async {
    if (isSendingOtp.value || isLoading.value) return;
    if (sendOtpCooldownSeconds.value > 0) {
      loginError.value =
          'Please wait ${sendOtpCooldownSeconds.value} seconds before requesting a new OTP.';
      return;
    }

    final mobile = mobileController.text.trim();
    if (mobile.isEmpty) {
      loginError.value = 'Please enter mobile number';
      return;
    }
    if (mobile.length != 10 || !RegExp(r'^[0-9]+$').hasMatch(mobile)) {
      loginError.value = 'Please enter valid 10-digit mobile number';
      return;
    }

    clearLoginError();

    isSendingOtp.value = true;
    try {
      isLoading.value = true;

      final responseModel = await _sendOtpUseCase.execute(mobile);

      if (responseModel != null) {
        currentMobile.value = mobile;
        _hasVerifiedOtpSuccess = false;
        isVerifyingOtp.value = false;
        otpError.value = '';
        otpController.clear();
        startResendTimer();
        Get.toNamed(RouteHelper.getOtpRoute());
        Future.delayed(const Duration(milliseconds: 300), () {
          CustomSnackbar.showSuccess('OTP sent successfully');
        });
      } else {
        loginError.value = 'Failed to send OTP. Please try again.';
      }
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      final waitSec = _extractWaitSeconds(errorMsg);
      if (waitSec != null && waitSec > 0) {
        startSendOtpCooldown(waitSec);
      }
      loginError.value = _friendlyAuthError(errorMsg, waitSeconds: waitSec);
    } finally {
      isLoading.value = false;
      isSendingOtp.value = false;
    }
  }

  Future<void> resendOtp() async {
    if (isSendingOtp.value || isVerifyingOtp.value || isLoading.value) return;
    if (!canResendOtp.value && resendTimerSeconds.value > 0) return;

    isSendingOtp.value = true;
    try {
      isLoading.value = true;
      otpError.value = '';

      final responseModel = await _resendOtpUseCase.execute(currentMobile.value);

      if (responseModel != null) {
        CustomSnackbar.showSuccess('OTP resent successfully');
        startResendTimer();
      } else {
        otpError.value = 'Failed to resend OTP. Please try again.';
      }
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      final waitSec = _extractWaitSeconds(errorMsg);
      if (waitSec != null && waitSec > 0) {
        _resendTimer?.cancel();
        resendTimerSeconds.value = waitSec;
        canResendOtp.value = false;
        _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (resendTimerSeconds.value > 0) {
            resendTimerSeconds.value--;
          } else {
            canResendOtp.value = true;
            timer.cancel();
          }
        });
      }
      otpError.value = _friendlyAuthError(errorMsg, waitSeconds: waitSec);
    } finally {
      isLoading.value = false;
      isSendingOtp.value = false;
    }
  }

  Future<void> verifyOtp() async {
    if (isVerifyingOtp.value || _hasVerifiedOtpSuccess || isLoading.value) return;
    if (otpController.text.trim().length != 4) {
      otpError.value = 'Please enter valid 4-digit OTP';
      return;
    }

    isVerifyingOtp.value = true;
    try {
      isLoading.value = true;
      otpError.value = '';

      final user = await _verifyOtpUseCase.execute(
        currentMobile.value, // populated from login() or signup()
        otpController.text.trim(),
      );

      if (user != null) {
        _hasVerifiedOtpSuccess = true;
        currentUser.value = user;
        otpController.clear();
        _resendTimer?.cancel();

        CustomSnackbar.showSuccess('OTP Verified!');

        if (user.profileCompleted == true) {
          Get.find<WebSocketService>().connect(isExplicitUserLogin: true);
          FCMNotificationService.registerDeviceToken(null);
          final hasPerms =
              await AppPermissionService.areStartupPermissionsGranted();
          Get.offAllNamed(
            hasPerms
                ? RouteHelper.getDashboardRoute()
                : RouteHelper.getPermissionRoute(),
          );
        } else {
          Get.find<WebSocketService>().connect(isExplicitUserLogin: true);
          FCMNotificationService.registerDeviceToken(null);
          Get.offAllNamed(RouteHelper.getRegistrationSuccessRoute());
        }
      } else {
        otpError.value = 'Invalid OTP or Verification Failed.';
      }
    } catch (e) {
      otpError.value = _friendlyAuthError(e.toString());
    } finally {
      isLoading.value = false;
      if (!_hasVerifiedOtpSuccess) {
        isVerifyingOtp.value = false;
      }
    }
  }

  Future<void> updateProfile({
    required DateTime dob,
    required TimeOfDay tob,
    required String placeOfBirth,
    double? latitude,
    double? longitude,
  }) async {
    try {
      isLoading.value = true;
      final userId = currentUser.value?.id;
      if (userId == null) {
        CustomSnackbar.showError('User session invalid');
        return;
      }

      final dobString = "${dob.year}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}";
      final tobString = "${tob.hour.toString().padLeft(2, '0')}:${tob.minute.toString().padLeft(2, '0')}";
      
      final localizationController = Get.find<LocalizationController>();
      final String selectedLang = localizationController.languages[localizationController.selectedIndex].languageName;

      final Map<String, dynamic> data = {
        "name": nameController.text.trim(),
        "gender": selectedGender.value,
        "date_of_birth": dobString,
        "time_of_birth": tobString,
        "place_of_birth": placeOfBirth,
        "languages": [selectedLang],
        if (latitude != null) "latitude": latitude,
        if (longitude != null) "longitude": longitude,
      };

      final updatedUser = await _updateProfileUseCase.execute(userId, data);
      
      if (updatedUser != null) {
        currentUser.value = updatedUser;
        await Get.find<AuthService>().saveUserInfo(updatedUser);
        
        // Ensure WebSocket is connected for new users after profile completes
        try {
          Get.find<WebSocketService>().connect();
          FCMNotificationService.registerDeviceToken(null);
        } catch (e) {
          print('WebSocket connection error after profile update: $e');
        }

        CustomSnackbar.showSuccess('Profile updated successfully');
        final hasPerms =
            await AppPermissionService.areStartupPermissionsGranted();
        Get.offAllNamed(
          hasPerms
              ? RouteHelper.getDashboardRoute()
              : RouteHelper.getPermissionRoute(),
        );
      } else {
        CustomSnackbar.showError('Failed to update profile');
      }
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      CustomSnackbar.showError(errorMsg.isNotEmpty ? errorMsg : 'Failed to update profile');
    } finally {
       isLoading.value = false;
    }
  }

  Future<void> logout() async {
    try {
      isLoading.value = true;
      print('AuthController.logout() called');
      try {
        await FCMNotificationService.removeDeviceToken();
      } catch (_) {}
      final response = await _logoutUseCase.execute();
      
      currentUser.value = null;
      currentMobile.value = '';
      mobileController.clear();
      otpController.clear();
      nameController.clear();
      
      try {
        Get.find<WebSocketService>().disconnect();
        ForegroundTaskService.stopService();
      } catch (_) {}
      await Get.find<AuthService>().clearUserInfo();

      Get.offAllNamed(RouteHelper.getLoginRoute());
      
      Future.delayed(const Duration(milliseconds: 300), () {
        CustomSnackbar.showSuccess('Logged out successfully');
      });
    } catch (e) {
      print('Logout error: $e');
      currentUser.value = null;
      try {
        await Get.find<AuthService>().clearUserInfo();
      } catch (_) {}
      Get.offAllNamed(RouteHelper.getLoginRoute());
    } finally {
      isLoading.value = false;
    }
  }


  Future<void> deleteAccount() async {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_forever_rounded, color: Colors.red, size: 32),
              ),
              const SizedBox(height: 20),
              AppText('Delete Account'.tr,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2E1A47),
              ),
              const SizedBox(height: 12),
              AppText('Are you sure you want to delete your account? This action cannot be undone and all your data will be permanently removed.'.tr,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: BorderSide(color: Colors.grey[300]!),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: AppText('Cancel'.tr, fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[600]),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Get.back(); // Close dialog
                        try {
                          isLoading.value = true;
                          final response = await _deleteAccountUseCase.execute();
                          
                          if (response.isSuccess) {
                            currentUser.value = null;
                            currentMobile.value = '';
                            mobileController.clear();
                            otpController.clear();
                            nameController.clear();
                            
                            Get.find<WebSocketService>().disconnect();
                            ForegroundTaskService.stopService();
                            
                            Get.offAllNamed(RouteHelper.getLoginRoute());
                            
                            Future.delayed(const Duration(milliseconds: 300), () {
                              CustomSnackbar.showSuccess(response.message ?? 'Account deleted successfully');
                            });
                          } else {
                            CustomSnackbar.showError(response.message ?? 'Failed to delete account');
                          }
                        } catch (e) {
                          print('Delete account error: $e');
                          CustomSnackbar.showError('An error occurred during account deletion');
                        } finally {
                          isLoading.value = false;
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: Colors.red,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: AppText('Delete'.tr, fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? validateName(String? value) {

    if (value == null || value.isEmpty) {
      return 'Please enter your name';
    }
    return null;
  }

  String? validateMobile(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your mobile number';
    }
    if (value.length != 10 || !RegExp(r'^[0-9]+$').hasMatch(value)) {
      return 'Please enter a valid 10-digit mobile number';
    }
    return null;
  }
}


class LoginUseCase {
  final AuthService _authService;

  LoginUseCase(this._authService);

  Future<UserModel?> execute(String mobile) async {
    final response = await _authService.login(mobile);
    if (response.isSuccess && response.body != null) {
      return UserModel.fromJson(response.body);
    } else {
      throw Exception(response.message);
    }
  }
}


class VerifyOtpUseCase {
  final AuthService _authService;

  VerifyOtpUseCase(this._authService);

  Future<UserModel?> execute(String mobile, String otp) async {
    final response = await _authService.verifyOtp(mobile, otp);
    if (response.isSuccess && response.body != null) {
      try {
        final Map<String, dynamic> bodyMap = response.body as Map<String, dynamic>;
        final Map<String, dynamic> userJson = bodyMap['user'] ?? bodyMap;
        final token = response.token ?? '';
        
        final userModel = UserModel.fromJson(userJson);
        
        if (token.isNotEmpty) {
          await _authService.saveUserToken(token);
        }
        
        if (userModel.profileCompleted == true) {
          await _authService.saveUserInfo(userModel);
        }
        
        return userModel;
      } catch (e) {
        print('Error parsing VerifyOtpResponse: $e');
        throw Exception('Failed to parse response');
      }
    } else {
      throw Exception(response.message);
    }
  }
}



class LogoutUseCase {
  final AuthService _authService;

  LogoutUseCase(this._authService);

  Future<ResponseModel> execute() async {
    return await _authService.logout();
  }
}



class CheckLoginStatusUseCase {
  final AuthService _authService;

  CheckLoginStatusUseCase(this._authService);

  Future<bool> execute() async {
    return await _authService.isLoggedIn();
  }
}



class GetUserInfoUseCase {
  final AuthService _authService;

  GetUserInfoUseCase(this._authService);

  Future<UserModel?> execute() async {
    return await _authService.getUserInfo();
  }
}

class RegisterUseCase {
  final AuthService _authService;

  RegisterUseCase(this._authService);

  Future<UserModel?> execute(String name, String mobile) async {
    final response = await _authService.signup(name, mobile);

    if (response.isSuccess && response.body != null) {
      try {
        return UserModel.fromJson(response.body);
      } catch (e) {
        print('Error parsing user data: $e');
        throw Exception('Failed to parse response');
      }
    } else {
      throw Exception(response.message);
    }
  }
}

class SendOtpUseCase {
  final AuthService _authService;

  SendOtpUseCase(this._authService);

  Future<SendOtpModel?> execute(String mobile) async {
    final response = await _authService.sendOtp(mobile);

    // Some APIs might wrap body in {"data": ...} while others return just the data.
    // Assuming response.body corresponds to the "data" field from standard ResponseModel handling
    if (response.isSuccess && response.body != null) {
      try {
        return SendOtpModel.fromJson(response.body);
      } catch (e) {
        print('Error parsing SendOtpModel data: $e');
        throw Exception('Failed to parse response');
      }
    } else {
      throw Exception(response.message);
    }
  }
}

class ResendOtpUseCase {
  final AuthService _authService;

  ResendOtpUseCase(this._authService);

  Future<SendOtpModel?> execute(String mobile) async {
    final response = await _authService.resendOtp(mobile);

    // Some APIs might wrap body in {"data": ...} while others return just the data.
    // Assuming response.body corresponds to the "data" field from standard ResponseModel handling
    if (response.isSuccess && response.body != null) {
      try {
        return SendOtpModel.fromJson(response.body);
      } catch (e) {
        print('Error parsing SendOtpModel data: $e');
        throw Exception('Failed to parse response');
      }
    } else {
      throw Exception(response.message);
    }
  }
}

class UpdateProfileUseCase {
  final AuthService _authService;

  UpdateProfileUseCase(this._authService);

  Future<UserModel?> execute(int userId, Map<String, dynamic> data) async {
    final response = await _authService.updateProfile(userId, data);

    if (response.isSuccess && response.body != null) {
      try {
        final Map<String, dynamic> bodyMap = response.body as Map<String, dynamic>;
        final Map<String, dynamic> userJson = bodyMap['user'] ?? bodyMap;
        return UserModel.fromJson(userJson);
      } catch (e) {
        print('Error parsing UpdateProfile data: $e');
        throw Exception('Failed to parse response');
      }
    } else {
      throw Exception(response.message);
    }
  }
}

class DeleteAccountUseCase {
  final AuthService _authService;

  DeleteAccountUseCase(this._authService);

  Future<ResponseModel> execute() async {
    return await _authService.deleteAccount();
  }
}




