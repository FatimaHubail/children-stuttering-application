import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/story.dart';
import '../models/story_sentence.dart';
import '../config/api_config.dart';

class StoryService {
  final String baseUrl;

  StoryService({String? baseUrl}) : baseUrl = baseUrl ?? ApiConfig.baseUrl;

  // ---------- Helper: Get saved token ----------
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  // ---------- Helper: Authorized GET ----------
  Future<http.Response> _authorizedGet(String endpoint) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("User not logged in. Token missing.");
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

  // ✅ Get all stories
  Future<List<Story>> getStories() async {
    final response = await _authorizedGet("/stories");

    if (response.statusCode == 200) {
      final decoded = utf8.decode(response.bodyBytes);
      final data = jsonDecode(decoded);

      if (data is List) {
        return data.map((json) => Story.fromJson(json)).toList();
      } else {
        throw Exception("Invalid stories format from backend");
      }
    } else if (response.statusCode == 403) {
      // Returned when parent didn’t add a child
      throw Exception("Please add your child before viewing stories.");
    } else if (response.statusCode == 401) {
      // Returned when token is invalid/expired
      throw Exception("Session expired. Please log in again.");
    } else {
      throw Exception("Failed to load stories (code ${response.statusCode})");
    }
  }

  // ✅ Get all sentences for a given story
  Future<List<StorySentence>> getSentences(int storyId) async {
    final response = await _authorizedGet("/sentences/$storyId");

    if (response.statusCode == 200) {
      final decoded = utf8.decode(response.bodyBytes);
      final data = jsonDecode(decoded);

      if (data is List) {
        return data.map((e) => StorySentence.fromJson(e)).toList();
      } else {
        throw Exception("Invalid sentences format from backend");
      }
    } else if (response.statusCode == 401) {
      throw Exception("Session expired. Please log in again.");
    } else {
      throw Exception("Failed to load sentences (code ${response.statusCode})");
    }
  }

  // ✅ Get current progress for a kid + story
  Future<Map<String, dynamic>> getProgress(int kidId, int storyId) async {
    final response = await _authorizedGet(
        "/progress/current?kid_id=$kidId&story_id=$storyId");

    if (response.statusCode == 200) {
      final decoded = utf8.decode(response.bodyBytes);
      final data = jsonDecode(decoded);
      return data;
    } else {
      throw Exception("Failed to fetch progress (code ${response.statusCode})");
    }
  }

  Future<void> updateProgress({
    required int kidId,
    required int storyId,
    required int currentSentenceId,
  }) async {
    final token = await _getToken();
    if (token == null) throw Exception("User not logged in.");

    final url = Uri.parse("$baseUrl/progress/update");
    final request = http.MultipartRequest("POST", url)
      ..fields["kid_id"] = kidId.toString()
      ..fields["story_id"] = storyId.toString()
      ..fields["current_sentence_id"] = currentSentenceId.toString()
      ..headers["Authorization"] = "Bearer $token";

    final response = await request.send();
    if (response.statusCode != 200) {
      debugPrint("⚠️ Failed to update progress: ${response.statusCode}");
    } else {
      debugPrint("✅ Progress updated for sentence $currentSentenceId");
    }
  }
}
