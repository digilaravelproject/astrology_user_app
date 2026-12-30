import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:astro_user/features/home/data/models/blog_model.dart';
import 'package:astro_user/features/home/domain/usecases/get_blogs_usecase.dart';
import 'package:astro_user/features/home/domain/usecases/get_blog_by_id_usecase.dart';

class BlogController extends GetxController {
  final GetBlogsUseCase _getBlogsUseCase;
  final GetBlogByIdUseCase _getBlogByIdUseCase;

  BlogController({
    required GetBlogsUseCase getBlogsUseCase,
    required GetBlogByIdUseCase getBlogByIdUseCase,
  })  : _getBlogsUseCase = getBlogsUseCase,
        _getBlogByIdUseCase = getBlogByIdUseCase;

  // Home carousel state
  final isLoading = false.obs;
  final blogs = <BlogModel>[].obs;

  // Blog list / search / cursor pagination state
  final isListLoading = false.obs;
  final isLoadingMore = false.obs;
  final listBlogs = <BlogModel>[].obs;
  final searchQuery = ''.obs;
  final selectedType = ''.obs;
  final selectedTags = <String>[].obs;
  final hasMore = false.obs;
  final nextCursor = RxnString();
  final searchError = ''.obs;

  final TextEditingController searchController = TextEditingController();
  Timer? _searchDebounce;
  int _activeRequestId = 0;

  bool get isFiltering =>
      searchQuery.value.trim().isNotEmpty ||
      selectedType.value.trim().isNotEmpty ||
      selectedTags.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    fetchBlogs();
  }

  @override
  void onClose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    super.onClose();
  }

  Future<void> fetchBlogs({bool refresh = false}) async {
    try {
      if (blogs.isEmpty || refresh) {
        isLoading.value = true;
      }
      final result = await _getBlogsUseCase.execute(perPage: 12);
      blogs.assignAll(result.blogs);
      if (!isFiltering && (listBlogs.isEmpty || refresh)) {
        listBlogs.assignAll(result.blogs);
        nextCursor.value = result.pagination.nextCursor;
        hasMore.value = result.pagination.hasMore;
      }
    } catch (e) {
      print('Error fetching blogs: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchBlogList({bool reset = true}) async {
    final requestId = ++_activeRequestId;
    if (reset) {
      isListLoading.value = true;
      nextCursor.value = null;
      hasMore.value = false;
      searchError.value = '';
    } else {
      if (!hasMore.value || isLoadingMore.value || isListLoading.value) return;
      isLoadingMore.value = true;
    }

    try {
      final cursor = reset ? null : nextCursor.value;
      final BlogListResponse result;

      if (isFiltering) {
        result = await _getBlogsUseCase.search(
          query: searchQuery.value.trim().isEmpty ? null : searchQuery.value.trim(),
          type: selectedType.value.trim().isEmpty ? null : selectedType.value.trim(),
          tags: selectedTags.isEmpty ? null : selectedTags.toList(),
          perPage: 12,
          cursor: cursor,
        );
      } else {
        result = await _getBlogsUseCase.execute(
          perPage: 12,
          cursor: cursor,
        );
      }

      if (requestId != _activeRequestId) return;

      if (reset) {
        listBlogs.assignAll(result.blogs);
      } else {
        final existingIds = listBlogs.map((b) => b.id).toSet();
        listBlogs.addAll(result.blogs.where((b) => !existingIds.contains(b.id)));
      }
      nextCursor.value = result.pagination.nextCursor;
      hasMore.value = result.pagination.hasMore;
    } catch (e) {
      if (requestId == _activeRequestId) {
        searchError.value = 'Could not load blogs. Please try again.';
      }
      print('Error loading blog list: $e');
    } finally {
      if (requestId == _activeRequestId) {
        isListLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }

  void onSearchChanged(String value) {
    final trimmed = value.length > 100 ? value.substring(0, 100) : value;
    searchQuery.value = trimmed;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      fetchBlogList(reset: true);
    });
  }

  void filterByTag(String tag) {
    final clean = tag.trim();
    if (clean.isEmpty) return;
    _searchDebounce?.cancel();
    searchController.clear();
    searchQuery.value = '';
    selectedType.value = '';
    selectedTags.assignAll([clean]);
    fetchBlogList(reset: true);
  }

  void toggleType(String type) {
    _searchDebounce?.cancel();
    if (selectedType.value == type) {
      selectedType.value = '';
    } else {
      selectedType.value = type;
    }
    fetchBlogList(reset: true);
  }

  void clearFilters() {
    _searchDebounce?.cancel();
    searchController.clear();
    searchQuery.value = '';
    selectedType.value = '';
    selectedTags.clear();
    fetchBlogList(reset: true);
  }

  Future<BlogModel?> fetchBlogBySlug(String slug) async {
    try {
      return await _getBlogByIdUseCase.execute(slug);
    } catch (e) {
      print('Error fetching blog detail by slug ($slug): $e');
      return null;
    }
  }
}
