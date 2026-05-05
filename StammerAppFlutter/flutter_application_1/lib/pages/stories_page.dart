import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/pages/add_child_dialog.dart';
import 'package:flutter_application_1/pages/login_page.dart';
import 'package:flutter_application_1/pages/story_details_page.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../services/story_service.dart';
import '../models/story.dart';
import 'package:google_fonts/google_fonts.dart';
import 'breathing_exercise_screen.dart';
import '../config/api_config.dart';

String fixUrl(String url) {
  if (url.startsWith('http')) return url;
  return '${ApiConfig.baseUrl}$url';
}

class StoriesPage extends StatefulWidget {
  final void Function(String) onLanguageChanged;
  final Locale currentLocale;

  const StoriesPage({
    super.key,
    required this.onLanguageChanged,
    required this.currentLocale,
  });

  @override
  State<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends State<StoriesPage> {
  String selectedLanguage = "en";
  final FocusNode _searchFocus = FocusNode();
  final PageController _controller = PageController(viewportFraction: 0.75);

  // --- NEW: store the Future so we can refresh it on demand ---
  late Future<List<Story>> _storiesFuture;

  @override
  void initState() {
    super.initState();
    selectedLanguage = widget.currentLocale.languageCode;
    _controller.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.unfocus());

    // initial fetch
    _storiesFuture = StoryService().getStories();
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  // --- NEW: helper to re-fetch stories and rebuild the FutureBuilder ---
  Future<void> _fetchStories() async {
    setState(() {
      _storiesFuture = StoryService().getStories();
    });
  }

  // Convenience alias (matches earlier naming)

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Directionality(
      textDirection:
          selectedLanguage == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- Header ----
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      t.myStories,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade200,
                            borderRadius: BorderRadius.circular(25),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedLanguage,
                              icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: Colors.black),
                              dropdownColor: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.black87,
                                fontFamily: selectedLanguage == 'ar'
                                    ? GoogleFonts.tajawal().fontFamily
                                    : GoogleFonts.quicksand().fontFamily,
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: "en",
                                  child: Row(
                                    children: [
                                      const Text("🇬🇧",
                                          style: TextStyle(fontSize: 16)),
                                      const SizedBox(width: 6),
                                      Text(
                                        "English",
                                        style: GoogleFonts.quicksand(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: "ar",
                                  child: Row(
                                    children: [
                                      const Text("🇸🇦",
                                          style: TextStyle(fontSize: 16)),
                                      const SizedBox(width: 6),
                                      Text(
                                        "العربية",
                                        style: GoogleFonts.tajawal(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  if (!mounted) return;
                                  setState(() => selectedLanguage = value);
                                  widget.onLanguageChanged(value);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          height: 38,
                          width: 38,
                          decoration: BoxDecoration(
                            color: Colors.orange.shade200,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.logout,
                                color: Colors.black, size: 20),
                            tooltip: t.logout,
                            onPressed: () async {
                              await AuthService().logout();
                              if (context.mounted) {
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const LoginPage()),
                                  (route) => false,
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // ---- Search bar ----
                Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(50),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(Icons.search, size: 28),
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: t.searchStory,
                            border: InputBorder.none,
                            hintStyle: const TextStyle(
                                fontSize: 18,
                                color: Colors.black,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                Expanded(
                  child: FutureBuilder<List<Story>>(
                    // --- USE THE controllable future ---
                    future: _storiesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (snapshot.hasError) {
                        final error = snapshot.error.toString();

                        if (error.contains("add your child")) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  t.addChildBeforeStories, // 👈 localized text
                                  style: const TextStyle(fontSize: 18),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton(
                                  onPressed: () async {
                                    final added = await showDialog<bool>(
                                      context: context,
                                      barrierDismissible:
                                          false, // user must submit or close
                                      builder: (context) =>
                                          const AddChildDialog(),
                                    );

                                    // refresh if child was added successfully
                                    if (added == true) {
                                      // use the new fetch helper
                                      await _fetchStories();
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green.shade100,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24, vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    t.addChild, // 👈 localized text from ARB
                                    style: const TextStyle(
                                      color: Color.fromARGB(255, 6, 94, 9),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        // 🧩 Otherwise show general error
                        return Center(child: Text("Error: ${snapshot.error}"));
                      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return Center(child: Text(t.stories));
                      }

                      final stories = snapshot.data!;
                      return ListView(
                        children: [
                          _buildLevelRow(1, stories, t),
                          _buildLevelRow(2, stories, t),
                          _buildLevelRow(3, stories, t),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 100.0),
          child: FloatingActionButton.extended(
            backgroundColor: Colors.green.shade100,
            icon: const Icon(
              Icons.air,
              color: Color.fromARGB(255, 36, 107, 38),
            ),
            label: Text(
              t.breath, // 👈 LOCALIZED
              style: const TextStyle(
                color: Color.fromARGB(255, 36, 107, 38),
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BreathingExerciseScreen(),
                ),
              );

              if (result is Map && result['refresh'] == true) {
                await _fetchStories();
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLevelRow(int level, List<Story> stories, AppLocalizations t) {
    final levelStories = stories.where((s) => s.level == level).toList();
    if (levelStories.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "${t.level} $level",
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: levelStories.length,
            itemBuilder: (context, index) {
              final story = levelStories[index];
              final storyLoc = story.localizations[selectedLanguage];
              final coverImage = storyLoc?.coverImage;

              final imageUrl = (coverImage != null && coverImage.isNotEmpty)
                  ? fixUrl(coverImage)
                  : null;

              return GestureDetector(
                onTap: story.locked
                    ? null
                    : () async {
                        // --- AWAIT the detail page, then refresh if requested ---
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => StoryDetailPage(
                              story: story,
                              selectedLanguage: selectedLanguage,
                            ),
                          ),
                        );

                        if (result is Map && result['refresh'] == true) {
                          await _fetchStories();
                        }
                      },
                child: Container(
                  width: 150,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: Colors.grey[100],
                  ),
                  clipBehavior: Clip.hardEdge, // ✅ Forces clipping for Stack
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 🖼️ Story Cover Image
                      Expanded(
                        child: Stack(
                          children: [
                            // 🖼️ Cover image
                            imageUrl != null
                                ? ColorFiltered(
                                    colorFilter: story.locked
                                        ? const ColorFilter.mode(
                                            Colors.grey, BlendMode.saturation)
                                        : const ColorFilter.mode(
                                            Colors.transparent,
                                            BlendMode.multiply),
                                    child: Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      loadingBuilder:
                                          (context, child, progress) {
                                        if (progress == null) return child;
                                        return const Center(
                                            child: CircularProgressIndicator());
                                      },
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              Container(
                                        color: Colors.grey[400],
                                        child: const Icon(Icons.broken_image,
                                            color: Colors.white, size: 40),
                                      ),
                                    ),
                                  )
                                : Container(
                                    color: Colors.grey[400],
                                    child: const Icon(Icons.image_not_supported,
                                        color: Colors.white, size: 40),
                                  ),

                            // 🔒 Lock overlay (kept as-is)
                            if (story.locked)
                              Positioned.fill(
                                child: Container(
                                  color: Colors.black.withOpacity(0.5),
                                  child: const Center(
                                    child: Icon(Icons.lock,
                                        color: Colors.white, size: 40),
                                  ),
                                ),
                              ),

                            // 🌫️ Blurred progress overlay
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: ClipRRect(
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(20),
                                  bottomRight: Radius.circular(20),
                                ),
                                child: BackdropFilter(
                                  filter:
                                      ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Container(
                                    color: Colors.black.withOpacity(0.25),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Center(
                                          child: Text(
                                            "  ${t.progress}",
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),

                                        // 🔘 Circular indicator
                                        SizedBox(
                                          width: 30,
                                          height: 30,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              CircularProgressIndicator(
                                                value: story.progress / 100,
                                                strokeWidth: 3,
                                                backgroundColor: Colors.white
                                                    .withOpacity(0.2),
                                                valueColor:
                                                    const AlwaysStoppedAnimation<
                                                        Color>(Colors.orange),
                                              ),
                                              Center(
                                                child: Text(
                                                  "${story.progress.toStringAsFixed(0)}%",
                                                  style: const TextStyle(
                                                    fontSize: 9,
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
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
        const SizedBox(height: 30),
      ],
    );
  }
}
