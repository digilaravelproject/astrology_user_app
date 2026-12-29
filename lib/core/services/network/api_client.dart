import 'dart:io';
import 'package:dio/dio.dart' hide FormData, MultipartFile;
import 'package:dio/dio.dart' as dio;
import 'package:file_picker/file_picker.dart';
import 'package:astro_user/core/constants/app_constants.dart';
import 'package:flutter/foundation.dart';
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart';
import 'package:get/get.dart';
import 'package:astro_user/core/utils/logger.dart';
import 'package:astro_user/core/services/storage/token_manger.dart';
import 'api_checker.dart';
import 'multipart.dart';
import 'network_info.dart';
import 'package:astro_user/core/widgets/no_internet_screen.dart';
import 'response_model.dart';

class ApiClient {
  final Dio _dio;
  static DateTime? _lastWatchTimestamp;
  static ResponseModel? _lastWatchResponse;
  static String? _lastWatchPath;

  ApiClient() : _dio = Dio() {
    _initializeDio();
  }

  void _initializeDio() {
    _dio.options = BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(milliseconds: 30000),
      receiveTimeout: const Duration(milliseconds: 30000),
      contentType: 'application/json',
      headers: {
        'Accept': 'application/json',
      },
      validateStatus: (status) => status! < 500,
    );

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (ApiChecker.isLoggingOut) {
          Logger.w('|🚫 Request blocked: App is logging out (${options.path})');
          return handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              error: 'Request blocked due to logout in progress',
            ),
          );
        }

        String token = '';
        if (options.headers['no_auth'] == true) {
          options.headers.remove('no_auth');
        } else {
          token = await TokenManager.getToken();
          if (token.isNotEmpty) {
            options.headers["Authorization"] = "Bearer $token";
          }
        }
        options.headers["Accept"] = "application/json";

        if (options.path.contains('/user/live/')) {
          options.receiveTimeout = const Duration(seconds: 60);
          Logger.d('|⏱️ ReceiveTimeout increased to 60s for live session endpoint: ${options.path}');
        }

        // Detailed request logging
        Logger.d('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        Logger.d('|🌐 API REQUEST');
        Logger.d('|📍 URL: ${options.baseUrl}${options.path}');
        Logger.d('|🔧 Method: ${options.method}');
        Logger.d('|🔑 Token: ${token.isNotEmpty ? "${token.substring(0, token.length > 20 ? 20 : token.length)}..." : "No Token"}');
        Logger.d('|📋 Headers: ${options.headers}');
        if (options.queryParameters.isNotEmpty) {
          Logger.d('|🔍 Query Parameters: ${options.queryParameters}');
        }
        if (options.data != null) {
          Logger.d('|📦 Body: ${options.data}');
        }

        return handler.next(options);
      },
      onResponse: (response, handler) {
        // Detailed response logging
        Logger.d('|✅ API RESPONSE');
        Logger.d('|📍 URL: ${response.requestOptions.baseUrl}${response.requestOptions.path}');
        Logger.d('|📊 Status Code: ${response.statusCode}');
        Logger.d('|📨 Response1234: ${response.data}');
        Logger.d('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

        return handler.next(response);
      },
      onError: (error, handler) {
        // Detailed error logging
        Logger.e('|❌ API ERROR');
        Logger.e('|📍 URL: ${error.requestOptions.baseUrl}${error.requestOptions.path}');
        Logger.e('|🔧 Method: ${error.requestOptions.method}');
        Logger.e('|⚠️ Error Type: ${error.type}');
        Logger.e('|💬 Error Message: ${error.message}');
        Logger.e('|🔌 Underlying Error: ${error.error}');
        if (error.response != null) {
          Logger.e('|📊 Status Code: ${error.response?.statusCode}');
          Logger.e('|📨 Response: ${error.response?.data}');
        }
        Logger.e('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');

        return handler.next(error);
      },
    ));
  }

  Future<bool> _checkInternetConnection({bool showDialog = false}) async {
    final isConnected = await NetworkInfo.checkConnectivity();
    if (!isConnected && showDialog) {
      Get.to(() => const NoInternetScreen());
    }
    return isConnected;
  }

  Future<ResponseModel> get(
      String path, {
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
        ProgressCallback? onReceiveProgress,
        bool handleError = AppConstants.handleError,
        bool showToaster = AppConstants.showToaster,
        bool showErrorScreen = AppConstants.isHandleErrorScreen,
        bool showInternetScreen = AppConstants.isHandleInternetScreen,
      }) async {

    if (showInternetScreen && !(await _checkInternetConnection(showDialog: showInternetScreen))) {
      return const ResponseModel(isSuccess: false, message: 'No internet connection');
    }

    int maxRetries = 3;
    List<int> backoffs = [1, 2, 4];

    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        final response = await _dio.get(
          path,
          queryParameters: queryParameters,
          options: options,
          cancelToken: cancelToken,
          onReceiveProgress: onReceiveProgress,
        );

        final ResponseModel result;
        if (handleError) {
          final res = ApiChecker.checkResponse(response, showToaster: showToaster);
          result = ResponseModel.fromJson(res.data, statusCode: res.statusCode);
        } else {
          result = ApiChecker.checkApi(response, showToaster: showToaster);
        }
        return result;
      } catch (e) {
        final isLastAttempt = attempt == maxRetries;
        
        bool is429 = false;
        bool is401 = false;
        bool isCancel = false;
        if (e is DioException) {
          if (e.response?.statusCode == 429) is429 = true;
          if (e.response?.statusCode == 401) is401 = true;
          if (e.type == DioExceptionType.cancel) isCancel = true;
        }

        if (isLastAttempt || is401 || isCancel) {
          if (!is401 && !isCancel) {
            Logger.e('|❌ Max retries reached for GET: $path. Error: $e');
          }
          return ApiChecker.handleError(e, showErrorScreen: showErrorScreen);
        }

        int sleepSec = is429 && path.contains('/watch') ? 5 : backoffs[attempt];
        Logger.w('|⚠️ GET request to $path failed (Attempt ${attempt + 1}/$maxRetries). Retrying in ${sleepSec}s... Error: $e');
        await Future.delayed(Duration(seconds: sleepSec));
      }
    }
    return const ResponseModel(isSuccess: false, message: 'Failed after retries');
  }

  Future<ResponseModel> post(
      String path, {
        dynamic data,
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
        ProgressCallback? onSendProgress,
        ProgressCallback? onReceiveProgress,
        bool handleError = AppConstants.handleError,
        bool showToaster = AppConstants.showToaster,
        bool showErrorScreen = AppConstants.isHandleErrorScreen,
        bool showInternetScreen = AppConstants.isHandleInternetScreen,
        int maxRetries = 3,
      }) async {
    if (showInternetScreen && !(await _checkInternetConnection(showDialog: showInternetScreen))) {
      return const ResponseModel(isSuccess: false, message: 'No internet connection');
    }

    if (path.contains('/watch')) {
      final now = DateTime.now();
      if (_lastWatchTimestamp != null &&
          _lastWatchPath == path &&
          now.difference(_lastWatchTimestamp!) < const Duration(seconds: 10)) {
        Logger.d('|🛡️ Debounced /watch call to avoid rate limit. Time since last call: ${now.difference(_lastWatchTimestamp!).inSeconds}s. Returning cached response.');
        if (_lastWatchResponse != null) {
          return _lastWatchResponse!;
        } else {
          return const ResponseModel(isSuccess: false, message: 'Request debounced to avoid rate limit');
        }
      }
      _lastWatchTimestamp = now;
      _lastWatchPath = path;
    }

    int _maxRetries = maxRetries;
    List<int> backoffs = [1, 2, 4];

    for (int attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        final response = await _dio.post(
          path,
          data: data,
          queryParameters: queryParameters,
          options: options,
          cancelToken: cancelToken,
          onSendProgress: onSendProgress,
          onReceiveProgress: onReceiveProgress,
        );

        final ResponseModel result;
        if (handleError) {
          final res = ApiChecker.checkResponse(response, showToaster: showToaster);
          result = ResponseModel.fromJson(res.data, statusCode: res.statusCode);
        } else {
          result = ApiChecker.checkApi(response, showToaster: showToaster);
        }

        if (path.contains('/watch') && result.isSuccess) {
          _lastWatchResponse = result;
        }

        return result;
      } catch (e) {
        final isLastAttempt = attempt == _maxRetries;
        
        bool is429 = false;
        bool is401 = false;
        bool isCancel = false;
        bool isClientError = false;
        if (e is DioException) {
          final statusCode = e.response?.statusCode ?? 0;
          if (statusCode == 429) is429 = true;
          if (statusCode == 401) is401 = true;
          if (statusCode >= 400 && statusCode < 500 && !(statusCode == 429 && path.contains('/watch'))) {
            isClientError = true;
          }
          if (e.type == DioExceptionType.cancel) isCancel = true;
        }

        if (isLastAttempt || is401 || isCancel || isClientError) {
          if (!is401 && !isCancel && !isClientError) {
            Logger.e('|❌ Max retries reached for POST: $path. Error: $e');
          }
          return ApiChecker.handleError(
            e,
            showErrorScreen: showErrorScreen,
            showToaster: showToaster,
          );
        }

        int sleepSec = is429 && path.contains('/watch') ? 5 : backoffs[attempt];
        Logger.w('|⚠️ POST request to $path failed (Attempt ${attempt + 1}/$maxRetries). Retrying in ${sleepSec}s... Error: $e');
        await Future.delayed(Duration(seconds: sleepSec));
      }
    }
    return const ResponseModel(isSuccess: false, message: 'Failed after retries');
  }

  Future<ResponseModel> postMultipartData(
      String path,
      Map<String, String> body,
      List<MultipartBody> multipartBody,
      List<MultipartDocument> otherFile, {
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
        ProgressCallback? onSendProgress,
        ProgressCallback? onReceiveProgress,
        bool fromChat = false,
        bool handleError = AppConstants.handleError,
        bool showToaster = AppConstants.showToaster,
        bool showErrorScreen = AppConstants.isHandleErrorScreen,
        bool showInternetScreen = AppConstants.isHandleInternetScreen,
      }) async {
    if (showInternetScreen && !(await _checkInternetConnection(showDialog: showInternetScreen))) {
      return const ResponseModel(isSuccess: false, message: 'No internet connection');
    }

    try {
      Logger.d('ApiClient() => POST Multipart request: $path');

      dio.FormData formData = dio.FormData();

      body.forEach((key, value) {
        formData.fields.add(MapEntry(key, value));
      });

      for (MultipartBody multipart in multipartBody) {
        if (multipart.file != null) {
          if (kIsWeb) {
            List<int> bytes = await multipart.file!.readAsBytes();
            formData.files.add(MapEntry(
              multipart.key,
              dio.MultipartFile.fromBytes(
                bytes,
                filename: basename(multipart.file!.path),
                contentType: MediaType('image', 'jpg'),
              ),
            ));
          } else {
            File file = File(multipart.file!.path);
            formData.files.add(MapEntry(
              multipart.key,
              await dio.MultipartFile.fromFile(file.path, filename: basename(file.path)),
            ));
          }
        }
      }

      if (otherFile.isNotEmpty) {
        for (MultipartDocument file in otherFile) {
          if (kIsWeb) {
            if (fromChat) {
              PlatformFile platformFile = file.file!.files.first;
              formData.files.add(MapEntry(
                'image[]',
                dio.MultipartFile.fromBytes(platformFile.bytes!, filename: platformFile.name),
              ));
            } else {
              var fileBytes = file.file!.files.first.bytes!;
              formData.files.add(MapEntry(
                file.key,
                dio.MultipartFile.fromBytes(fileBytes, filename: file.file!.files.first.name),
              ));
            }
          } else {
            File other = File(file.file!.files.single.path!);
            formData.files.add(MapEntry(
              file.key,
              await dio.MultipartFile.fromFile(other.path, filename: basename(other.path)),
            ));
          }
        }
      }

      final response = await _dio.post(
        path,
        data: formData,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );

      Logger.d('ApiClient() => POST Multipart response: ${response.data}');

      if (handleError) {
        final result = ApiChecker.checkResponse(response, showToaster: showToaster);
        if (result.data is Map<String, dynamic>) {
          return ResponseModel.fromJson(result.data, statusCode: result.statusCode);
        } else {
          return ResponseModel(
            isSuccess: result.statusCode == 200 || result.statusCode == 201,
            message: 'Multipart upload completed with status ${result.statusCode}',
            statusCode: result.statusCode,
            body: result.data,
          );
        }
      } else {
        return ApiChecker.checkApi(response, showToaster: showToaster);
      }
    } catch (e) {
      Logger.e('ApiClient() => POST Multipart error: $e');
      return ApiChecker.handleError(e, showErrorScreen: showErrorScreen);
    }
  }




  Future<ResponseModel> putMultipartData(
      String path,
      Map<String, String> body,
      List<MultipartBody> multipartBody,
      List<MultipartDocument> otherFile, {
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
        ProgressCallback? onSendProgress,
        ProgressCallback? onReceiveProgress,
        bool fromChat = false,
        bool handleError = AppConstants.handleError,
        bool showToaster = AppConstants.showToaster,
        bool showErrorScreen = AppConstants.isHandleErrorScreen,
        bool showInternetScreen = AppConstants.isHandleInternetScreen,
      }) async {

    if (showInternetScreen && !(await _checkInternetConnection(showDialog: showInternetScreen))) {
      return const ResponseModel(isSuccess: false, message: 'No internet connection');
    }

    try {
      Logger.d('ApiClient() => PUT Multipart request: $path');

      dio.FormData formData = dio.FormData();

      // 🔹 Add body fields
      body.forEach((key, value) {
        formData.fields.add(MapEntry(key, value));
      });

      // 🔹 Add images/files
      for (MultipartBody multipart in multipartBody) {
        if (multipart.file != null) {
          if (kIsWeb) {
            List<int> bytes = await multipart.file!.readAsBytes();
            formData.files.add(MapEntry(
              multipart.key,
              dio.MultipartFile.fromBytes(
                bytes,
                filename: basename(multipart.file!.path),
                contentType: MediaType('image', 'jpg'),
              ),
            ));
          } else {
            File file = File(multipart.file!.path);
            formData.files.add(MapEntry(
              multipart.key,
              await dio.MultipartFile.fromFile(
                file.path,
                filename: basename(file.path),
              ),
            ));
          }
        }
      }

      // 🔹 Other files
      if (otherFile.isNotEmpty) {
        for (MultipartDocument file in otherFile) {
          if (kIsWeb) {
            if (fromChat) {
              PlatformFile platformFile = file.file!.files.first;
              formData.files.add(MapEntry(
                'image[]',
                dio.MultipartFile.fromBytes(
                  platformFile.bytes!,
                  filename: platformFile.name,
                ),
              ));
            } else {
              var fileBytes = file.file!.files.first.bytes!;
              formData.files.add(MapEntry(
                file.key,
                dio.MultipartFile.fromBytes(
                  fileBytes,
                  filename: file.file!.files.first.name,
                ),
              ));
            }
          } else {
            File other = File(file.file!.files.single.path!);
            formData.files.add(MapEntry(
              file.key,
              await dio.MultipartFile.fromFile(
                other.path,
                filename: basename(other.path),
              ),
            ));
          }
        }
      }

      // 🔥 MAIN CHANGE: POST → PUT
      final response = await _dio.put(
        path,
        data: formData,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );

      Logger.d('ApiClient() => PUT Multipart response: ${response.data}');

      if (handleError) {
        final result = ApiChecker.checkResponse(response, showToaster: showToaster);

        if (result.data is Map<String, dynamic>) {
          return ResponseModel.fromJson(result.data, statusCode: result.statusCode);
        } else {
          return ResponseModel(
            isSuccess: result.statusCode == 200 || result.statusCode == 201,
            message: 'Multipart upload completed with status ${result.statusCode}',
            statusCode: result.statusCode,
            body: result.data,
          );
        }
      } else {
        return ApiChecker.checkApi(response, showToaster: showToaster);
      }

    } catch (e) {
      Logger.e('ApiClient() => PUT Multipart error: $e');
      return ApiChecker.handleError(e, showErrorScreen: showErrorScreen);
    }
  }

  Future<ResponseModel> put(
      String path, {
        dynamic data,
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
        ProgressCallback? onSendProgress,
        ProgressCallback? onReceiveProgress,
        bool handleError = AppConstants.handleError,
        bool showToaster = AppConstants.showToaster,
        bool showErrorScreen = AppConstants.isHandleErrorScreen,
        bool showInternetScreen = AppConstants.isHandleInternetScreen,
      }) async {
    if (showInternetScreen && !(await _checkInternetConnection(showDialog: showInternetScreen))) {
      return const ResponseModel(isSuccess: false, message: 'No internet connection');
    }

    try {
      Logger.d('ApiClient() => PUT request: $path, data: $data');
      final response = await _dio.put(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
        onReceiveProgress: onReceiveProgress,
      );
      Logger.d('ApiClient() => PUT response: ${response.data}');

      if (handleError) {
        final result = ApiChecker.checkResponse(response, showToaster: showToaster);
        return ResponseModel.fromJson(result.data, statusCode: result.statusCode);
      } else {
        return ApiChecker.checkApi(response, showToaster: showToaster);
      }
    } catch (e) {
      Logger.e('ApiClient() => PUT error: $e');
      return ApiChecker.handleError(e, showErrorScreen: showErrorScreen);
    }
  }

  Future<ResponseModel> delete(
      String path, {
        dynamic data,
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
        bool handleError = AppConstants.handleError,
        bool showToaster = AppConstants.showToaster,
        bool showErrorScreen = AppConstants.isHandleErrorScreen,
        bool showInternetScreen = AppConstants.isHandleInternetScreen,
      }) async {
    if (showInternetScreen && !(await _checkInternetConnection(showDialog: showInternetScreen))) {
      return const ResponseModel(isSuccess: false, message: 'No internet connection');
    }

    try {
      Logger.d('ApiClient() => DELETE request: $path');
      final response = await _dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
      Logger.d('ApiClient() => DELETE response: ${response.data}');

      if (handleError) {
        final result = ApiChecker.checkResponse(response, showToaster: showToaster);
        return ResponseModel.fromJson(result.data, statusCode: result.statusCode);
      } else {
        return ApiChecker.checkApi(response, showToaster: showToaster);
      }
    } catch (e) {
      Logger.e('ApiClient() => DELETE error: $e');
      return ApiChecker.handleError(e, showErrorScreen: showErrorScreen);
    }
  }

  Future<void> clearCache() async {
    _lastWatchTimestamp = null;
    _lastWatchResponse = null;
  }
}
