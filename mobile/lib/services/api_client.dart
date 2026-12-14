import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';

class ApiClient {
  final http.Client _http = http.Client();

  String get _token =>
      Supabase.instance.client.auth.currentSession?.accessToken ?? '';

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('${AppConfig.apiBaseUrl}$path');
    return query == null ? base : base.replace(queryParameters: query);
  }

  Future<dynamic> _handle(http.Response res) async {
    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final msg = (body is Map && body['error'] != null)
        ? body['error'].toString()
        : 'HTTP ${res.statusCode}';
    throw Exception(msg);
  }

  // --- Profile & Account ---
  Future<Map<String, dynamic>> getMe() async =>
      Map<String, dynamic>.from(await _handle(await _http.get(_uri('/api/v1/me'), headers: _headers)));

  Future<Map<String, dynamic>> updateMe(Map<String, dynamic> payload) async =>
      Map<String, dynamic>.from(await _handle(await _http.patch(
        _uri('/api/v1/me'),
        headers: _headers,
        body: jsonEncode(payload),
      )));

  Future<void> deleteMe() async {
    await _handle(await _http.delete(_uri('/api/v1/me'), headers: _headers));
  }

  Future<List<Map<String, dynamic>>> discoverUsers({
    String? country,
    String? gender,
    String? mbti,
    bool onlineOnly = false,
  }) async {
    final q = <String, String>{'limit': '30'};
    if (country != null && country.isNotEmpty) q['country'] = country;
    if (gender != null && gender.isNotEmpty) q['gender'] = gender;
    if (mbti != null && mbti.isNotEmpty) q['mbti'] = mbti;
    if (onlineOnly) q['online_only'] = 'true';
    final list = await _handle(await _http.get(_uri('/api/v1/users/discover', q), headers: _headers));
    return List<Map<String, dynamic>>.from(list as List);
  }

  // --- Conversations & Messages ---
  Future<List<Map<String, dynamic>>> listConversations() async {
    final list = await _handle(await _http.get(_uri('/api/v1/conversations'), headers: _headers));
    return List<Map<String, dynamic>>.from(list as List);
  }

  Future<Map<String, dynamic>> getOrCreateConversation(String peerUserId) async =>
      Map<String, dynamic>.from(await _handle(await _http.post(
        _uri('/api/v1/conversations'),
        headers: _headers,
        body: jsonEncode({'peer_user_id': peerUserId}),
      )));

  Future<List<Map<String, dynamic>>> listMessages(String conversationId) async {
    final list = await _handle(await _http.get(
      _uri('/api/v1/conversations/$conversationId/messages', {'limit': '50'}),
      headers: _headers,
    ));
    return List<Map<String, dynamic>>.from(list as List);
  }

  Future<void> markConversationRead(String conversationId) async {
    try {
      await _handle(await _http.post(_uri('/api/v1/conversations/$conversationId/read'), headers: _headers));
    } catch (_) {}
  }

  Future<Map<String, dynamic>> sendMessage(
    String conversationId, {
    String messageType = 'text',
    String content = '',
    String? imageUrl,
    Map<String, dynamic>? metadata,
  }) async =>
      Map<String, dynamic>.from(await _handle(await _http.post(
        _uri('/api/v1/conversations/$conversationId/messages'),
        headers: _headers,
        body: jsonEncode({
          'message_type': messageType,
          'content': content,
          if (imageUrl != null) 'image_url': imageUrl,
          if (metadata != null) 'metadata': metadata,
        }),
      )));

  // --- Safety (Block & Report) ---
  Future<List<Map<String, dynamic>>> listBlocks() async {
    final list = await _handle(await _http.get(_uri('/api/v1/blocks'), headers: _headers));
    return List<Map<String, dynamic>>.from(list as List);
  }

  Future<void> blockUser(String userId) async {
    await _handle(await _http.post(_uri('/api/v1/blocks/$userId'), headers: _headers));
  }

  Future<void> unblockUser(String userId) async {
    await _handle(await _http.delete(_uri('/api/v1/blocks/$userId'), headers: _headers));
  }

  Future<void> reportUser({
    required String reportedUserId,
    required String reason,
    String? messageId,
    String details = '',
  }) async {
    await _handle(await _http.post(
      _uri('/api/v1/reports'),
      headers: _headers,
      body: jsonEncode({
        'reported_user_id': reportedUserId,
        'reason': reason,
        if (messageId != null) 'message_id': messageId,
        'details': details,
      }),
    ));
  }

  // --- Mini-Games ---
  Future<void> submitScore({
    required String gameType,
    required int score,
    int durationMs = 0,
    String? conversationId,
  }) async {
    await _handle(await _http.post(
      _uri('/api/v1/games/scores'),
      headers: _headers,
      body: jsonEncode({
        'game_type': gameType,
        'score': score,
        'duration_ms': durationMs,
        if (conversationId != null) 'conversation_id': conversationId,
      }),
    ));
  }

  Future<List<Map<String, dynamic>>> leaderboard(String gameType) async {
    final list = await _handle(
      await _http.get(_uri('/api/v1/games/leaderboard/$gameType'), headers: _headers),
    );
    return List<Map<String, dynamic>>.from(list as List);
  }

  // --- Omi-style Features (See Who Hey!'d Me, Turbo Boost, Daily Quiz) ---
  Future<Map<String, dynamic>> whoHeyedMe() async =>
      Map<String, dynamic>.from(await _handle(await _http.get(_uri('/api/v1/omi/who-heyed-me'), headers: _headers)));

  Future<Map<String, dynamic>> dailyCheckin() async =>
      Map<String, dynamic>.from(await _handle(await _http.post(_uri('/api/v1/omi/checkin'), headers: _headers)));

  Future<Map<String, dynamic>> activateBoost() async =>
      Map<String, dynamic>.from(await _handle(await _http.post(_uri('/api/v1/omi/boost'), headers: _headers)));

  Future<Map<String, dynamic>> getDailyQuiz() async =>
      Map<String, dynamic>.from(await _handle(await _http.get(_uri('/api/v1/omi/quiz'), headers: _headers)));

  Future<Map<String, dynamic>> submitDailyQuiz(List<Map<String, dynamic>> answers) async =>
      Map<String, dynamic>.from(await _handle(await _http.post(
        _uri('/api/v1/omi/quiz'),
        headers: _headers,
        body: jsonEncode({'answers': answers}),
      )));
}

final apiClient = ApiClient();
