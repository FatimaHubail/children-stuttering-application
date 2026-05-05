// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import 'package:shared_preferences/shared_preferences.dart';
// import '../config/api_config.dart';

// class UserService {
//   final String baseUrl = ApiConfig.baseUrl;

//   Future<String?> _getToken() async {
//     final prefs = await SharedPreferences.getInstance();
//     return prefs.getString("token");
//   }

//   Future<Map<String, dynamic>> getCurrentUser() async {
//     final token = await _getToken();
//     if (token == null) throw Exception("User not logged in.");

//     final response = await http.get(
//       Uri.parse("$baseUrl/users/me"),
//       headers: {
//         "Authorization": "Bearer $token",
//       },
//     );

//     if (response.statusCode == 200) {
//       return jsonDecode(utf8.decode(response.bodyBytes));
//     } else {
//       throw Exception("Failed to load user info: ${response.statusCode}");
//     }
//   }
// }

// services/user_service.dart (only the updateCurrentUser method)
// services/user_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class UserService {
  final String baseUrl = ApiConfig.baseUrl;

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  /// Fetch current user: GET /users/me
  Future<Map<String, dynamic>> getCurrentUser() async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final response = await http.get(
      Uri.parse("$baseUrl/users/me"),
      headers: {
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      // decode as utf8 and return map
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } else {
      // Helpful error on failure
      throw Exception(
          "Failed to load user info: ${response.statusCode} ${response.body}");
    }
  }

  // file: services/user_service.dart
// inside class UserService { ... }

  /// Update current user (PATCH /users/me).
  /// On success returns a Map (the updated user). On failure returns {'success': false, 'statusCode': ..., 'body': ...}
  Future<Map<String, dynamic>> updateCurrentUser(
      Map<String, dynamic> updates) async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/users/me");
    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };

    final res = await http.patch(
      uri,
      headers: headers,
      body: jsonEncode(updates),
    );

    // Try parse JSON body
    dynamic parsed;
    try {
      parsed =
          res.body.isNotEmpty ? jsonDecode(utf8.decode(res.bodyBytes)) : null;
    } catch (e) {
      parsed = res.body;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      // If backend returns the updated user object, return it.
      if (parsed is Map<String, dynamic>) {
        return parsed;
      }
      // If backend returned nothing, return a success envelope
      return {'success': true};
    }

    // Return diagnostics on failure (caller will show message)
    return {
      'success': false,
      'statusCode': res.statusCode,
      'body': parsed ?? res.body,
    };
  }

  // inside lib/services/user_service.dart (add method)
  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirm,
  }) async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final uri = Uri.parse("$baseUrl/users/me/password");
    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };

    final body = jsonEncode({
      "current_password": currentPassword,
      "new_password": newPassword,
      "new_password_confirm": newPasswordConfirm,
    });

    final res = await http.patch(uri, headers: headers, body: body);

    dynamic parsed;
    try {
      parsed =
          res.body.isNotEmpty ? jsonDecode(utf8.decode(res.bodyBytes)) : null;
    } catch (e) {
      parsed = res.body;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return {'success': true, 'body': parsed};
    }

    return {
      'success': false,
      'statusCode': res.statusCode,
      'body': parsed ?? res.body
    };
  }
}
