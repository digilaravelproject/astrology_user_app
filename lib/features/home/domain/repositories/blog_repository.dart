import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:astro_user/core/services/network/api_client.dart';
import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/core/constants/app_constants.dart';
import 'package:astro_user/core/services/storage/shared_prefs.dart';

class BlogRepository {
  final ApiClient apiClient;
  late final Dio _publicDio;

  static const String _blogsBaseUrl = 'https://suryapathkundli.com/api/v1/user';
  static const String _etagPrefix = 'sp_blog_etag_';
  static const String _cachePrefix = 'sp_blog_cache_';

  BlogRepository(this.apiClient) {
    _publicDio = Dio(
      BaseOptions(
        baseUrl: _blogsBaseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {'Accept': 'application/json'},
        validateStatus: (status) => status != null && status < 500,
      ),
    );
  }

  Future<ResponseModel> getBlogs({
    int perPage = 12,
    String? cursor,
    String? language,
  }) async {
    final safePerPage = perPage.clamp(1, 50);
    final lang = language ??
        SharedPrefs.getString(AppConstants.language) ??
        AppConstants.defaultLanguage;

    final queryParams = <String, dynamic>{
      'per_page': safePerPage,
      'language': lang,
    };
    if (cursor != null && cursor.isNotEmpty) {
      queryParams['cursor'] = cursor;
    }

    return _getWithEtag('/blogs', queryParameters: queryParams);
  }

  Future<ResponseModel> searchBlogs({
    String? query,
    String? type,
    List<String>? tags,
    int perPage = 12,
    String? cursor,
  }) async {
    final safePerPage = perPage.clamp(1, 50);
    final queryParams = <String, dynamic>{
      'per_page': safePerPage,
    };

    if (query != null && query.trim().isNotEmpty) {
      final trimmed = query.trim();
      queryParams['q'] = trimmed.length > 100 ? trimmed.substring(0, 100) : trimmed;
    }
    if (type != null && type.trim().isNotEmpty) {
      queryParams['type'] = type.trim();
    }
    if (tags != null && tags.isNotEmpty) {
      final cleanTags = tags.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (cleanTags.isNotEmpty) {
        queryParams['tags'] = cleanTags.join(',');
      }
    }
    if (cursor != null && cursor.isNotEmpty) {
      queryParams['cursor'] = cursor;
    }

    return _getWithEtag('/blogs/search', queryParameters: queryParams);
  }

  /// Fetch blog detail by slug ONLY (numeric IDs return 404).
  Future<ResponseModel> getBlogBySlug(String slug) async {
    final cleanSlug = slug.trim();
    if (cleanSlug.isEmpty) {
      return const ResponseModel(
        isSuccess: false,
        message: 'Invalid blog slug',
        statusCode: 400,
      );
    }
    return _getWithEtag('/blogs/${Uri.encodeComponent(cleanSlug)}');
  }

  Future<ResponseModel> _getWithEtag(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final cacheKey = _buildCacheKey(path, queryParameters);
    final prefs = await SharedPreferences.getInstance();
    final savedEtag = prefs.getString('$_etagPrefix$cacheKey');
    final savedJson = prefs.getString('$_cachePrefix$cacheKey');

    final headers = <String, dynamic>{'Accept': 'application/json'};
    if (savedEtag != null && savedEtag.isNotEmpty) {
      headers['If-None-Match'] = savedEtag;
    }

    try {
      final response = await _publicDio.get(
        path,
        queryParameters: queryParameters,
        options: Options(headers: headers),
      );

      if (response.statusCode == 304 && savedJson != null && savedJson.isNotEmpty) {
        final decoded = jsonDecode(savedJson);
        if (decoded is Map<String, dynamic>) {
          return ResponseModel(
            isSuccess: true,
            message: 'Cached (304)',
            body: decoded['data'] ?? decoded,
            statusCode: 304,
          );
        }
      }

      if (response.statusCode == 200 && response.data is Map) {
        final bodyMap = Map<String, dynamic>.from(response.data as Map);
        final etag = response.headers.value('etag');
        if (etag != null && etag.isNotEmpty) {
          await prefs.setString('$_etagPrefix$cacheKey', etag);
        }
        await prefs.setString('$_cachePrefix$cacheKey', jsonEncode(bodyMap));

        return ResponseModel(
          isSuccess: bodyMap['status']?.toString().toLowerCase() == 'success',
          message: bodyMap['message']?.toString() ?? 'OK',
          body: bodyMap['data'],
          statusCode: 200,
        );
      }

      if (response.statusCode == 429) {
        return const ResponseModel(
          isSuccess: false,
          message: 'Too many search requests. Please wait a moment.',
          statusCode: 429,
        );
      }

      final message = response.data is Map
          ? (response.data['message']?.toString() ?? 'Failed to load blogs')
          : 'Failed to load blogs';

      return ResponseModel(
        isSuccess: false,
        message: message,
        statusCode: response.statusCode,
      );
    } catch (e) {
      // Offline / network fallback to cached response if available
      if (savedJson != null && savedJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(savedJson);
          if (decoded is Map<String, dynamic>) {
            return ResponseModel(
              isSuccess: true,
              message: 'Loaded from offline cache',
              body: decoded['data'] ?? decoded,
              statusCode: 304,
            );
          }
        } catch (_) {}
      }

      return ResponseModel(
        isSuccess: false,
        message: 'Could not connect to server.',
        statusCode: 500,
      );
    }
  }

  String _buildCacheKey(String path, Map<String, dynamic>? queryParameters) {
    if (queryParameters == null || queryParameters.isEmpty) {
      return path;
    }
    final sortedKeys = queryParameters.keys.toList()..sort();
    final query = sortedKeys
        .map((k) => '$k=${Uri.encodeQueryComponent(queryParameters[k].toString())}')
        .join('&');
    return '$path?$query';
  }
}
