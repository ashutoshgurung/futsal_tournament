import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:football_app/model/tie_sheet/tie_sheet_models.dart';

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class TieSheetRepository {
  TieSheetRepository({
    required this.baseUrl, // e.g. 'https://api.example.com/api'
    required this.getToken, // returns the current auth token (or null)
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final Future<String?> Function() getToken;
  final http.Client _client;

  static const _base = '/tie-sheets';

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  // replaces the Dio auth interceptor
  Future<Map<String, String>> _headers() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  // Dio throws on non-2xx by default; this mimics that
  dynamic _decode(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String message = res.body;
      try {
        final body = jsonDecode(res.body);
        if (body is Map && body['message'] != null) {
          message = body['message'].toString();
        }
      } catch (_) {}
      throw ApiException(res.statusCode, message);
    }
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<List<TieSheet>> list(String tournamentId) async {
    final res = await _client.get(
      _uri(_base, {'tournamentId': tournamentId}),
      headers: await _headers(),
    );
    final body = _decode(res);
    return (body['data'] as List)
        .map((e) => TieSheet.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TieSheet> get(String id) async {
    final res = await _client.get(
      _uri('$_base/$id'),
      headers: await _headers(),
    );
    final body = _decode(res);
    return TieSheet.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<TieSheet> generate({
    required String tournamentId,
    String? name,
    String seedingMethod = 'random', // 'random' | 'seeded'
    List<String> seeds = const [],
    bool thirdPlaceMatch = false,
  }) async {
    final res = await _client.post(
      _uri('$_base/generate'),
      headers: await _headers(),
      body: jsonEncode({
        'tournamentId': tournamentId,
        if (name != null) 'name': name,
        'seedingMethod': seedingMethod,
        'seeds': seeds,
        'thirdPlaceMatch': thirdPlaceMatch,
      }),
    );
    final body = _decode(res);
    return TieSheet.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<TieSheet> createManual({
    required String tournamentId,
    String? name,
    required List<Pairing> pairings,
    bool thirdPlaceMatch = false,
  }) async {
    final res = await _client.post(
      _uri('$_base/manual'),
      headers: await _headers(),
      body: jsonEncode({
        'tournamentId': tournamentId,
        if (name != null) 'name': name,
        'pairings': pairings.map(_pairingJson).toList(),
        'thirdPlaceMatch': thirdPlaceMatch,
      }),
    );
    final body = _decode(res);
    return TieSheet.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<TieSheet> replacePairings(
    String id, {
    required List<Pairing> pairings,
    bool? thirdPlaceMatch,
  }) async {
    final res = await _client.put(
      _uri('$_base/$id/pairings'),
      headers: await _headers(),
      body: jsonEncode({
        'pairings': pairings.map(_pairingJson).toList(),
        if (thirdPlaceMatch != null) 'thirdPlaceMatch': thirdPlaceMatch,
      }),
    );
    final body = _decode(res);
    return TieSheet.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<TieSheet> update(
    String id, {
    String? name,
    bool? isPublished,
    bool? isLocked,
  }) async {
    final res = await _client.patch(
      _uri('$_base/$id'),
      headers: await _headers(),
      body: jsonEncode({
        if (name != null) 'name': name,
        if (isPublished != null) 'isPublished': isPublished,
        if (isLocked != null) 'isLocked': isLocked,
      }),
    );
    final body = _decode(res);
    return TieSheet.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    final res = await _client.delete(
      _uri('$_base/$id'),
      headers: await _headers(),
    );
    _decode(res);
  }

  // drop null team2Id so backend treats it as a bye
  Map<String, dynamic> _pairingJson(Pairing p) => {
    if (p.team1Id != null) 'team1Id': p.team1Id,
    if (p.team2Id != null) 'team2Id': p.team2Id,
  };

  void dispose() => _client.close();
}
