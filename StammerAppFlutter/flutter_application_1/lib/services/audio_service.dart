import 'dart:io';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class AudioService {
  final FlutterSoundRecorder _recorder = FlutterSoundRecorder();
  bool _isInitialized = false;
  DateTime? _startTime;

  Future<void> init() async {
    if (_isInitialized) return;

    var status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      throw Exception("Microphone permission not granted");
    }

    await _recorder.openRecorder();
    _isInitialized = true;
  }

  Future<File> startRecording() async {
    await init();

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/speech_${DateTime.now().millisecondsSinceEpoch}.m4a';

    _startTime = DateTime.now();

    await _recorder.startRecorder(
      toFile: path,
      codec: Codec.aacMP4,
      bitRate: 128000,
      sampleRate: 44100,
    );

    return File(path);
  }

  Future<File?> stopRecording() async {
    final resultPath = await _recorder.stopRecorder();
    if (resultPath == null) return null;

    final file = File(resultPath);
    final duration = DateTime.now().difference(_startTime ?? DateTime.now());

    if (duration.inMilliseconds < 500) {
      print("⚠️ Recording too short: ${duration.inMilliseconds} ms");
      if (await file.exists()) await file.delete();
      return null;
    }

    final fileSize = await file.length();
    if (fileSize == 0) {
      print("⚠️ Empty audio file detected");
      return null;
    }

    print("🎙️ Recorded file path: ${file.path}");
    print(
        "🎙️ File size: $fileSize bytes, Duration: ${duration.inMilliseconds} ms");
    return file;
  }

  Future<void> dispose() async {
    await _recorder.closeRecorder();
  }
}
