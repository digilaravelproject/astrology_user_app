import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/core/widgets/custom_image_widget.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/features/home/presentation/controllers/blog_controller.dart';
import 'blog_detail_screen.dart';

class BlogListScreen extends StatefulWidget {
  const BlogListScreen({Key? key}) : super(key: key);

  @override
  State<BlogListScreen> createState() => _BlogListScreenState();
}

class _BlogListScreenState extends State<BlogListScreen> {
  final ScrollController _scrollController = ScrollController();
  late final BlogController _blogController;

  @override
  void initState() {
    super.initState();
    _blogController = Get.find<BlogController>();
    _scrollController.addListener(_onScroll);
    if (_blogController.listBlogs.isEmpty) {
      _blogController.fetchBlogList(reset: true);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 250) {
      _blogController.fetchBlogList(reset: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFCF8),
      appBar: AppBar(
        title: AppText(
          'All Blogs'.tr,
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        backgroundColor: AppColors.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search Bar (400ms debounced in controller)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            color: Colors.white,
            child: Column(
              children: [
                TextField(
                  controller: _blogController.searchController,
                  maxLength: 100,
                  onChanged: _blogController.onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search blogs (e.g. Makar Sankranti, Vastu)...'.tr,
                    hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                    counterText: '',
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFC46A0A)),
                    suffixIcon: Obx(() {
                      final hasText = _blogController.searchQuery.value.isNotEmpty ||
                          _blogController.isFiltering;
                      if (!hasText) return const SizedBox.shrink();
                      return IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.grey),
                        onPressed: _blogController.clearFilters,
                      );
                    }),
                    filled: true,
                    fillColor: const Color(0xFFFDF6EC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: const Color(0xFFD1A167).withOpacity(0.3)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: const Color(0xFFD1A167).withOpacity(0.3)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFC46A0A), width: 1.4),
                    ),
                  ),
                ),
                // Active tag / category filter chips
                Obx(() {
                  if (_blogController.selectedTags.isEmpty &&
                      _blogController.selectedType.value.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (_blogController.selectedType.value.isNotEmpty)
                                Chip(
                                  label: Text(
                                    _blogController.selectedType.value.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF9A4F04),
                                    ),
                                  ),
                                  backgroundColor: const Color(0xFFC46A0A).withOpacity(0.12),
                                  deleteIconColor: const Color(0xFF9A4F04),
                                  onDeleted: () => _blogController.toggleType(_blogController.selectedType.value),
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                ),
                              ..._blogController.selectedTags.map(
                                (tag) => Chip(
                                  label: Text(
                                    '#$tag',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF9A4F04),
                                    ),
                                  ),
                                  backgroundColor: const Color(0xFFC46A0A).withOpacity(0.12),
                                  deleteIconColor: const Color(0xFF9A4F04),
                                  onDeleted: _blogController.clearFilters,
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          Expanded(
            child: Obx(() {
              if (_blogController.isListLoading.value && _blogController.listBlogs.isEmpty) {
                return _buildShimmerList();
              }

              if (_blogController.listBlogs.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.menu_book_outlined, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        AppText(
                          _blogController.isFiltering
                              ? 'No matching blogs found.'.tr
                              : 'No blogs available.'.tr,
                          color: Colors.grey.shade600,
                          fontSize: 15,
                        ),
                        if (_blogController.isFiltering) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _blogController.clearFilters,
                            child: const Text(
                              'Clear Filters',
                              style: TextStyle(
                                color: Color(0xFFC46A0A),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                color: const Color(0xFFC46A0A),
                onRefresh: () => _blogController.fetchBlogList(reset: true),
                child: ListView.builder(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: _blogController.listBlogs.length +
                      (_blogController.isLoadingMore.value ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= _blogController.listBlogs.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFC46A0A),
                            strokeWidth: 2.2,
                          ),
                        ),
                      );
                    }

                    final blog = _blogController.listBlogs[index];
                    final imageUrl = blog.displayImageUrl;
                    final displayDate = blog.publishedDate.isNotEmpty
                        ? blog.publishedDate
                        : DateFormat('dd MMM yyyy').format(blog.createdAt);

                    return GestureDetector(
                      onTap: () {
                        if (blog.slug.isEmpty) return;
                        Get.to(() => BlogDetailScreen(
                              slug: blog.slug,
                              blogColor: AppColors.primaryColor,
                              imageUrl: imageUrl,
                              initialBlog: blog,
                            ));
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF1A1208).withOpacity(0.08),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(14),
                                topRight: Radius.circular(14),
                              ),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: CustomImageWidget(
                                  imagePath: imageUrl,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (blog.type != null && blog.type!.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFC46A0A).withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            blog.type!.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF9A4F04),
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                      const Spacer(),
                                      if (blog.readingTimeLabel.isNotEmpty)
                                        Text(
                                          blog.readingTimeLabel,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  AppText(
                                    blog.title,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF1A1208),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    height: 1.35,
                                  ),
                                  if (blog.subtitle.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      blog.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF6B5A42),
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_rounded,
                                        size: 12,
                                        color: Color(0xFF6B5A42),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          '$displayDate  •  ${blog.formattedViews} views',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Color(0xFF6B5A42),
                                          ),
                                        ),
                                      ),
                                      const Text(
                                        'Read more',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFC46A0A),
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 10,
                                        color: Color(0xFFC46A0A),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      itemBuilder: (context, index) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1A1208).withOpacity(0.06)),
        ),
        child: Shimmer.fromColors(
          baseColor: Colors.grey.shade200,
          highlightColor: Colors.grey.shade50,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AspectRatio(
                aspectRatio: 16 / 9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(14),
                      topRight: Radius.circular(14),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 72,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 60,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 220,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 140,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 70,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
