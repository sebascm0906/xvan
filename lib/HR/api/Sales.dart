
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class SaleService {

  static fetchAndGeneratePdf_saleOrder_byId(int salesOrderId) async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {
      'Content-Type': 'application/json',
      'api_key': AppGlobals.apiKey,
    };

    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": [
          ["id", "=", salesOrderId],
        ],
        "sudo": 1,
        "limit": 40,
        "many": ["order_line"],
      },
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      final data = jsonDecode(response.body);

      if (data['result']?['status'] == 200 && data['result']?['count'] > 0) {
        final order = data['result']['response'][0];

        final orderLines =
        (order['order_line'] as List)
            .map<Map<String, dynamic>>(
              (line) => {
            "product_name": line["name"],
            "quantity": line["product_uom_qty"] ?? 1,
            "price": line["price_unit"] ?? 0,
            "discount": line["discount"] ?? 0,
          },
        )
            .toList();

        // final total = order['amount_untaxed']?.toDouble() ?? 0;
        // final vat_amount_tax = order['amount_tax']?.toDouble() ?? 0;

      } else {
        throw Exception("Order not found");
      }
    } catch (e) {
      print("Failed to fetch or generate PDF: $e");
    }
  }


  static Future<Map<String, dynamic>?> fetchOrderDetails( int salesOrderId) async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {
      'Content-Type': 'application/json',
      'api_key': AppGlobals.apiKey,
    };
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": [
          ["id", "=", salesOrderId],
        ],
        "sudo": 1,
        "limit": 4,
        "many": ["order_line"],
      },
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      final data = jsonDecode(response.body);

      if (data['result']?['status'] == 200 && data['result']?['count'] > 0) {
        return data['result']['response'][0];
      } else {
        throw Exception("Order not found");
      }
    } catch (e) {
      print("Error fetching order: $e");
      return null;
    }
  }
}

