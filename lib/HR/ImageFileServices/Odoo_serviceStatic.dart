import 'dart:convert';
import 'dart:typed_data';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;

class OdooServiceStatic {
  static final OdooServiceStatic _instance = OdooServiceStatic._internal();
  factory OdooServiceStatic() => _instance;

  OdooServiceStatic._internal();

  final http.Client _client = http.Client();
  String? _sessionId;

  /// Authenticate and store session cookie
  Future<void> loginIfNeeded() async {
    if (_sessionId != null) return;

    final loginUrl = Uri.parse("${AppGlobals.baseUrl}web/session/authenticate");
    final response = await _client.post(
      loginUrl,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "db": AppGlobals.odooDatabase,
          "login": AppGlobals.userName,
          "password": AppGlobals.password,
        }
      }),
    );

    if (response.statusCode == 200) {
      final setCookie = response.headers['set-cookie'];
      if (setCookie != null && setCookie.contains('session_id=')) {
        final regex = RegExp(r'session_id=([^;]+);');
        final match = regex.firstMatch(setCookie);
        _sessionId = match?.group(1);
      } else {
        throw Exception("Login succeeded but no session_id found.");
      }
    } else {
      throw Exception("Failed to authenticate with Odoo.");
    }
  }

  /// Fetch image bytes using session cookie
  Future<Uint8List> fetchImageBytes(String imageUrl) async {
    await loginIfNeeded();

    final response = await _client.get(
      Uri.parse(imageUrl),
      headers: {
        'Cookie': 'session_id=$_sessionId',
      },
    );

    if (response.statusCode == 200) {
      return response.bodyBytes;
    } else {
      throw Exception("Failed to fetch image with session.");
    }
  }
}
