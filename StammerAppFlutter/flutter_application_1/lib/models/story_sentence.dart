class StorySentence {
  final int id;
  final int storyId;
  final int orderIndex;
  final String turnType; // "narrator" or "kid"
  final Map<String, SentenceLocalization> localizations;
  final List<String> images; // optional list of image URLs

  StorySentence({
    required this.id,
    required this.storyId,
    required this.orderIndex,
    required this.turnType,
    required this.localizations,
    required this.images,
  });

  factory StorySentence.fromJson(Map<String, dynamic> json) {
    final locs = <String, SentenceLocalization>{};

    final locData = json['localizations'];
    if (locData != null) {
      // ✅ Case 1: localizations is a list of objects
      if (locData is List) {
        for (var loc in locData) {
          if (loc is Map<String, dynamic>) {
            final lang = loc['language_code'] ?? 'en';
            locs[lang] = SentenceLocalization.fromJson(loc);
          }
        }
      }
      // ✅ Case 2: localizations is a map keyed by language codes
      else if (locData is Map<String, dynamic>) {
        locData.forEach((lang, locJson) {
          if (locJson is Map<String, dynamic>) {
            locs[lang] = SentenceLocalization.fromJson(locJson);
          }
        });
      }
    }

    // ✅ Normalize image paths with base URL prefix if missing
    final List<String> imgs = [];
    if (json['images'] != null && json['images'] is List) {
      for (var i in json['images']) {
        final path = i.toString();
        if (path.startsWith('/static/')) {
          imgs.add('http://10.0.2.2:8000$path');
        } else {
          imgs.add(path);
        }
      }
    }

    return StorySentence(
      id: json['id'],
      storyId: json['story_id'],
      orderIndex: json['order_index'],
      turnType: json['turn_type'],
      localizations: locs,
      images: imgs,
    );
  }
}

class SentenceLocalization {
  final String? text;
  final String? audio;

  SentenceLocalization({this.text, this.audio});

  factory SentenceLocalization.fromJson(Map<String, dynamic> json) {
    String? audioPath = json['audio'];
    if (audioPath != null && audioPath.startsWith('/static/')) {
      audioPath = 'http://10.0.2.2:8000$audioPath';
    }

    return SentenceLocalization(
      text: json['text'],
      audio: audioPath,
    );
  }
}
