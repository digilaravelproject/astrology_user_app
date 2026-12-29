import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:astro_user/core/services/storage/token_manger.dart';
import 'package:get/get.dart' as getx;
import 'package:astro_user/routes/route_helper.dart';
import 'package:astro_user/core/constants/app_constants.dart';
import 'package:astro_user/core/utils/custom_snackbar.dart';
import 'package:astro_user/core/utils/logger.dart';
import 'package:astro_user/core/services/storage/shared_prefs.dart';
import 'response_model.dart';
import 'package:astro_user/core/widgets/error_screen.dart';
import 'package:astro_user/core/services/fcm_notification_service.dart' as astro_fcm;
import 'package:astro_user/core/services/websocket/websocket_service.dart' as astro_ws;
import 'package:astro_user/core/services/network/api_client.dart';

class ApiChecker {
  static Response checkResponse(Response response, {bool showToaster = false}) {
    switch (response.statusCode) {
      case 200:
      case 201:
        if (response.data is Map) {
          if (response.data.containsKey('auth')) return response;
          final res = response.data['res']?.toString().toLowerCase();
          final status = response.data['status']?.toString().toLowerCase();
          if (res == 'success' || status == 'success' || response.data['success'] == true) {
            return response;
          } else {
            if (showToaster) _showErrorMessage(response);
            throw DioException(
              requestOptions: response.requestOptions,
              response: response,
              type: DioExceptionType.badResponse,
              error: response.data['msg'] ?? response.data['message'] ?? 'Something went wrong',
            );
          }
        } else {
          return response; // Return as is if not a map
        }
      case 401:
        final errorMessage = response.data is Map ? (response.data['msg'] ?? response.data['message'] ?? 'Unauthorized') : 'Unauthorized';
        if (!isLoggingOut) _showErrorMessage(response, errorMessage);
        _logout();
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: errorMessage,
        );
      case 403:
        _showErrorMessage(response, 'Forbidden');
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: 'Forbidden',
        );
      case 404:
        if (showToaster) _showErrorMessage(response, 'Not Found');
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: 'Not Found',
        );
      case 422:
        if (showToaster) _showValidationErrors(response);
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: 'Validation Error',
        );
      case 500:
        if (showToaster) _showErrorMessage(response, 'Server Error');
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: 'Server Error',
        );
      default:
        if (showToaster) _showErrorMessage(response);
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: 'Something went wrong',
        );
    }
  }

  static ResponseModel handleError(dynamic error, {bool showErrorScreen = false, bool showToaster = true}) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Connection Timeout',
              message: 'The connection has timed out. Please try again.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Connection timeout');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Connection timeout',
            statusCode: 408,
          );

        case DioExceptionType.sendTimeout:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Send Timeout',
              message: 'Request sending timed out. Please try again.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Send timeout');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Send timeout',
            statusCode: 408,
          );

        case DioExceptionType.receiveTimeout:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Receive Timeout',
              message: 'Server response timed out. Please try again.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Receive timeout');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Receive timeout',
            statusCode: 408,
          );

        case DioExceptionType.badCertificate:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Security Error',
              message: 'There was a security certificate error. Please try again.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Bad certificate');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Bad certificate',
            statusCode: 495,
          );

        case DioExceptionType.badResponse:
          if (error.response?.statusCode == 401) {
            final errorMessage = error.response?.data is Map ? (error.response?.data['msg'] ?? error.response?.data['message'] ?? 'Session expired. Please login again.') : 'Session expired. Please login again.';
            if (!isLoggingOut && showToaster) CustomSnackbar.showError(errorMessage);
            _logout();
            return ResponseModel(
              isSuccess: false,
              message: errorMessage,
              statusCode: 401,
            );
          }

          if (error.response?.data != null) {
            try {
              final data = error.response!.data;
              if (data is! Map<String, dynamic>) {
                throw Exception('Response data is not a Map');
              }
              final responseModel = ResponseModel.fromJson(
                data,
                statusCode: error.response!.statusCode,
              );

              if (showErrorScreen) {
                _showErrorScreen(
                  title: 'Error',
                  message: responseModel.errors != null && responseModel.errors!.isNotEmpty
                      ? responseModel.errors!.first.message ?? responseModel.message
                      : responseModel.message,
                );
              } else if (showToaster) {
                if (error.response?.statusCode != 422) {
                  if (responseModel.errors != null && responseModel.errors!.isNotEmpty) {
                    CustomSnackbar.showError(
                      responseModel.errors!.first.message ?? 'Something went wrong',
                    );
                  } else {
                    CustomSnackbar.showError(responseModel.message);
                  }
                }
              }

              return responseModel;
            } catch (e) {
              if (showErrorScreen) {
                _showErrorScreen(
                  title: 'Error',
                  message: 'Something went wrong. Please try again.',
                );
              } else if (showToaster) {
                CustomSnackbar.showError('Something went wrong');
              }
              return ResponseModel(
                isSuccess: false,
                message: 'Something went wrong',
                statusCode: error.response?.statusCode,
              );
            }
          } else {
            if (showErrorScreen) {
              _showErrorScreen(
                title: 'Bad Response',
                message: 'Received an invalid response from server.',
              );
            } else if (showToaster) {
              CustomSnackbar.showError('Bad response');
            }
            return ResponseModel(
              isSuccess: false,
              message: 'Bad response',
              statusCode: error.response?.statusCode,
            );
          }

        case DioExceptionType.cancel:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Request Cancelled',
              message: 'The request was cancelled.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Request cancelled');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Request cancelled',
            statusCode: 499,
          );

        case DioExceptionType.connectionError:
        // Don't show error screen for connection errors,
        // NoInternetScreen handles this
          if (showToaster) CustomSnackbar.showError('No internet connection');
          return const ResponseModel(
            isSuccess: false,
            message: 'No internet connection',
          );

        case DioExceptionType.transformTimeout:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Processing Timeout',
              message: 'Data processing timed out. Please try again.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Processing timeout');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Processing timeout',
            statusCode: 408,
          );

        case DioExceptionType.unknown:
          if (showErrorScreen) {
            _showErrorScreen(
              title: 'Unknown Error',
              message: 'An unexpected error occurred. Please try again.',
            );
          } else if (showToaster) {
            CustomSnackbar.showError('Something went wrong');
          }
          return const ResponseModel(
            isSuccess: false,
            message: 'Something went wrong',
            statusCode: 500,
          );
      }

      Logger.e('DioError: ${error.message}');
    } else {
      Logger.e('Error: $error');
      if (showErrorScreen) {
        _showErrorScreen(
          title: 'Error',
          message: 'Something went wrong. Please try again.',
        );
      } else if (showToaster) {
        CustomSnackbar.showError('Something went wrong');
      }
    }

    return const ResponseModel(
      isSuccess: false,
      message: 'Something went wrong',
      statusCode: 500,
    );
  }

  static ResponseModel checkApi(Response response, {bool showToaster = false}) {
    final statusCode = response.statusCode ?? 500;

    if (statusCode == 401) {
      final errorMessage = response.data is Map ? (response.data['msg'] ?? response.data['message'] ?? 'Session expired. Please login again.') : 'Session expired. Please login again.';
      if (showToaster && !isLoggingOut) {
        CustomSnackbar.showError(errorMessage);
      }
      _logout();
      return ResponseModel(
        isSuccess: false,
        message: errorMessage,
        statusCode: 401,
      );
    }

    // Handle 201 status code (created) as success
    if (statusCode == 201) {
      if (response.data != null) {
        try {
          final responseModel = ResponseModel.fromJson(response.data, statusCode: statusCode);
          return responseModel;
        } catch (e) {
          if (showToaster) {
            CustomSnackbar.showError('Something went wrong');
          }
          return ResponseModel(
            isSuccess: false,
            message: 'Something went wrong',
            statusCode: statusCode,
          );
        }
      } else {
        if (showToaster) {
          CustomSnackbar.showError('Something went wrong');
        }
        return ResponseModel(
          isSuccess: false,
          message: 'Something went wrong',
          statusCode: statusCode,
        );
      }
    }

    if (statusCode != 200) {
      if (response.data != null && response.data is Map<String, dynamic>) {
        try {
          final responseModel = ResponseModel.fromJson(response.data, statusCode: statusCode);

          if (showToaster) {
            if (responseModel.errors != null && responseModel.errors!.isNotEmpty) {
              CustomSnackbar.showError(
                responseModel.errors!.first.message ?? 'Something went wrong',
              );
            } else {
              CustomSnackbar.showError(responseModel.message);
            }
          }

          return responseModel;
        } catch (e) {
          if (showToaster) {
            CustomSnackbar.showError('Something went wrong');
          }
          return ResponseModel(
            isSuccess: false,
            message: 'Something went wrong',
            statusCode: statusCode,
          );
        }
      } else {
        if (showToaster) {
          CustomSnackbar.showError('Something went wrong');
        }
        return ResponseModel(
          isSuccess: false,
          message: 'Something went wrong',
          statusCode: statusCode,
        );
      }
    }

    if (response.data is Map) {
      final res = response.data['res']?.toString().toLowerCase();
      final status = response.data['status']?.toString().toLowerCase();
      final isSuccess = res == 'success' || status == 'success' || response.data['success'] == true || response.data.containsKey('auth');
      
      if (!isSuccess) {
        final message = response.data['msg']?.toString() ?? response.data['message']?.toString() ?? 'Something went wrong';
        if (showToaster) CustomSnackbar.showError(message);

        return ResponseModel(
          isSuccess: false,
          message: message,
          body: response.data['data'],
          statusCode: statusCode,
        );
      }
    }

    if (response.data is Map) {
      return ResponseModel.fromJson(response.data, statusCode: statusCode);
    } else {
      return ResponseModel(
        isSuccess: statusCode == 200 || statusCode == 201,
        message: statusCode == 200 || statusCode == 201 ? 'Success' : 'Something went wrong',
        statusCode: statusCode,
        body: response.data,
      );
    }
  }

  static void _showErrorMessage(Response response, [String? defaultMessage]) {
    if (isLoggingOut) return;
    String? message;
    if (response.data is Map) {
      message = response.data['msg'] ?? response.data['message'];
    }
    CustomSnackbar.showError(message ?? defaultMessage ?? 'Something went wrong');
  }

  static void _showValidationErrors(Response response) {
    if (isLoggingOut) return;
    if (response.data != null && response.data is Map<String, dynamic>) {
      try {
        final responseModel = ResponseModel.fromJson(response.data, statusCode: response.statusCode);
        if (responseModel.errors != null && responseModel.errors!.isNotEmpty) {
          CustomSnackbar.showError(responseModel.errors!.first.message ?? 'Validation Error');
        } else if (response.data['message'] != null) {
          CustomSnackbar.showError(response.data['message'].toString());
        } else if (response.data['msg'] != null) {
          CustomSnackbar.showError(response.data['msg'].toString());
        } else {
          CustomSnackbar.showError('Validation Error');
        }
      } catch (e) {
        if (response.data['message'] != null) {
          CustomSnackbar.showError(response.data['message'].toString());
        } else if (response.data['msg'] != null) {
          CustomSnackbar.showError(response.data['msg'].toString());
        } else {
          CustomSnackbar.showError('Validation Error');
        }
      }
    } else {
      CustomSnackbar.showError('Validation Error');
    }
  }

  static void _showErrorScreen({
    required String title,
    required String message,
    VoidCallback? onRetry,
  }) {
    getx.Get.to(
          () => ErrorScreen(
        title: title,
        message: message,
        onRetry: onRetry ?? () => getx.Get.back(),
        showBackButton: true,
      ),
    );
  }

  static bool isLoggingOut = false;

  static void _logout() async {
    if (isLoggingOut) return;
    
    // Prevent logout loop and navigation if already on Login or OTP screens
    final currentRoute = getx.Get.currentRoute;
    if (currentRoute == RouteHelper.getLoginRoute() || currentRoute == RouteHelper.getOtpRoute()) {
      return;
    }

    isLoggingOut = true;

    try {
      if (getx.Get.isRegistered<astro_fcm.FCMNotificationService>()) {
        await astro_fcm.FCMNotificationService.removeDeviceToken();
      } else {
        // Since FCMNotificationService uses static methods
        await astro_fcm.FCMNotificationService.removeDeviceToken();
      }
    } catch (_) {}

    try {
      if (getx.Get.isRegistered<astro_ws.WebSocketService>()) {
        getx.Get.find<astro_ws.WebSocketService>().disconnect();
      }
    } catch (_) {}

    try {
      if (getx.Get.isRegistered<ApiClient>()) {
        await getx.Get.find<ApiClient>().clearCache();
      }
    } catch (_) {}

    await SharedPrefs.clear();
    SharedPrefs.setBool(AppConstants.isLoggedIn, false);
    TokenManager.clearToken();
    if (getx.Get.currentRoute != RouteHelper.getLoginRoute()) {
      getx.Get.offAllNamed(RouteHelper.getLoginRoute());
    }

    Future.delayed(const Duration(seconds: 2), () {
      isLoggingOut = false;
    });
  }
}