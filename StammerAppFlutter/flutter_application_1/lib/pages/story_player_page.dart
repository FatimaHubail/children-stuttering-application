import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_application_1/models/story.dart';
import '../services/story_service.dart';
import '../models/story_sentence.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/speech_service.dart';
import '../services/kid_service.dart';
import '../services/audio_service.dart';
import '../config/api_config.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import '../utils/text_compare.dart'; // create this file from step 5

String fixUrl(String url) {
  if (url.startsWith('http')) return url;
  return '${ApiConfig.baseUrl}$url';
}

class StoryPlayerPage extends StatefulWidget {
  final Story story;
  final String selectedLanguage;

  const StoryPlayerPage({
    super.key,
    required this.story,
    required this.selectedLanguage,
  });

  @override
  State<StoryPlayerPage> createState() => _StoryPlayerPageState();
}

class _StoryPlayerPageState extends State<StoryPlayerPage> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  List<StorySentence> _sentences = [];
  int _currentIndex = 0;
  bool _isLoading = true;
  // STT (client transcription)
  // final stt.SpeechToText _stt = stt.SpeechToText();
  // bool _sttAvailable = false;
  // String _liveTranscription = "";
  // bool _isSttListening = false;

  // --- track completion and last score per sentence locally ---
  final Map<int, bool> _completed =
      {}; // sentenceId -> completed (score >= threshold)
  final Map<int, double> _lastScores = {}; // sentenceId -> last score

  // Threshold for passing a kid sentence
  static const double passThreshold = 85.0;

  // mark that this page performed a server-side change that callers should refresh for
  bool _didUpdateSomething = false;

  @override
  void initState() {
    super.initState();
    // _initStt(); // <-- add
    _loadSentences();
  }

  final _audioService = AudioService();
  bool _isRecording = false;

  Future<void> _handleMicPressed() async {
    var status = await Permission.microphone.request();
    if (!status.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Microphone permission is required")),
      );
      return;
    }

    final current = _sentences[_currentIndex];
    final loc = current.localizations[widget.selectedLanguage];
    final expectedSentence = loc?.text ?? "";
    // speech_to_text instance

    if (!_isRecording) {
      // 🎤 Start recording
      try {
        await _audioService.init();
        await _audioService.startRecording();
        await Future.delayed(const Duration(milliseconds: 500));

        setState(() => _isRecording = true);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Recording started...")),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error starting recording: $e")),
        );
      }
    } else {
      // ⏹️ Stop and analyze
      try {
        final file = await _audioService.stopRecording();
        setState(() => _isRecording = false);

        if (file == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text("Please record for at least 1 second")),
          );
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Analyzing speech...")),
        );

        final kidId = await KidService().getActiveKidId();
        if (kidId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("No active kid selected!")),
          );
          return;
        }

        // 🎯 Send to backend for analysis
        final response = await SpeechService().analyzeSpeech(
          kidId: kidId,
          sentenceId: current.id,
          expectedSentence: expectedSentence,
          audioFile: file,
        );

        if (!mounted) return;

        // defaulting defensively if server omits fields
        final scoreRaw = response["score"];
        final score = (scoreRaw is num)
            ? scoreRaw.toDouble()
            : double.tryParse('$scoreRaw') ?? 0.0;
        final dis = response["disfluencies"] ?? {};
        final hint = response["hint"]; // optional hint object

        // Save locally
        setState(() {
          _lastScores[current.id] = score;
          _completed[current.id] = score >= passThreshold;
        });

        // Persist progress when kid passes the sentence (updates backend progress to this sentence)
        if (_completed[current.id] == true) {
          try {
            await StoryService().updateProgress(
              kidId: kidId,
              storyId: widget.story.id,
              currentSentenceId: current.id,
            );

            // mark that we changed something so callers can refresh
            setState(() => _didUpdateSomething = true);
          } catch (e) {
            debugPrint("⚠️ Warning: failed to persist sentence completion: $e");
          }
        }

        // Build dialog content
        final analysisText = """
Score: ${score.toStringAsFixed(1)}
Blocks: ${dis["blocks"]}
Repetitions: ${dis["repetitions"]}
Prolongations: ${dis["prolongations"]}
Fillers: ${dis["fillers"]}
""";

        // Show analysis + hint + actionable button (if passed, offer to move next)
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text("Result"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(analysisText),
                const SizedBox(height: 16),
                if (hint != null) ...[
                  const Text(
                    "Hint:",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // ---- HINT BOX ----
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Text(
                      hint["hint_text"] ?? "",
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  score >= passThreshold
                      ? "Great job! You said it really well! 🌟"
                      : "Almost there! Let’s try one more time together 😊",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: score >= passThreshold ? Colors.green : Colors.blue,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.blue,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "OK",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      } catch (e) {
        debugPrint("❌ Error analyzing speech: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error analyzing speech: $e")),
        );
      }
    }
  }

  Future<void> _loadSentences() async {
    try {
      debugPrint("🟡 1. Fetching sentences...");
      final fetched = await StoryService().getSentences(widget.story.id);
      debugPrint("🟢 2. Sentences fetched: ${fetched.length}");

      final kidId = await KidService().getActiveKidId();
      debugPrint("🟢 3. Kid ID: $kidId");
      if (kidId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No active kid selected!")),
        );
        return;
      }

      debugPrint("🟡 4. Fetching progress...");
      final progress = await StoryService().getProgress(kidId, widget.story.id);
      debugPrint("🟢 5. Progress: $progress");

      int startIndex = 0;
      if (progress["current_sentence_id"] != null) {
        final currentId =
            int.tryParse(progress["current_sentence_id"].toString());
        final foundIndex = fetched.indexWhere((s) => s.id == currentId);
        if (foundIndex != -1) startIndex = foundIndex;
      }

      debugPrint("🟢 6. Start index: $startIndex");

      // Preload first image (using dynamic base URL)
      if (fetched[startIndex].images.isNotEmpty) {
        final firstImageUrl = fixUrl(fetched[startIndex].images.first);
        await precacheImage(NetworkImage(firstImageUrl), context);
      }

      setState(() {
        _sentences = fetched;
        _currentIndex = startIndex;
        _isLoading = false;
      });

      debugPrint("🟢 8. Sentences ready!");

      // Debug all image/audio URLs
      for (final s in fetched) {
        if (s.images.isNotEmpty) {
          debugPrint("🖼️ image: ${fixUrl(s.images.first)}");
        }
        final loc = s.localizations[widget.selectedLanguage];
        if (loc?.audio != null) {
          debugPrint("🎧 audio: ${fixUrl(loc!.audio!)}");
        }
      }

      // Precache all images (with correct URLs)
      for (final s in fetched) {
        if (s.images.isNotEmpty) {
          precacheImage(NetworkImage(fixUrl(s.images.first)), context);
        }
      }
    } catch (e, st) {
      debugPrint("❌ Error loading sentences: $e");
      debugPrint("$st");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _playCurrentAudio() async {
    if (_sentences.isEmpty) return;
    final current = _sentences[_currentIndex];
    final loc = current.localizations[widget.selectedLanguage];
    if (loc?.audio == null) return;

    final audioUrl = fixUrl(loc!.audio!);
    debugPrint("🎧 Playing audio: $audioUrl");

    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(audioUrl));
    } catch (e) {
      debugPrint("❌ Error playing audio: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error playing audio: $e")),
      );
    }
  }

  void _nextSentence() async {
    // enforce kid-turn completion before moving forward
    final current = _sentences[_currentIndex];
    if (current.turnType == "kid") {
      final completed = _completed[current.id] ?? false;
      if (!completed) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: Colors.white, // white dialog box
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              "Hold on",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Colors.black,
              ),
            ),
            content: const Text(
              "You must say this sentence and score at least 85% before proceeding.",
              style: TextStyle(
                fontSize: 16,
                color: Colors.black87,
              ),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.blue, // blue background
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "OK",
                  style: TextStyle(
                    color: Colors.white, // white text
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );

        return;
      }
    }

    if (_currentIndex < _sentences.length - 1) {
      setState(() => _currentIndex++);
      await _playCurrentAudio();
      final kidId = await KidService().getActiveKidId();
      if (kidId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No active kid selected!")),
        );
        return;
      }
      final currentSentenceId = _sentences[_currentIndex].id;

      try {
        await StoryService().updateProgress(
          kidId: kidId,
          storyId: widget.story.id,
          currentSentenceId: currentSentenceId,
        );

        // mark that we changed something so callers can refresh
        setState(() => _didUpdateSomething = true);
      } catch (e) {
        debugPrint(
            "⚠️ Warning: failed to persist sentence change in _nextSentence: $e");
      }
    }
  }

  void _prevSentence() async {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      await _playCurrentAudio();
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _audioService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final sentence = _sentences[_currentIndex];
    final loc = sentence.localizations[widget.selectedLanguage] ??
        (sentence.localizations.isNotEmpty
            ? sentence.localizations.values.first
            : null);

    final storyLoc = widget.story.localizations[widget.selectedLanguage] ??
        widget.story.localizations.values.first;

    final imageUrl =
        (sentence.images.isNotEmpty) ? fixUrl(sentence.images.first) : null;

    final lastScore = _lastScores[sentence.id];
    final isCompleted = _completed[sentence.id] ?? false;

    // Wrap Scaffold in WillPopScope and return refresh flag on pop
    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, {'refresh': _didUpdateSomething});
        return false; // we handled pop
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              Navigator.pop(context, {'refresh': _didUpdateSomething});
            },
          ),
          title: Text(
            storyLoc.title ?? "Story",
            style: const TextStyle(color: Color.fromARGB(255, 0, 0, 0)),
          ),
          backgroundColor: Colors.green.shade200,
          centerTitle: true,
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 50),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: imageUrl != null
                    ? Image.network(
                        imageUrl,
                        height: 350,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                              child: CircularProgressIndicator());
                        },
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: Colors.grey[300],
                          height: 400,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.broken_image,
                            color: Colors.white,
                            size: 60,
                          ),
                        ),
                      )
                    : Image.asset(
                        'assets/images/placeholder.png',
                        height: 400,
                        fit: BoxFit.contain,
                      ),
              ),
              SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.green.shade600,
                    width: 1,
                  ),
                ),
                child: Text(
                  loc?.text ?? "",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18, // <-- sentence size
                    fontWeight: FontWeight.w500,
                    color: Color.fromARGB(255, 0, 0, 0),
                  ),
                ),
              ),
              SizedBox(height: 30),

              // feedback row for kid-turn sentences
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios, size: 36),
                    onPressed: _prevSentence,
                  ),
                  const SizedBox(width: 20),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.orange.shade100,
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.replay,
                        size: 30,
                        color: Colors.orange.shade700,
                      ),
                      onPressed: _playCurrentAudio,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sentence.turnType != "kid"
                          ? Colors.grey.shade300
                          : (_isRecording
                              ? Colors.red.shade100
                              : Colors.blue.shade100),
                      //
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.mic,
                        size: 30,
                        color: sentence.turnType != "kid"
                            ? Colors.grey.shade700
                            : (_isRecording
                                ? Colors.redAccent
                                : Colors.blue.shade700),
                      ),
                      onPressed:
                          sentence.turnType == "kid" ? _handleMicPressed : null,
                    ),
                  ),
                  const SizedBox(width: 20),
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios, size: 36),
                    onPressed: _nextSentence,
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
