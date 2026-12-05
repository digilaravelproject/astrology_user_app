import 'package:get/get.dart';
import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/features/profile/data/datasources/profile_service.dart';

class SubmitContactUsUseCase {
  final ProfileService service;

  SubmitContactUsUseCase(this.service);

  Future<ResponseModel> execute({
    required String name,
    required String email,
    required String phone,
    required String message,
  }) async {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();
    final trimmedPhone = phone.trim();
    final trimmedMessage = message.trim();

    if (trimmedName.isEmpty || trimmedName.length > 255) {
      return const ResponseModel(
        isSuccess: false,
        message: 'Please enter a valid name (max 255 characters).',
        statusCode: 422,
      );
    }
    if (!GetUtils.isEmail(trimmedEmail)) {
      return const ResponseModel(
        isSuccess: false,
        message: 'Please enter a valid email address.',
        statusCode: 422,
      );
    }
    if (trimmedPhone.isEmpty || trimmedPhone.length > 20) {
      return const ResponseModel(
        isSuccess: false,
        message: 'Please enter a valid phone number (max 20 characters).',
        statusCode: 422,
      );
    }
    if (trimmedMessage.isEmpty || trimmedMessage.length > 5000) {
      return const ResponseModel(
        isSuccess: false,
        message: 'Please enter your message (max 5000 characters).',
        statusCode: 422,
      );
    }

    return await service.submitContactUs(
      name: trimmedName,
      email: trimmedEmail,
      phone: trimmedPhone,
      message: trimmedMessage,
    );
  }
}
