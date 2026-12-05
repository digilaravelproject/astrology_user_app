import 'package:image_picker/image_picker.dart';
import 'package:astro_user/core/services/network/api_client.dart';
import 'package:astro_user/core/services/network/multipart.dart';
import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/core/constants/app_urls.dart';

class ProfileRepository {
  final ApiClient apiClient;

  ProfileRepository(this.apiClient);

  Future<ResponseModel> updateProfilePhoto(XFile imageFile) async {
    MultipartBody multipartBody = MultipartBody('profile_photo', imageFile);

    return await apiClient.postMultipartData(
      AppUrls.updateProfilePhoto,
      {},
      [multipartBody],
      [],
    );
  }

  Future<ResponseModel> getProfile(int id) async {
    return await apiClient.get(AppUrls.getProfile(id));
  }

  Future<ResponseModel> updateProfileInApp(Map<String, dynamic> data) async {
    return await apiClient.put(AppUrls.updateProfileInApp, data: data);
  }

  Future<ResponseModel> getFollowing() async {
    return await apiClient.get(AppUrls.following);
  }

  Future<ResponseModel> submitFeedback(int rating, String comment) async {
    return await apiClient.post(AppUrls.feedback, data: {
      'rating': rating,
      'comment': comment,
    });
  }

  Future<ResponseModel> getAboutUs() async {
    return await apiClient.get(AppUrls.aboutUs);
  }

  Future<ResponseModel> getCustomerSupport() async {
    return await apiClient.get(AppUrls.customerSupport);
  }

  Future<ResponseModel> submitContactUs({
    required String name,
    required String email,
    required String phone,
    required String message,
  }) async {
    return await apiClient.post(
      AppUrls.contactUs,
      data: {
        'name': name,
        'email': email,
        'phone': phone,
        'message': message,
      },
      handleError: false,
      showErrorScreen: false,
    );
  }
}
