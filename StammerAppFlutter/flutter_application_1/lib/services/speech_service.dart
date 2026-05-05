import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';
import '../config/api_config.dart';

class SpeechService {
  final String baseUrl = ApiConfig.baseUrl;

  Future<Map<String, dynamic>> analyzeSpeech({
    required int kidId,
    required int sentenceId,
    required String expectedSentence,
    required File audioFile,
  }) async {
    final uri = Uri.parse("$baseUrl/speech/analyze/");

    final request = http.MultipartRequest('POST', uri);

    // form fields — must match FastAPI exactly
    request.fields['kid_id'] = kidId.toString();
    request.fields['sentence_id'] = sentenceId.toString();
    request.fields['expected_sentence'] = expectedSentence;

    // Detect MIME type
    final mimeType = lookupMimeType(audioFile.path) ?? 'audio/wav';
    final type = mimeType.split('/');

    // Add the audio file part
    final multipartAudio = await http.MultipartFile.fromPath(
      'file',
      audioFile.path,
      contentType: MediaType(type[0], type[1]), // important
    );

    request.files.add(multipartAudio);

    // Send request
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode != 200) {
      throw Exception("Failed to analyze speech: ${response.body}");
    }

    try {
      return jsonDecode(response.body);
    } catch (_) {
      throw Exception("Invalid JSON from server: ${response.body}");
    }
  }
}
