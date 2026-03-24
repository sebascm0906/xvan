import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';

Future<List<Map<String, dynamic>>> fetchNearestPartners(BuildContext context, {
  required double lat,
  required double lon,
  required int limit,

}) async {
  final odoo = OdooService();

  // Make sure you're logged in and session is active
  final sessionId = await odoo.login_and_get_session();
  if (sessionId == null) {
    throw Exception("Login failed. Session ID is null.");
  }

  final url = Uri.parse("${AppGlobals.baseUrl}api/nearest_partners");

  final response = await http.post(
    url,
    headers: {
      'Content-Type': 'application/json',
      'Cookie': 'session_id=$sessionId',
    },


    body: jsonEncode({
      "jsonrpc": "2.0",
      "lang": AppGlobals.getLocalePrefix(context),
      "params": {
        'lat': lat,
        'lon': lon,
        'result_count_limit': limit,
        'detailed': true,
      },
    }),

  );

  if (response.statusCode == 200) {
    final body = jsonDecode(response.body);
    return List<Map<String, dynamic>>.from(body['result']['nearest_partners']);
  } else {
    throw Exception('Error ${response.statusCode}: ${response.body}');
  }
}
