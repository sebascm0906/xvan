
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;


class CustomerService_statistics {

  static Future<void> action_force_compute_sales_data(int customerId,
      BuildContext context) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "res.partner",
        "method": "function",
        "ids": [customerId],
        "function": "action_force_compute_sales_data",
        "dict": {},
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {
          "Content-Type": "application/json",
          "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final success = data['result']?['success'] ?? false;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('refresh_totals'))),
        );
      }
    } catch (e) {
      // handle error
    }
  }

}