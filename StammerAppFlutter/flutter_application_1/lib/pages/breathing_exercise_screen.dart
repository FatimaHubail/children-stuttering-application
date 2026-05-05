import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class BreathingExerciseScreen extends StatefulWidget {
  const BreathingExerciseScreen({super.key});

  @override
  State<BreathingExerciseScreen> createState() =>
      _BreathingExerciseScreenState();
}

class _BreathingExerciseScreenState extends State<BreathingExerciseScreen> {
  int countdown = 5;
  String phase = "intro"; // intro, inhale, exhale, done
  int balloonStage = 0; // 0=small, 1=medium, 2=large
  int colorIndex = 0; // 0=red, 1=yellow, 2=green
  late VideoPlayerController _videoController;

  final List<String> colors = ["red", "yellow", "green"];

  @override
  void initState() {
    super.initState();
    _initVideoController();
  }

  void _initVideoController([String? path]) {
    final String assetPath =
        path ?? 'assets/animation_red_balloon_small_to_medium.mp4';
    _videoController = VideoPlayerController.asset(assetPath)
      ..initialize().then((_) => setState(() {}));
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  void startBreathing() {
    setState(() {
      phase = "inhale";
      countdown = 5;
      balloonStage = 0;
      colorIndex = 0;
    });
    startCountdown();
  }

  void startCountdown() {
    Timer.periodic(const Duration(seconds: 1), (timer) {
      if (countdown == 0) {
        timer.cancel();
        if (phase == "inhale") {
          startExhale();
        } else if (phase == "exhale") {
          if (balloonStage < 2) {
            startInhale();
          } else if (colorIndex < 2) {
            // next balloon color
            setState(() {
              balloonStage = 0;
              colorIndex++;
            });
            startInhale();
          } else {
            // all done
            setState(() => phase = "done");
          }
        }
      } else {
        setState(() => countdown--);
      }
    });
  }

  void startInhale() {
    setState(() {
      phase = "inhale";
      countdown = 5;
    });
    startCountdown();
  }

  void startExhale() async {
    setState(() => phase = "exhale");

    final color = colors[colorIndex];
    final nextVideo = (balloonStage == 0)
        ? 'assets/animation_${color}_balloon_small_to_medium.mp4'
        : 'assets/animation_${color}_balloon_medium_to_large.mp4';

    _videoController.dispose();
    _initVideoController(nextVideo);

    _videoController.play();

    await Future.delayed(const Duration(seconds: 5));
    setState(() => balloonStage++);
    startCountdown();
  }

  Widget _buildBalloon() {
    final color = colors[colorIndex];
    String img = 'assets/balloon_${color}_small.png';
    if (balloonStage == 1) img = 'assets/balloon_${color}_medium.png';
    if (balloonStage == 2) img = 'assets/balloon_${color}_large.png';
    return Image.asset(img, fit: BoxFit.contain, height: 260);
  }

  Widget _buildBalloonFrame({Widget? child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }

  Widget _buildContent() {
    if (phase == "intro") {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              "Help the child blow the balloons!",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
          const SizedBox(height: 30),
          Image.asset(
            'assets/child_deflated.png',
            height: MediaQuery.of(context).size.height * 0.45,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: startBreathing,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade300,
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30)),
              elevation: 6,
            ),
            child: const Text(
              "Start",
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
          ),
        ],
      );
    }

    if (phase == "inhale") {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("Inhale...", style: _phaseTextStyle()),
          const SizedBox(height: 20),
          Text("$countdown", style: _countdownStyle()),
        ],
      );
    }

    if (phase == "exhale") {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("Exhale now!", style: _phaseTextStyle()),
          const SizedBox(height: 20),
          _buildBalloonFrame(
            child: _videoController.value.isInitialized
                ? AspectRatio(
                    aspectRatio: _videoController.value.aspectRatio,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: VideoPlayer(_videoController),
                    ),
                  )
                : _buildBalloon(),
          ),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            "Great job! All balloons are blown! 🎉",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ),
        const SizedBox(height: 30),
        Image.asset(
          'assets/child_happy.png',
          height: MediaQuery.of(context).size.height * 0.45,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 40),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green.shade300,
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
          child: const Text(
            "Back to Stories",
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ),
      ],
    );
  }

  TextStyle _phaseTextStyle() =>
      const TextStyle(fontSize: 30, fontWeight: FontWeight.bold);

  TextStyle _countdownStyle() =>
      const TextStyle(fontSize: 60, fontWeight: FontWeight.bold);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green.shade100,
      body: SafeArea(
        child: Stack(
          children: [
            Center(child: _buildContent()),
            Positioned(
              top: 10,
              left: 10,
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.black87),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
