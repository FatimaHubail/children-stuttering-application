// lib/models/story.dart

class Story {
  final int id;
  final int level;
  final bool locked;
  final Map<String, StoryLocalization> localizations;
  final double progress;
  final int? sentenceCount; // typed field

  Story({
    required this.id,
    required this.level,
    required this.locked,
    required this.localizations,
    required this.progress,
    this.sentenceCount,
  });

  factory Story.fromJson(Map<String, dynamic> json) {
    final locs = <String, StoryLocalization>{};

    if (json['localizations'] != null && json['localizations'] is List) {
      for (var loc in json['localizations']) {
        if (loc is Map<String, dynamic>) {
          final lang = (loc['language_code'] ?? 'en').toString();
          locs[lang] = StoryLocalization.fromJson(loc);
        }
      }
    }

    // Parse sentence_count defensively: may be int or string or missing
    int? parsedSentenceCount;
    try {
      final sc = json['sentence_count'];
      if (sc != null) {
        parsedSentenceCount = sc is int ? sc : int.tryParse(sc.toString());
      }
    } catch (_) {
      parsedSentenceCount = null;
    }

    // parse progress percentage defensively
    double parsedProgress = 0.0;
    try {
      final p = json['progress_percentage'];
      if (p != null) {
        parsedProgress =
            p is num ? p.toDouble() : double.tryParse(p.toString()) ?? 0.0;
      }
    } catch (_) {
      parsedProgress = 0.0;
    }

    return Story(
      id: json['id'] is int
          ? json['id'] as int
          : int.parse(json['id'].toString()),
      level: json['level'] is int
          ? json['level'] as int
          : int.tryParse(json['level'].toString()) ?? 0,
      locked: json['locked'] ?? false,
      localizations: locs,
      progress: parsedProgress,
      sentenceCount: parsedSentenceCount,
    );
  }
}

class StoryLocalization {
  final String? title;
  final String? description;
  final String? coverImage;

  StoryLocalization({
    this.title,
    this.description,
    this.coverImage,
  });

  factory StoryLocalization.fromJson(Map<String, dynamic> json) {
    return StoryLocalization(
      title: json['title_localized']?.toString(),
      description: json['description_localized']?.toString(),
      coverImage: json['cover_image']?.toString(),
    );
  }
}
