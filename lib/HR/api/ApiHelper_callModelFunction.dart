import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;

// context: context,
//
// await ApiHelper.callModelFunction(
// model: "salesperson.visit.line",
// method: "function",
// ids: [visitId],
// function: "action_start_visit",
// successMessage: "Visit started",
// errorMessage: "Cannot start visit",
// );


//
// await ApiHelper.callModelFunction(
// context: context,
// model: "salesperson.visit.plan",
// method: "function",
// ids: [visitId],
// function: "action_start_visit",
// successMessage: "Visit started",
// errorMessage: "Cannot start visit",
// );



class ApiHelper {



  static Future<void> validateDeliveries(int saleOrderId) async {


    final url = Uri.parse("${AppGlobals.baseUrl}public_api/sale_order/validate_deliveries");

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "sale_order_id": saleOrderId,
          // "token": "your_secure_token" // if you added token check
        }
      }),
    );

    if (response.statusCode == 200) {
      final result = jsonDecode(response.body);
      final res = result["result"];

      if (res["success"] == true) {
        print("✅ Deliveries validated successfully.");
      } else {
        print("❌ Validation failed: ${res["error"]}");
      }
    } else {
      print("❌ HTTP error: ${response.statusCode}");
    }
  }










  static Future<void> callModelFunction({
    // required BuildContext context,
    required String model,
    required String method,
    required List<int> ids,
    required String function,
    Map<String, dynamic>? dict,
    String? successMessage,
    String? errorMessage,
  }) async {
    final url = Uri.parse(AppGlobals.apiUrlCreateUpdate);

    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": model,
        "method": method,
        "ids": ids,
        "function": function,
        "dict": dict ?? {},
      },
    };

    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(requestBody),
      );

      final responseData = jsonDecode(response.body);

      if (responseData["result"]["case"] == -3) {
        // _showSnackbar(context, errorMessage ?? "Action not allowed: ${responseData["result"]["error"]}");
      } else {
        // _showSnackbar(context, successMessage ?? "Action completed successfully.");
      }
    } catch (error) {
      // _showSnackbar(context, "Error: $error");
    }
  }

  // static void _showSnackbar(BuildContext context, String message) {
  //   ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  // }
}
