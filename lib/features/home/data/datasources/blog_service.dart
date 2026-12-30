import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/features/home/domain/repositories/blog_repository.dart';

class BlogService {
  final BlogRepository repository;

  BlogService(this.repository);

  Future<ResponseModel> getBlogs({
    int perPage = 12,
    String? cursor,
    String? language,
  }) async {
    return await repository.getBlogs(
      perPage: perPage,
      cursor: cursor,
      language: language,
    );
  }

  Future<ResponseModel> searchBlogs({
    String? query,
    String? type,
    List<String>? tags,
    int perPage = 12,
    String? cursor,
  }) async {
    return await repository.searchBlogs(
      query: query,
      type: type,
      tags: tags,
      perPage: perPage,
      cursor: cursor,
    );
  }

  Future<ResponseModel> getBlogBySlug(String slug) async {
    return await repository.getBlogBySlug(slug);
  }
}
