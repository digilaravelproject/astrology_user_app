import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_text.dart';
import '../../../../core/widgets/custom_image_widget.dart';
import 'package:astro_user/features/home/presentation/screens/blog_detail_screen.dart';
import 'package:astro_user/features/home/presentation/controllers/blog_controller.dart';
import 'package:astro_user/features/home/presentation/screens/blog_list_screen.dart';

class AstrologyBlogsSection extends StatelessWidget {
  const AstrologyBlogsSection({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final blogController = Get.find<BlogController>();
    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = (screenWidth - 72) / 2;

    return Obx(() {
      if (blogController.isLoading.value && blogController.blogs.isEmpty) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          height: 175,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: 3,
            itemBuilder: (context, index) {
              return Container(
                width: cardWidth,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                child: Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      }

      if (blogController.blogs.isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primaryColor.withOpacity(0.15)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.menu_book_rounded, color: Color(0xFFB57E2F), size: 20),
                      const SizedBox(width: 8),
                      AppText(
                        'Latest Blogs'.tr,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF5D1E2D),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () {
                      Get.to(() => const BlogListScreen());
                    },
                    child: Row(
                      children: [
                        AppText(
                          'View All'.tr,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF5D1E2D),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_ios, size: 10, color: Color(0xFF5D1E2D)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 175,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                itemCount: blogController.blogs.length,
                itemBuilder: (context, index) {
                  final blog = blogController.blogs[index];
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
                      width: cardWidth,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(12),
                              topRight: Radius.circular(12),
                            ),
                            child: CustomImageWidget(
                              imagePath: imageUrl,
                              height: 90,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AppText(
                                  blog.title,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF2E1A47),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  height: 1.25,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.access_time_rounded, size: 10, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: AppText(
                                        blog.readingTimeLabel.isNotEmpty
                                            ? blog.readingTimeLabel
                                            : displayDate,
                                        fontSize: 9,
                                        color: Colors.grey.shade600,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    });
  }
}
