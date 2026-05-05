// lib/services/kid_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class KidService {
  final String baseUrl = ApiConfig.baseUrl;

  // 🔹 Get the saved token
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  // ---------------------------
  // Helpers
  // ---------------------------
  dynamic _tryParseBody(http.Response res) {
    try {
      return res.body.isNotEmpty
          ? jsonDecode(utf8.decode(res.bodyBytes))
          : null;
    } catch (_) {
      return res.body;
    }
  }

  // ---------------------------
  // Read
  // ---------------------------
  /// Fetch the current parent's kids: GET /kids/
  Future<List<dynamic>> getMyKids() async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/kids/");
    final response =
        await http.get(uri, headers: {"Authorization": "Bearer $token"});

    if (response.statusCode == 200) {
      final parsed = _tryParseBody(response);
      if (parsed is List) return parsed;
      // In unexpected format, still try to wrap
      return parsed != null ? List<dynamic>.from(parsed) : <dynamic>[];
    }

    throw Exception(
        "Failed to load kids: ${response.statusCode} ${_tryParseBody(response)}");
  }

  // ---------------------------
  // Create
  // ---------------------------
  /// Create a child (POST /kids/)
  /// Returns created kid Map on success or an error envelope on failure.
  Future<Map<String, dynamic>> createChild({
    required String firstName,
    required String lastName,
    int? age,
    String? gender,
    String? preferredAvatar,
    int? level,
  }) async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/kids/");
    final body = {
      "first_name": firstName,
      "last_name": lastName,
      if (age != null) "age": age,
      if (gender != null) "gender": gender,
      if (preferredAvatar != null) "preferred_avatar": preferredAvatar,
      if (level != null) "level": level,
    };

    final response = await http.post(
      uri,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token"
      },
      body: jsonEncode(body),
    );

    final parsed = _tryParseBody(response);

    if (response.statusCode == 201 || response.statusCode == 200) {
      // Save active kid id if present
      if (parsed is Map && parsed.containsKey("id")) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt("active_kid_id", parsed["id"] as int);
      }
      return parsed is Map<String, dynamic> ? parsed : {'success': true};
    }

    // return error envelope instead of throwing so UI can show message
    return {
      'success': false,
      'statusCode': response.statusCode,
      'body': parsed ?? response.body,
    };
  }

  // keep your old name for compatibility
  Future<Map<String, dynamic>> addChild({
    required String firstName,
    required String lastName,
    required int age,
    required String gender,
  }) {
    return createChild(
        firstName: firstName, lastName: lastName, age: age, gender: gender);
  }

  // ---------------------------
  // Update
  // ---------------------------
  /// Partial update (PATCH /kids/{kidId})
  /// Returns updated kid Map on success or error envelope on failure.
  Future<Map<String, dynamic>> updateChild(
      int kidId, Map<String, dynamic> updates) async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/kids/$kidId");
    final response = await http.patch(
      uri,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token"
      },
      body: jsonEncode(updates),
    );

    final parsed = _tryParseBody(response);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return parsed is Map<String, dynamic> ? parsed : {'success': true};
    }

    return {
      'success': false,
      'statusCode': response.statusCode,
      'body': parsed ?? response.body,
    };
  }

  // ---------------------------
  // Delete
  // ---------------------------
  /// Delete kid (DELETE /kids/{kidId})
  /// Returns true on success, false otherwise.
  Future<bool> deleteChild(int kidId) async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/kids/$kidId");
    final response =
        await http.delete(uri, headers: {"Authorization": "Bearer $token"});

    return response.statusCode == 204 || response.statusCode == 200;
  }

  // ---------------------------
  // Active kid helpers (shared prefs)
  // ---------------------------
  // 🔹 Save a kid ID as active
  Future<void> setActiveKidId(int kidId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt("active_kid_id", kidId);
  }

  // 🔹 Get the active kid ID
  Future<int?> getActiveKidId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("active_kid_id");
  }

  // 🔹 Auto-initialize active kid when parent logs in
  Future<void> initializeActiveKid() async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/kids/");
    final response =
        await http.get(uri, headers: {"Authorization": "Bearer $token"});

    if (response.statusCode == 200) {
      final parsed = _tryParseBody(response);
      if (parsed is List && parsed.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final firstId = parsed.first['id'];
        if (firstId is int) await prefs.setInt("active_kid_id", firstId);
      }
    } else {
      // don't throw here — initialization shouldn't crash login flow, but log or rethrow if you want
      throw Exception(
          "Failed to fetch kids: ${response.statusCode} ${_tryParseBody(response)}");
    }
  }
}
