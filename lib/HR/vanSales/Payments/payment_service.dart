import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/ApiHelper_callModelFunction.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class PaymentService {
  static Future<int?> fetchPaymentMethodLineId(int journalId) async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);

    final headers = {
      'Content-Type': 'application/json',
      'x-api-key': AppGlobals.apiKey,
    };

    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "account.payment.method.line",
        "fields": ["id"],
        "domain": [
          ["payment_method_id", "=", 1],
          ["journal_id", "=", journalId]
        ],
        "sudo": 1,
        "limit": 1
      }
    });

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final result = data["result"];
      if (result != null && result["status"] == 200 && result["response"].isNotEmpty) {
        return result["response"][0]["id"];
      }
    }

    return null;
  }




  static Future<int?> createAndValidateCustomerPayment({
    required int customerId,
    required double amount,
    required int journalId,
    String memo = "",
    int? visitId,
    int? visitLineId,
    required int employeeId,
  }) async
    {


    final String currentDate =
    DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now());


    int? PaymentMethodLineId = await fetchPaymentMethodLineId(journalId);
    final Map<String, dynamic> dict = {
      "partner_id": customerId,
      "amount": amount,
      "payment_type": "inbound",
      "partner_type": "customer",
      "journal_id": journalId,
      "payment_method_id": 1,
      "payment_method_line_id": PaymentMethodLineId,
      "memo": memo,
      "date": currentDate,
      "employee_id": employeeId,
    };

    if (visitId != null && visitLineId != null) {
      dict["visit_id"] = visitId;
      dict["visit_line_id"] = visitLineId;
    }

    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.payment",
        "method": "create",
        "dict": dict,
        "sudo": 1,
      }
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {"Content-Type": "application/json", "api_key": AppGlobals.apiKey},
      body: jsonEncode(requestBody),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data["result"]?['success'] == true) {
        final int paymentId = data["result"]['id'];

        if (GlobalUser.allow_confirm_payment!) {
          await ApiHelper.callModelFunction(
            model: "account.payment",
            method: "function",
            ids: [paymentId],
            function: "action_post_and_validate_no_settle",
            successMessage: "Payment validated",
            errorMessage: "Payment validation failed",
          );

          await Future.delayed(const Duration(seconds: 1));

          await ApiHelper.callModelFunction(
            model: "account.payment",
            method: "function",
            ids: [paymentId],
            // function: "action_settle",
            function: "action_post_and_smart_settle",
            successMessage: "Payment settled",
            errorMessage: "Payment settle failed",
          );
        }

        return paymentId;
      }
    }

    return null;
  }




  static Future<List<Map<String, dynamic>>> fetchPaymentTerms(BuildContext context) async {
    final Uri url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.payment.term",
        "fields": ["id", "name", "min_days"],
        "limit": 200,
        "sudo": 1,
        "lang": AppGlobals.getLocalePrefix(context),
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
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["result"]["status"] == 200) {
          return List<Map<String, dynamic>>.from(data["result"]["response"]);
        }
      }
    } catch (e) {
      print("Error fetching payment terms: $e");
    }
    return [];
  }
}
