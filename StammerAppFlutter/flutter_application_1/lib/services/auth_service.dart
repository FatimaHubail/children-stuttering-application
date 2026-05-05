import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/kid_service.dart';
import '../config/api_config.dart';

class AuthService {
  final String baseUrl = ApiConfig.baseUrl;

  // ---------- Signup ----------
  /// Sends signup data to backend. Throws SignupException on failure.
  Future<Map<String, dynamic>> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String passwordConfirm,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    final url = Uri.parse("$baseUrl/users/signup");
    final body = jsonEncode({
      "first_name": firstName.trim(),
      "last_name": lastName.trim(),
      "email": normalizedEmail,
      "password": password,
      "password_confirm": passwordConfirm,
    });

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: body,
    );

    // success (201 Created or 200 OK)
    if (response.statusCode == 201 || response.statusCode == 200) {
      // backend returns created user object (schemas.UserResponse) — parse and return if useful
      try {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        return {"message": "Signup succeeded"}; // fallback
      }
    }

    // Failure — try to surface backend message
    try {
      final data = jsonDecode(response.body);
      final message = data['detail'] ?? data['message'] ?? response.body;
      throw SignupException(message.toString());
    } catch (e) {
      // If JSON decode failed, return raw body as message
      if (e is SignupException) rethrow;
      throw SignupException(
          "Signup failed (${response.statusCode}): ${response.body}");
    }
  }

  // ---------- Login ----------
  /// Logs in and stores token + user_id. Throws Exception on failure.
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final url = Uri.parse("$baseUrl/users/login");

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"email": normalizedEmail, "password": password}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final prefs = await SharedPreferences.getInstance();
      final token = data["access_token"] as String?;
      final userId = (data["user"]?["id"] is int)
          ? data["user"]["id"] as int
          : int.tryParse("${data["user"]?["id"]}");

      if (token == null) {
        throw Exception(
            "Login succeeded but token was not returned by server.");
      }

      await prefs.setString("token", token);
      if (userId != null) await prefs.setInt("user_id", userId);

      // Try to initialize active kid (best-effort)
      try {
        await KidService().initializeActiveKid();
      } catch (e) {
        // Do not fail login for kid init issues; log for debugging
        print("⚠️ Could not initialize active kid: $e");
      }

      return data;
    }

    // Parse server-side error
    try {
      final data = jsonDecode(response.body);
      final message = data['detail'] ?? data['message'] ?? response.body;
      throw Exception("Login failed: ${message.toString()}");
    } catch (_) {
      throw Exception(
          "Login failed (${response.statusCode}): ${response.body}");
    }
  }

  // ---------- Get saved token ----------
  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  // ---------- Logout ----------
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  // ---------- Helper: Authorized GET ----------
  /// Performs a GET including Bearer token. Throws if token missing.
  Future<http.Response> authorizedGet(String endpoint) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception("No auth token available. User might not be logged in.");
    }

    final url = Uri.parse("$baseUrl$endpoint");
    return await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );
  }
}

/// Thrown when signup fails; contains server-provided message if available.
class SignupException implements Exception {
  final String message;
  SignupException(this.message);
  @override
  String toString() => message;
}
