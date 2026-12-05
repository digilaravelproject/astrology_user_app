import 'package:image_picker/image_picker.dart';
import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/features/profile/domain/repositories/profile_repository.dart';

class ProfileService {
  final ProfileRepository repository;

  ProfileService(this.repository);

  Future<ResponseModel> updateProfilePhoto(XFile imageFile) async {
    return await repository.updateProfilePhoto(imageFile);
  }

  Future<ResponseModel> getProfile(int id) async {
    return await repository.getProfile(id);
  }

  Future<ResponseModel> updateProfileInApp(Map<String, dynamic> data) async {
    return await repository.updateProfileInApp(data);
  }

  Future<ResponseModel> getFollowing() async {
    return await repository.getFollowing();
  }

  Future<ResponseModel> submitFeedback(int rating, String comment) async {
    return await repository.submitFeedback(rating, comment);
  }

  Future<ResponseModel> getAboutUs() async {
    return await repository.getAboutUs();
  }

  Future<ResponseModel> getCustomerSupport() async {
    return await repository.getCustomerSupport();
  }

  Future<ResponseModel> submitContactUs({
    required String name,
    required String email,
    required String phone,
    required String message,
  }) async {
    return await repository.submitContactUs(
      name: name,
      email: email,
      phone: phone,
      message: message,
    );
  }
}
