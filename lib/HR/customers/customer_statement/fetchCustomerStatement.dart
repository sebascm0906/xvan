import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;


Future<List<Map<String, dynamic>>> fetchCustomerStatement({
  required String db,
  required int uid,
  required String password,
  required int customerId,
}) async {

  final response = await http.post(
    Uri.parse('${AppGlobals.baseUrl}jsonrpc'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      "jsonrpc": "2.0",
      "method": "call",
      "params": {
        "service": "object",
        "method": "execute_kw",
        "args": [
          AppGlobals.odooDatabase,
          uid,
          password,
          "account.move.line",
          "search_read",
          [
            [
              ["partner_id", "=", customerId],
              ["move_id.state", "=", "posted"]
            ]
          ],
          {
            "fields": [
              "date", "name", "debit", "credit", "balance",
              "amount_currency", "currency_id", "move_id"
            ],
            "order": "id,date"
          }
        ]
      },
      "id": 2
    }),
  );

  if (response.statusCode == 200) {
    final results = jsonDecode(response.body)['result'] as List<dynamic>;
    return results.cast<Map<String, dynamic>>();
  } else {
    print("Fetch error: ${response.body}");
    return [];
  }
}





