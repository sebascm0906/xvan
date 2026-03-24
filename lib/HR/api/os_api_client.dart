import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Lightweight client to sign in against os_api endpoints that expect an API
/// key via the `Api-Key` header.
class OsApiClient {
  OsApiClient({
    required this.baseUrl,
    required this.db,
    http.Client? httpClient,
    FlutterSecureStorage? secureStorage,
  })  : _client = httpClient ?? http.Client(),
        _storage = secureStorage ?? const FlutterSecureStorage();

  final String baseUrl;
  final String db;
  final http.Client _client;
  final FlutterSecureStorage _storage;

  static const _kApiKeyStorageKey = 'os_api_key';

  String get _normalizedBase {
    final trimmed = baseUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.replaceAll(RegExp(r'/+$'), '')
        : trimmed;
  }

  Uri _buildUri(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$_normalizedBase$normalizedPath');
  }

  /// Performs `/api/sign-in` with `force_login=1` and stores the api_key locally.
  Future<String> signInAndGetApiKey({
    required String login,
    required String password,
  }) async {
    final uri = _buildUri('/api/sign-in');
    final payload = {
      'jsonrpc': '2.0',
      'method': 'call',
      'params': {
        'db': db,
        'login': login,
        'password': password,
        'force_login': 1,
        'app': 'flutter',
        'app_ver': '1.0.0',
      },
      'id': 1,
    };

    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Sign-in HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final result = (decoded['result'] ?? decoded) as Map<String, dynamic>;
    final apiKey = (result['api_key'] ?? '').toString();

    if (apiKey.isEmpty) {
      throw Exception('No se recibió api_key: ${response.body}');
    }

    await _storage.write(key: _kApiKeyStorageKey, value: apiKey);
    return apiKey;
  }

  /// Calls a JSON-RPC endpoint sending the cached Api-Key header.
  Future<Map<String, dynamic>> postJsonRpc({
    required String path,
    required Map<String, dynamic> params,
  }) async {
    final apiKey = await _storage.read(key: _kApiKeyStorageKey);
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('No hay api_key guardada. Ejecuta signIn primero.');
    }

    final uri = _buildUri(path);
    final payload = {
      'jsonrpc': '2.0',
      'method': 'call',
      'params': params,
      'id': DateTime.now().millisecondsSinceEpoch,
    };

    final response = await _client.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Api-Key': apiKey,
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (decoded['error'] != null) {
      throw Exception('RPC error: ${decoded['error']}');
    }

    return (decoded['result'] ?? decoded) as Map<String, dynamic>;
  }

  /// Deletes the cached key (useful when switching users).
  Future<void> logoutLocal() async {
    await _storage.delete(key: _kApiKeyStorageKey);
  }

  /// Stores an externally provided key so other flows can reuse it.
  Future<void> saveApiKey(String apiKey) async {
    if (apiKey.trim().isEmpty) {
      throw Exception('Api-Key vacio, no se puede guardar.');
    }
    await _storage.write(key: _kApiKeyStorageKey, value: apiKey.trim());
  }
}
