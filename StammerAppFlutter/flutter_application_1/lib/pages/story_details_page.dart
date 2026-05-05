// lib/pages/story_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../models/story.dart';
import 'story_player_page.dart';
import '../config/api_config.dart';

String fixUrl(String url) {
  if (url.startsWith('http')) return url;
  return '${ApiConfig.baseUrl}$url';
}

class StoryDetailPage extends StatelessWidget {
  final Story story;
  final String selectedLanguage;

  const StoryDetailPage({
    super.key,
    required this.story,
    required this.selectedLanguage,
  });

  @override
  Widget build(BuildContext context) {
    final loc = story.localizations[selectedLanguage] ??
        story.localizations.values.first;
    final coverUrl = (loc.coverImage != null && loc.coverImage!.isNotEmpty)
        ? fixUrl(loc.coverImage!)
        : null;

    // localization
    final t = AppLocalizations.of(context)!;
    final startStoryLabel = t.startStory;
    final storiesLabel = t.stories;
    final levelLabel = t.level;
    final int shownSentenceCount = story.sentenceCount ?? 0;

    final isRtl = selectedLanguage == 'ar';
    final textDirection = isRtl ? TextDirection.rtl : TextDirection.ltr;

    // theme accents
    final orange = Colors.orange.shade200;
    final green = Colors.green.shade200;

    // try to read sentenceCount if the Story model exposes it; fall back to null
    try {} catch (_) {}

    // make the cover taller so entire image can be shown better
    return Directionality(
      textDirection: textDirection,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: orange,
          centerTitle: true,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.black),
          title: Text(
            t.storyDetails, // 👈 localized title
            style: const TextStyle(color: Colors.black),
          ),
        ),
        body: LayoutBuilder(builder: (context, constraints) {
          // taller cover height for better whole-image display
          final coverHeight = (constraints.maxWidth > 800)
              ? 620.0
              : (constraints.maxWidth > 600 ? 520.0 : 420.0);

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Cover: show entire image (contain) with soft background
                Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.hardEdge,
                  child: Container(
                    color: green.withOpacity(0.06),
                    width: 280,
                    child: SizedBox(
                      height: coverHeight,
                      width: double.infinity,
                      child: coverUrl != null
                          ? Image.network(
                              coverUrl,
                              fit: BoxFit.contain, // show entire image
                              alignment: Alignment.center,
                              errorBuilder: (_, __, ___) => _placeholderCover(
                                  coverHeight, context, orange),
                            )
                          : _placeholderCover(coverHeight, context, orange),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _infoChip(
                        label: '$levelLabel: ${story.level}', color: orange),
                    const SizedBox(width: 10),
                    _infoChip(
                        label: '${t.sentences}: $shownSentenceCount',
                        color: green),
                    const SizedBox(width: 10),
                  ],
                ),

                const SizedBox(height: 18),

                // Title (moving title below the cover instead of overlay)
                Text(
                  loc.title ?? storiesLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                // Description (plain, no card)
                Text(
                  loc.description ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 17, height: 1.45, color: Colors.black87),
                ),

                const SizedBox(height: 26),

                // Action: Start Story only (primary). 'My Stories' removed.
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 36, vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28)),
                    elevation: 3,
                  ),
                  icon: const Icon(Icons.play_arrow,
                      color: Colors.white, size: 22),
                  label: Text(
                    startStoryLabel,
                    style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white,
                        fontWeight: FontWeight.w600),
                  ),
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StoryPlayerPage(
                          story: story, // <-- pass the full Story object
                          selectedLanguage: selectedLanguage,
                        ),
                      ),
                    );

                    if (result is Map && result['refresh'] == true) {
                      Navigator.pop(context, {'refresh': true});
                    }
                  },
                ),

                const SizedBox(height: 26),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _placeholderCover(double height, BuildContext context, Color accent) {
    return Container(
      height: height,
      width: double.infinity,
      color: accent.withOpacity(0.12),
      child: Center(
        child: Icon(
          Icons.photo_library,
          size: 80,
          color: accent.withOpacity(0.9),
        ),
      ),
    );
  }
}

Widget _infoChip({required String label, required Color color}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color.withOpacity(0.18),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: color.withOpacity(0.35)),
    ),
    child: Row(
      children: [
        Icon(Icons.circle, size: 8, color: color),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(
                color: Colors.black87, fontWeight: FontWeight.w600)),
      ],
    ),
  );
}
