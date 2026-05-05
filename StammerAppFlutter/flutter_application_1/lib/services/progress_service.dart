import 'package:http/http.dart' as http;
import '../config/api_config.dart';

Future<void> updateProgress({
  required int kidId,
  required int storyId,
  required int currentSentenceId,
  required String token,
}) async {
  final uri = Uri.parse('${ApiConfig.baseUrl}/progress/update');
  final response = await http.post(
    uri,
    headers: {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: {
      'kid_id': kidId.toString(),
      'story_id': storyId.toString(),
      'current_sentence_id': currentSentenceId.toString(),
    },
  );

  print('Progress update → ${response.statusCode}: ${response.body}');
}
