class BlogTocItem {
  final String level;
  final String id;
  final String label;

  const BlogTocItem({
    required this.level,
    required this.id,
    required this.label,
  });

  factory BlogTocItem.fromJson(Map<String, dynamic> json) {
    return BlogTocItem(
      level: (json['level']?.toString() ?? 'h2').toLowerCase(),
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'level': level,
        'id': id,
        'label': label,
      };
}

class BlogFaqItem {
  final String question;
  final String answer;

  const BlogFaqItem({
    required this.question,
    required this.answer,
  });

  factory BlogFaqItem.fromJson(Map<String, dynamic> json) {
    return BlogFaqItem(
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'question': question,
        'answer': answer,
      };
}

class BlogPagination {
  final int perPage;
  final String? nextCursor;
  final String? prevCursor;
  final bool hasMore;

  const BlogPagination({
    this.perPage = 12,
    this.nextCursor,
    this.prevCursor,
    this.hasMore = false,
  });

  factory BlogPagination.fromJson(Map<String, dynamic> json) {
    return BlogPagination(
      perPage: json['per_page'] is int
          ? json['per_page'] as int
          : int.tryParse(json['per_page']?.toString() ?? '') ?? 12,
      nextCursor: json['next_cursor']?.toString(),
      prevCursor: json['prev_cursor']?.toString(),
      hasMore: json['has_more'] == true || json['has_more'] == 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'per_page': perPage,
        'next_cursor': nextCursor,
        'prev_cursor': prevCursor,
        'has_more': hasMore,
      };
}

class BlogListResponse {
  final List<BlogModel> blogs;
  final BlogPagination pagination;
  final bool fromCache;

  const BlogListResponse({
    required this.blogs,
    required this.pagination,
    this.fromCache = false,
  });
}

class BlogModel {
  final int id;
  final int? languageId;
  final String title;
  final String slug;
  final String url;
  final String subtitle;
  final String tldr;
  final String quickAnswer;
  final String content;
  final String author;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? publishedAt;
  final String publishedDate;
  final String? blogImage;
  final String? blogImageUrl;
  final String? image;
  final String? imageAlt;
  final String? type;
  final List<String> blogTags;
  final String? primaryKeyword;
  final String? metaTitle;
  final String? metaDescription;
  final List<String> metaKeywords;
  final String? robots;
  final String? canonicalUrl;
  final int readingTimeMinutes;
  final String readingTimeLabel;
  final int viewsCount;
  final String formattedViews;
  final List<BlogTocItem> toc;
  final List<BlogFaqItem> faqs;

  BlogModel({
    required this.id,
    this.languageId,
    required this.title,
    required this.slug,
    this.url = '',
    required this.subtitle,
    this.tldr = '',
    this.quickAnswer = '',
    required this.content,
    required this.author,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.publishedAt,
    this.publishedDate = '',
    this.blogImage,
    this.blogImageUrl,
    this.image,
    this.imageAlt,
    this.type,
    this.blogTags = const [],
    this.primaryKeyword,
    this.metaTitle,
    this.metaDescription,
    this.metaKeywords = const [],
    this.robots,
    this.canonicalUrl,
    this.readingTimeMinutes = 0,
    this.readingTimeLabel = '',
    this.viewsCount = 0,
    this.formattedViews = '',
    this.toc = const [],
    this.faqs = const [],
  });

  String get displayImageUrl {
    if (blogImageUrl != null && blogImageUrl!.trim().isNotEmpty) {
      return blogImageUrl!.trim();
    }
    if (image != null && image!.trim().isNotEmpty) {
      return image!.trim();
    }
    if (blogImage != null && blogImage!.trim().isNotEmpty) {
      final raw = blogImage!.trim();
      if (raw.startsWith('http://') || raw.startsWith('https://')) {
        return raw;
      }
      return 'https://suryapathkundli.com/storage/$raw';
    }
    return '';
  }

  String get shareUrl {
    if (url.trim().isNotEmpty) return url.trim();
    if (slug.trim().isNotEmpty) {
      return 'https://suryapathkundli.com/blog/${slug.trim()}';
    }
    return 'https://suryapathkundli.com/blog';
  }

  factory BlogModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['blog_tags'];
    final List<String> tags = rawTags is List
        ? rawTags
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const [];

    final rawMetaKeywords = json['meta_keywords'];
    final List<String> metaKeywords = rawMetaKeywords is List
        ? rawMetaKeywords
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const [];

    final rawToc = json['toc'];
    final List<BlogTocItem> toc = rawToc is List
        ? rawToc
            .whereType<Map>()
            .map((e) => BlogTocItem.fromJson(Map<String, dynamic>.from(e)))
            .where((item) => item.label.isNotEmpty)
            .toList()
        : const [];

    final rawFaqs = json['faqs'];
    final List<BlogFaqItem> faqs = rawFaqs is List
        ? rawFaqs
            .whereType<Map>()
            .map((e) => BlogFaqItem.fromJson(Map<String, dynamic>.from(e)))
            .where((item) => item.question.isNotEmpty && item.answer.isNotEmpty)
            .toList()
        : const [];

    final int readingMinutes = json['reading_time_minutes'] is int
        ? json['reading_time_minutes'] as int
        : int.tryParse(json['reading_time_minutes']?.toString() ?? '') ?? 0;

    final int views = json['views_count'] is int
        ? json['views_count'] as int
        : int.tryParse(json['views_count']?.toString() ?? '') ?? 0;

    return BlogModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      languageId: json['language_id'] is int
          ? json['language_id'] as int
          : int.tryParse(json['language_id']?.toString() ?? ''),
      title: json['title']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      tldr: json['tldr']?.toString() ?? '',
      quickAnswer: json['quick_answer']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      author: json['author']?.toString() ?? '',
      isActive: json['is_active'] == true || json['is_active'] == 1,
      blogImage: json['blog_image']?.toString(),
      blogImageUrl: json['blog_image_url']?.toString(),
      image: json['image']?.toString(),
      imageAlt: json['image_alt']?.toString(),
      type: json['type']?.toString(),
      blogTags: tags,
      primaryKeyword: json['primary_keyword']?.toString(),
      metaTitle: json['meta_title']?.toString(),
      metaDescription: json['meta_description']?.toString(),
      metaKeywords: metaKeywords,
      robots: json['robots']?.toString(),
      canonicalUrl: json['canonical_url']?.toString(),
      readingTimeMinutes: readingMinutes,
      readingTimeLabel: json['reading_time_label']?.toString() ??
          (readingMinutes > 0 ? '$readingMinutes min read' : ''),
      viewsCount: views,
      formattedViews: json['formatted_views']?.toString() ?? views.toString(),
      toc: toc,
      faqs: faqs,
      publishedDate: json['published_date']?.toString() ?? '',
      publishedAt: json['published_at'] != null
          ? DateTime.tryParse(json['published_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'language_id': languageId,
      'title': title,
      'slug': slug,
      'url': url,
      'subtitle': subtitle,
      'tldr': tldr,
      'quick_answer': quickAnswer,
      'content': content,
      'author': author,
      'is_active': isActive,
      'blog_image': blogImage,
      'blog_image_url': blogImageUrl,
      'image': image,
      'image_alt': imageAlt,
      'type': type,
      'blog_tags': blogTags,
      'primary_keyword': primaryKeyword,
      'meta_title': metaTitle,
      'meta_description': metaDescription,
      'meta_keywords': metaKeywords,
      'robots': robots,
      'canonical_url': canonicalUrl,
      'reading_time_minutes': readingTimeMinutes,
      'reading_time_label': readingTimeLabel,
      'views_count': viewsCount,
      'formatted_views': formattedViews,
      'toc': toc.map((e) => e.toJson()).toList(),
      'faqs': faqs.map((e) => e.toJson()).toList(),
      'published_date': publishedDate,
      'published_at': publishedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
