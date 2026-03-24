import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class SoPaymentService {
  final String _baseUrl = AppGlobals.baseUrl; // e.g. "https://example.com/"

  /// Pay Sales Order by ID (or Name if you include in payload).
  ///
  /// Example:
  /// ```dart
  /// final res = await SoPaymentService().paySaleOrder({
  ///   "sale_order_id": 123,
  ///   "journal_id": 7,
  ///   "amount": 150.0,
  ///   "payment_date": "2025-10-06",
  ///   "communication": "POS #778"
  /// });
  /// ```
  Future<Map<String, dynamic>> paySaleOrder(Map<String, dynamic> payload) async {
    final url = Uri.parse("$_baseUrl/api/sale/pay");

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception(
          'Failed to pay sale order: ${response.statusCode} ${response.body}');
    }
  }
}





/*
consumption

final service = SoPaymentService();

try {
  final result = await service.paySaleOrder({
    "sale_order_id": 123,
    "journal_id": 7,
    "amount": 250.0,
    "payment_date": "2025-10-06",
    "communication": "Transfer #A-8821"
  });

  if (result["ok"] == true) {
    print("Payment successful: ${result["payment_names"]}");
  } else {
    print("Error: ${result["error"]}");
  }
} catch (e) {
  print("Exception: $e");
}

 */