import 'package:astro_user/features/home/data/models/blog_model.dart';
import 'package:astro_user/features/home/data/datasources/blog_service.dart';

class GetBlogsUseCase {
  final BlogService _blogService;

  GetBlogsUseCase(this._blogService);

  Future<BlogListResponse> execute({
    int perPage = 12,
    String? cursor,
    String? language,
  }) async {
    final response = await _blogService.getBlogs(
      perPage: perPage,
      cursor: cursor,
      language: language,
    );
    return _parseResponse(response.isSuccess, response.body, response.statusCode == 304);
  }

  Future<BlogListResponse> search({
    String? query,
    String? type,
    List<String>? tags,
    int perPage = 12,
    String? cursor,
  }) async {
    final response = await _blogService.searchBlogs(
      query: query,
      type: type,
      tags: tags,
      perPage: perPage,
      cursor: cursor,
    );
    return _parseResponse(response.isSuccess, response.body, response.statusCode == 304);
  }

  BlogListResponse _parseResponse(bool isSuccess, dynamic body, bool fromCache) {
    if (isSuccess && body is Map) {
      try {
        final bodyMap = Map<String, dynamic>.from(body);
        final List<dynamic> list = bodyMap['blogs'] is List ? bodyMap['blogs'] as List : const [];
        final blogs = list
            .whereType<Map>()
            .map((e) => BlogModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final pagination = bodyMap['pagination'] is Map
            ? BlogPagination.fromJson(Map<String, dynamic>.from(bodyMap['pagination'] as Map))
            : const BlogPagination();
        return BlogListResponse(
          blogs: blogs,
          pagination: pagination,
          fromCache: fromCache,
        );
      } catch (e) {
        print('Error parsing blogs: $e');
      }
    }

    return const BlogListResponse(
      blogs: [],
      pagination: BlogPagination(),
    );
  }
}
