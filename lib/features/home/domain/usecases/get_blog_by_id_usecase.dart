import 'package:astro_user/features/home/data/models/blog_model.dart';
import 'package:astro_user/features/home/data/datasources/blog_service.dart';

class GetBlogByIdUseCase {
  final BlogService _blogService;

  GetBlogByIdUseCase(this._blogService);

  /// Fetch blog detail by slug ONLY (numeric IDs return 404).
  Future<BlogModel?> execute(String slug) async {
    final response = await _blogService.getBlogBySlug(slug);

    if (response.isSuccess && response.body is Map) {
      try {
        final bodyMap = Map<String, dynamic>.from(response.body as Map);
        final rawBlog = bodyMap['blog'] ?? bodyMap;
        if (rawBlog is Map) {
          return BlogModel.fromJson(Map<String, dynamic>.from(rawBlog));
        }
      } catch (e) {
        print('Error parsing blog detail: $e');
      }
    }

    return null;
  }
}
