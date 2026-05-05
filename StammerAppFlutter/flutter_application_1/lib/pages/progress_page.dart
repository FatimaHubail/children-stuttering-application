import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import '../../services/kid_service.dart';
import '../config/api_config.dart';
import 'package:flutter/widgets.dart';
import '../main.dart' show routeObserver;

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> with RouteAware {
  bool _loading = true;
  Map<String, dynamic>? progressData;

  @override
  void initState() {
    super.initState();
    _loadProgressData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final modal = ModalRoute.of(context);
    if (modal != null) {
      routeObserver.subscribe(this, modal);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // Called when another route above this one is popped (i.e., we become visible again)
  @override
  void didPopNext() {
    _loadProgressData();
  }

  Future<void> _loadProgressData() async {
    try {
      final kidId = await KidService().getActiveKidId();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');

      final uri =
          Uri.parse('${ApiConfig.baseUrl}/progress/overview?kid_id=$kidId');

      final response = await http.get(
        uri,
        headers: {
          "accept": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      debugPrint("📡 Status code: ${response.statusCode}");
      debugPrint("📄 Response body: ${response.body}");

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (!mounted) return;
        setState(() {
          progressData = decoded;
          _loading = false;
        });
      } else {
        debugPrint("⚠️ Failed to fetch progress: ${response.body}");
        if (!mounted) return;
        setState(() => _loading = false);
      }
    } catch (e) {
      debugPrint("❌ Error loading progress data: $e");
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  // Mapping of DB title (or canonical English title) to ARB key name
  // Add more DB title variants here if needed.
  final Map<String, String> storyKeyMap = {
    "Aliens Can Share": "story_aliens_can_share",
    "الفضائيون يتعلمون المشاركة":
        "story_aliens_can_share", // if DB stores Arabic
    "Princesses Are Brave": "story_princesses_are_brave",
    "أميرات شجاعات": "story_princesses_are_brave",
    "Unicorns Are Helpful": "story_unicorns_are_helpful",
    "وحيدات القرن متعاونات": "story_unicorns_are_helpful",
    "Astrid the Dinosaur Goes to the Dentist": "story_astrid_dinosaur_dentist",
    "زيارة أستريد إلى طبيبة الأسنان": "story_astrid_dinosaur_dentist",
    "Are We in the Woods?": "story_are_we_in_the_woods",
    "هل نحن في الغابة؟": "story_are_we_in_the_woods",
    // add additional mappings here...
  };

  // Returns localized string for known story keys, otherwise returns fallback.
  String tr(AppLocalizations? local, String key, String fallback) {
    if (local == null) return fallback;

    switch (key) {
      case "story_aliens_can_share":
        return local.story_aliens_can_share;
      case "story_princesses_are_brave":
        return local.story_princesses_are_brave;
      case "story_unicorns_are_helpful":
        return local.story_unicorns_are_helpful;
      case "story_astrid_dinosaur_dentist":
        return local.story_astrid_dinosaur_dentist;
      case "story_are_we_in_the_woods":
        return local.story_are_we_in_the_woods;
      default:
        return fallback;
    }
  }

  // small helper: detect Arabic characters to set directionality
  bool isArabicText(String s) {
    for (final codeUnit in s.runes) {
      if ((codeUnit >= 0x0600 && codeUnit <= 0x06FF) ||
          (codeUnit >= 0x0750 && codeUnit <= 0x077F) ||
          (codeUnit >= 0x08A0 && codeUnit <= 0x08FF) ||
          (codeUnit >= 0xFB50 && codeUnit <= 0xFDFF) ||
          (codeUnit >= 0xFE70 && codeUnit <= 0xFEFF)) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final local = AppLocalizations.of(context);
    final data = progressData!;
    final stories = List<Map<String, dynamic>>.from(data["stories"]);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          local?.progressOverview ?? "Progress Overview",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.orange.shade200,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 🧠 Summary Card
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              color: Colors.green.shade100,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    // 🎖️ Level Badge with border
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color.fromARGB(255, 194, 94, 0),
                            width: 3),
                      ),
                      child: CircleAvatar(
                        radius: 40,
                        backgroundColor: Colors.orange.shade200,
                        child: Text(
                          "Lv ${data["level"]}",
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color.fromARGB(255, 194, 94, 0),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    // 🧾 Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data["kid_name"],
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                              "${local?.averageFluency ?? "Average Fluency"}: ${data["average_score"]}%"),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 🔊 Attempts only (no streak)
            ListTile(
              leading: const Icon(Icons.record_voice_over,
                  color: Color.fromARGB(255, 218, 135, 11)),
              title: Text(
                "${data["total_attempts"] ?? 0} ${local?.speechAttempts ?? "Speech Attempts"}",
              ),
              tileColor: Colors.orange.shade100,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),

            const SizedBox(height: 20),

            Text(local?.storyProgress ?? "Story Progress",
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),

            // 📚 Story List
            ...stories.map((story) {
              // parse progress defensively and clamp to [0, 100]
              final raw = story["progress"];
              double progressValue;
              if (raw == null) {
                progressValue = 0.0;
              } else if (raw is num) {
                progressValue = raw.toDouble();
              } else {
                progressValue = double.tryParse(raw.toString()) ?? 0.0;
              }
              final double clampedProgress = progressValue.clamp(0.0, 100.0);
              final double progressFraction =
                  (clampedProgress / 100.0).clamp(0.0, 1.0);

              final dbTitle = (story["title"] ?? "").toString();
              final key = storyKeyMap[dbTitle];
              final localized =
                  (key != null) ? tr(local, key, dbTitle) : dbTitle;

              final arabic = isArabicText(localized);

              return Card(
                color: Colors.green.shade100,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(
                      story["completed"] ? Icons.check_circle : Icons.menu_book,
                      color: story["completed"] ? Colors.green : Colors.green),
                  title: Directionality(
                    textDirection:
                        arabic ? TextDirection.rtl : TextDirection.ltr,
                    child: Text(
                      localized,
                      textAlign: arabic ? TextAlign.right : TextAlign.left,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          "${local?.scoreLabel ?? "Score:"} ${story["score"] ?? 'N/A'}"),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: progressFraction,
                        backgroundColor: Colors.green.shade200,
                        color: Colors.green.shade400,
                        minHeight: 6,
                      ),
                      const SizedBox(height: 4),
                      Text(
                          "${clampedProgress.toStringAsFixed(1)}% ${local?.completedPercent ?? 'completed'}"),
                    ],
                  ),
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }
}
