import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/core/widgets/custom_app_bar.dart';
import 'package:astro_user/core/widgets/custom_image_widget.dart';
import 'package:astro_user/features/home/presentation/controllers/blog_controller.dart';
import 'package:astro_user/features/home/data/models/blog_model.dart';
import 'blog_list_screen.dart';

class BlogDetailScreen extends StatefulWidget {
  final String slug;
  final Color blogColor;
  final String imageUrl;
  final BlogModel? initialBlog;

  const BlogDetailScreen({
    Key? key,
    required this.slug,
    required this.blogColor,
    required this.imageUrl,
    this.initialBlog,
  }) : super(key: key);

  @override
  State<BlogDetailScreen> createState() => _BlogDetailScreenState();
}

class _BlogDetailScreenState extends State<BlogDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _headingKeys = {};
  final Set<int> _expandedFaqIndexes = {0}; // First FAQ expanded by default

  BlogModel? _blog;
  bool _isLoading = true;
  bool _showAllToc = false;

  @override
  void initState() {
    super.initState();
    _blog = widget.initialBlog;
    _fetchBlogDetail();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchBlogDetail() async {
    final controller = Get.find<BlogController>();
    final result = await controller.fetchBlogBySlug(widget.slug);
    if (mounted) {
      setState(() {
        if (result != null) {
          _blog = result;
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _launchExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _copyLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Link copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _scrollToHeading(String id) {
    final key = _headingKeys[id];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth >= 640;

    final bgColor = isDark ? const Color(0xFF14110C) : Colors.white;
    final headingColor = isDark ? Colors.white : const Color(0xFF1A1208);
    final mutedColor = isDark ? const Color(0xFFD1A167) : const Color(0xFF6B5A42);
    final bodyColor = isDark ? const Color(0xE6FEF3C7) : const Color(0xFF2B2113);
    final accentColor = isDark ? const Color(0xFFD1A167) : const Color(0xFFC46A0A);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: CustomAppBar(
        title: 'Blog Details'.tr,
        backgroundColor: isDark ? const Color(0xFF1C1710) : Colors.white,
        iconColor: headingColor,
        elevation: 0.5,
      ),
      body: RefreshIndicator(
        color: accentColor,
        onRefresh: _fetchBlogDetail,
        child: _isLoading && _blog == null
            ? _buildLoadingSkeleton()
            : _blog == null
                ? Center(
                    child: AppText(
                      'Could not load blog detail.'.tr,
                      fontSize: 15,
                      color: mutedColor,
                    ),
                  )
                : SingleChildScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Category pill
                        if (_blog!.type != null && _blog!.type!.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFC46A0A).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _blog!.type!.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF9A4F04),
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // 1. Title (h1)
                        Text(
                          _blog!.title,
                          style: TextStyle(
                            fontSize: isTablet ? 30 : 26,
                            fontWeight: FontWeight.w700,
                            color: headingColor,
                            height: 1.25,
                          ),
                        ),

                        // Subtitle
                        if (_blog!.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            _blog!.subtitle,
                            style: TextStyle(
                              fontSize: 15.5,
                              color: mutedColor,
                              height: 1.5,
                            ),
                          ),
                        ],

                        const SizedBox(height: 14),

                        // Meta row: author + published_date + views + reading time
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (_blog!.author.isNotEmpty)
                              _buildMetaChip(Icons.person_outline_rounded, _blog!.author, mutedColor),
                            _buildMetaChip(
                              Icons.calendar_today_rounded,
                              _blog!.publishedDate.isNotEmpty
                                  ? _blog!.publishedDate
                                  : DateFormat('MMM dd, yyyy').format(_blog!.createdAt),
                              mutedColor,
                            ),
                            _buildMetaChip(
                              Icons.visibility_outlined,
                              '${_blog!.formattedViews} views',
                              mutedColor,
                            ),
                            if (_blog!.readingTimeLabel.isNotEmpty)
                              _buildMetaChip(
                                Icons.schedule_rounded,
                                _blog!.readingTimeLabel,
                                mutedColor,
                              ),
                          ],
                        ),

                        const SizedBox(height: 18),

                        // 2. Cover image (fixed 16:9 aspect ratio, shimmer placeholder)
                        if ((_blog!.displayImageUrl.isNotEmpty ? _blog!.displayImageUrl : widget.imageUrl)
                            .isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: CustomImageWidget(
                                imagePath: _blog!.displayImageUrl.isNotEmpty
                                    ? _blog!.displayImageUrl
                                    : widget.imageUrl,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // 3. Share buttons (WhatsApp, X, LinkedIn, Facebook, Copy Link)
                        _buildShareRow(_blog!, isDark, mutedColor),

                        const SizedBox(height: 20),

                        // 4. Quick Answer callout box (show only if quick_answer is non-empty)
                        if (_blog!.quickAnswer.trim().isNotEmpty) ...[
                          _buildQuickAnswerBox(_blog!.quickAnswer.trim(), isDark, bodyColor),
                          const SizedBox(height: 20),
                        ],

                        // 5. Collapsible "In This Article" Table of Contents
                        if (_blog!.toc.isNotEmpty) ...[
                          _buildTocSection(_blog!.toc, isDark, headingColor, accentColor, mutedColor),
                          const SizedBox(height: 22),
                        ],

                        // Skeleton loading if fetching full detail content
                        if (_isLoading && _blog!.content.isEmpty)
                          _buildContentSkeleton(),

                        // 6. Article HTML body (exact website styling rules)
                        if (_blog!.content.trim().isNotEmpty)
                          _buildHtmlContent(
                            _blog!.content,
                            isDark: isDark,
                            isTablet: isTablet,
                            bodyColor: bodyColor,
                            headingColor: headingColor,
                            accentColor: accentColor,
                            mutedColor: mutedColor,
                          ),

                        // 7. FAQ Accordion section (first item expanded by default)
                        if (_blog!.faqs.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          Text(
                            'Frequently Asked Questions',
                            style: TextStyle(
                              fontSize: isTablet ? 26 : 22,
                              fontWeight: FontWeight.w600,
                              color: headingColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildFaqSection(_blog!.faqs, isDark, headingColor, bodyColor, accentColor),
                        ],

                        // 8. Tag chips (tapping triggers search?tags=<tag>)
                        if (_blog!.blogTags.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          Text(
                            'Related Topics',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: mutedColor,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _blog!.blogTags
                                .map(
                                  (tag) => ActionChip(
                                    label: Text(
                                      '#$tag',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? const Color(0xFFFDE68A)
                                            : const Color(0xFF9A4F04),
                                      ),
                                    ),
                                    backgroundColor: isDark
                                        ? const Color(0xFFD1A167).withOpacity(0.16)
                                        : const Color(0xFFC46A0A).withOpacity(0.1),
                                    side: BorderSide(
                                      color: isDark
                                          ? const Color(0xFFD1A167).withOpacity(0.3)
                                          : const Color(0xFFC46A0A).withOpacity(0.25),
                                    ),
                                    shape: const StadiumBorder(),
                                    onPressed: () {
                                      final blogCtrl = Get.find<BlogController>();
                                      blogCtrl.filterByTag(tag);
                                      Get.to(() => const BlogListScreen());
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildShareRow(BlogModel blog, bool isDark, Color mutedColor) {
    final shareUrl = blog.shareUrl;
    final encodedUrl = Uri.encodeComponent(shareUrl);
    final encodedTitle = Uri.encodeComponent(blog.title);

    return Row(
      children: [
        Text(
          'Share:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: mutedColor,
          ),
        ),
        const SizedBox(width: 10),
        _shareButton(
          tooltip: 'WhatsApp',
          icon: Icons.chat_rounded,
          color: const Color(0xFF25D366),
          onTap: () => _launchExternalUrl('https://wa.me/?text=$encodedTitle%20$encodedUrl'),
        ),
        _shareButton(
          tooltip: 'X',
          icon: Icons.alternate_email_rounded,
          color: isDark ? Colors.white : const Color(0xFF1A1208),
          onTap: () => _launchExternalUrl(
            'https://twitter.com/intent/tweet?text=$encodedTitle&url=$encodedUrl',
          ),
        ),
        _shareButton(
          tooltip: 'LinkedIn',
          icon: Icons.work_outline_rounded,
          color: const Color(0xFF0A66C2),
          onTap: () => _launchExternalUrl(
            'https://www.linkedin.com/sharing/share-offsite/?url=$encodedUrl',
          ),
        ),
        _shareButton(
          tooltip: 'Facebook',
          icon: Icons.facebook_rounded,
          color: const Color(0xFF1877F2),
          onTap: () => _launchExternalUrl(
            'https://www.facebook.com/sharer/sharer.php?u=$encodedUrl',
          ),
        ),
        _shareButton(
          tooltip: 'Copy Link',
          icon: Icons.link_rounded,
          color: const Color(0xFFC46A0A),
          onTap: () => _copyLink(shareUrl),
        ),
        const Spacer(),
        IconButton(
          tooltip: 'More',
          icon: Icon(Icons.share_outlined, size: 20, color: mutedColor),
          onPressed: () => Share.share('${blog.title}\n$shareUrl'),
        ),
      ],
    );
  }

  Widget _shareButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: color),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAnswerBox(String text, bool isDark, Color bodyColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFFD1A167).withOpacity(0.12)
            : const Color(0xFFFDF6EC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? const Color(0xFFD1A167).withOpacity(0.3)
              : const Color(0xFFD1A167).withOpacity(0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFC46A0A).withOpacity(0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'QUICK ANSWER',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF9A4F04),
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: TextStyle(
              fontSize: 15.5,
              height: 1.6,
              color: bodyColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTocSection(
    List<BlogTocItem> toc,
    bool isDark,
    Color headingColor,
    Color accentColor,
    Color mutedColor,
  ) {
    final visibleItems = _showAllToc ? toc : toc.take(8).toList();
    int h2Counter = 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F1A12) : const Color(0xFFFFFBF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? const Color(0xFFD1A167).withOpacity(0.25)
              : const Color(0xFF1A1208).withOpacity(0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.toc_rounded, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Text(
                'In This Article',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: headingColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...visibleItems.map((item) {
            final isH3 = item.level == 'h3';
            if (!isH3) h2Counter++;
            return InkWell(
              onTap: () => _scrollToHeading(item.id),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: EdgeInsets.only(
                  left: isH3 ? 18 : 2,
                  top: 6,
                  bottom: 6,
                  right: 6,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isH3)
                      Text(
                        '$h2Counter. ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      )
                    else
                      Text(
                        '• ',
                        style: TextStyle(fontSize: 14, color: mutedColor),
                      ),
                    Expanded(
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: isH3 ? 13.5 : 14,
                          fontWeight: isH3 ? FontWeight.w500 : FontWeight.w600,
                          color: isH3 ? mutedColor : headingColor,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (toc.length > 8) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => setState(() => _showAllToc = !_showAllToc),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
              ),
              child: Text(
                _showAllToc ? 'Show less' : 'Show all (${toc.length})',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHtmlContent(
    String html, {
    required bool isDark,
    required bool isTablet,
    required Color bodyColor,
    required Color headingColor,
    required Color accentColor,
    required Color mutedColor,
  }) {
    final tableBorderColor = isDark
        ? 'rgba(209, 161, 103, 0.25)'
        : 'rgba(26, 18, 8, 0.12)';
    final tableHeaderBg = isDark ? 'rgba(209, 161, 103, 0.15)' : '#fdf6ec';
    final tableStripeBg = isDark
        ? 'rgba(255, 255, 255, 0.03)'
        : 'rgba(253, 246, 236, 0.45)';
    final h3Color = isDark ? '#fef3c7' : '#1a1208';
    final h5Color = isDark ? '#fde68a' : '#2b2113';
    final h6Color = isDark ? '#d1a167' : '#6b5a42';
    final linkColor = isDark ? '#D1A167' : '#C46A0A';
    final h12Color = isDark ? '#ffffff' : '#1a1208';

    return HtmlWidget(
      html,
      textStyle: TextStyle(
        fontSize: isTablet ? 16 : 15.5,
        height: 1.6,
        color: bodyColor,
      ),
      onTapUrl: (url) {
        _launchExternalUrl(url);
        return true;
      },
      customStylesBuilder: (element) {
        final tag = element.localName?.toLowerCase() ?? '';
        final classes = element.classes;

        if (classes.contains('sp-quick-answer-label')) {
          return {
            'display': 'inline-block',
            'background-color': 'rgba(196, 106, 10, 0.12)',
            'color': '#9a4f04',
            'font-size': '12px',
            'font-weight': '700',
            'text-transform': 'uppercase',
            'letter-spacing': '0.05em',
            'padding': '4px 12px',
            'border-radius': '999px',
            'margin-bottom': '8px',
          };
        }

        if (classes.contains('sp-table-scroll')) {
          return {
            'border': '1px solid $tableBorderColor',
            'border-radius': '14px',
            'margin': '16px 0',
          };
        }

        if (classes.contains('sp-img-sm')) {
          return {'width': isTablet ? '35%' : '100%', 'max-width': '100%'};
        }
        if (classes.contains('sp-img-md')) {
          return {'width': isTablet ? '55%' : '100%', 'max-width': '100%'};
        }
        if (classes.contains('sp-img-lg')) {
          return {'width': isTablet ? '80%' : '100%', 'max-width': '100%'};
        }
        if (classes.contains('sp-img-full')) {
          return {'width': '100%', 'max-width': '100%'};
        }
        if (classes.contains('sp-align-left')) {
          return {'text-align': 'left', 'margin': '12px auto 12px 0'};
        }
        if (classes.contains('sp-align-center')) {
          return {'text-align': 'center', 'margin': '12px auto'};
        }
        if (classes.contains('sp-align-right')) {
          return {'text-align': 'right', 'margin': '12px 0 12px auto'};
        }

        switch (tag) {
          case 'h1':
            return {
              'font-size': isTablet ? '30px' : '26px',
              'font-weight': '700',
              'margin': '30px 0 11px 0',
              'color': h12Color,
              'line-height': '1.25',
            };
          case 'h2':
            return {
              'font-size': isTablet ? '26px' : '22px',
              'font-weight': '600',
              'margin': '28px 0 10px 0',
              'color': h12Color,
              'line-height': '1.3',
            };
          case 'h3':
            return {
              'font-size': isTablet ? '20px' : '18px',
              'font-weight': '600',
              'margin': '22px 0 8px 0',
              'color': h3Color,
              'line-height': '1.35',
            };
          case 'h4':
            return {
              'font-size': isTablet ? '18px' : '16.5px',
              'font-weight': '600',
              'margin': '19px 0 7px 0',
              'color': h3Color,
              'line-height': '1.35',
            };
          case 'h5':
            return {
              'font-size': '15.5px',
              'font-weight': '600',
              'margin': '17px 0 6px 0',
              'color': h5Color,
              'line-height': '1.4',
            };
          case 'h6':
            return {
              'font-size': '13.5px',
              'font-weight': '700',
              'text-transform': 'uppercase',
              'letter-spacing': '0.04em',
              'margin': '14px 0 6px 0',
              'color': h6Color,
            };
          case 'p':
            return {
              'margin-bottom': '12px',
              'line-height': '1.6',
            };
          case 'ul':
          case 'ol':
            return {
              'padding-left': '24px',
              'margin-bottom': '20px',
            };
          case 'li':
            return {
              'margin-bottom': '8px',
              'line-height': '1.6',
            };
          case 'a':
            return {
              'color': linkColor,
              'text-decoration': 'underline',
            };
          case 'blockquote':
            return {
              'border-left': '3px solid #D1A167',
              'background-color': 'rgba(209, 161, 103, 0.08)',
              'padding': '16px 20px',
              'margin': '16px 0',
              'border-radius': '0 12px 12px 0',
            };
          case 'table':
            return {
              'border-collapse': 'collapse',
              'width': '100%',
            };
          case 'th':
            return {
              'background-color': tableHeaderBg,
              'font-weight': '600',
              'padding': '12px 16px',
              'border-bottom': '1px solid $tableBorderColor',
              'text-align': 'left',
            };
          case 'td':
            return {
              'padding': '11px 16px',
              'border-bottom': '1px solid $tableBorderColor',
            };
          case 'tr':
            final parent = element.parent;
            if (parent?.localName == 'tbody') {
              final idx = parent!.children.indexOf(element);
              if (idx.isOdd) {
                return {'background-color': tableStripeBg};
              }
            }
            return null;
          case 'figure':
            return {
              'margin': '16px 0',
            };
          case 'img':
            return {
              'border-radius': '14px',
              'max-width': '100%',
              'height': 'auto',
            };
          case 'figcaption':
            return {
              'font-size': '13px',
              'color': '#6b5a42',
              'text-align': 'center',
              'margin-top': '8px',
            };
        }
        return null;
      },
      customWidgetBuilder: (element) {
        final tag = element.localName?.toLowerCase();
        final id = element.attributes['id'];

        // Attach GlobalKey to h2/h3 anchors for Table of Contents scrolling
        if ((tag == 'h2' || tag == 'h3') && id != null && id.isNotEmpty) {
          final key = _headingKeys.putIfAbsent(id, () => GlobalKey());
          return Padding(
            key: key,
            padding: EdgeInsets.only(
              top: tag == 'h2' ? 24 : 18,
              bottom: tag == 'h2' ? 8 : 6,
            ),
            child: Text(
              element.text.trim(),
              style: TextStyle(
                fontSize: tag == 'h2'
                    ? (isTablet ? 26 : 22)
                    : (isTablet ? 20 : 18),
                fontWeight: FontWeight.w600,
                color: tag == 'h2'
                    ? headingColor
                    : (isDark ? const Color(0xFFFEF3C7) : const Color(0xFF1A1208)),
                height: 1.3,
              ),
            ),
          );
        }
        return null;
      },
    );
  }

  Widget _buildFaqSection(
    List<BlogFaqItem> faqs,
    bool isDark,
    Color headingColor,
    Color bodyColor,
    Color accentColor,
  ) {
    return Column(
      children: List.generate(faqs.length, (index) {
        final faq = faqs[index];
        final isExpanded = _expandedFaqIndexes.contains(index);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1F1A12) : const Color(0xFFFFFBF5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? const Color(0xFFD1A167).withOpacity(0.25)
                  : const Color(0xFF1A1208).withOpacity(0.1),
            ),
          ),
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedFaqIndexes.remove(index);
                    } else {
                      _expandedFaqIndexes.add(index);
                    }
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          faq.question,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: headingColor,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        color: accentColor,
                      ),
                    ],
                  ),
                ),
              ),
              if (isExpanded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(
                    faq.answer,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: bodyColor,
                      height: 1.55,
                    ),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildContentSkeleton() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade50,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 20,
            width: 220,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(
            6,
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                height: 14,
                width: i == 5 ? 180 : double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 90,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade300,
        highlightColor: Colors.grey.shade100,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 28, width: double.infinity, color: Colors.white),
            const SizedBox(height: 10),
            Container(height: 20, width: 220, color: Colors.white),
            const SizedBox(height: 18),
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 20),
            ...List.generate(
              5,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(height: 16, width: double.infinity, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
