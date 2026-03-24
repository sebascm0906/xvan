// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'package:xvanFieldOpt/Constants.dart';
//
// class EmployeeLoanService {
//   static Future<void> createLoanRecord({
//     required BuildContext context,
//     required Map<String, dynamic> loanData,
//   }) async {
//     final url = Uri.parse(AppGlobals.apiUrlCreateUpdate);
//
//     final Map<String, dynamic> requestBody = {
//       "jsonrpc": "2.0",
//       "params": {
//         "model": "employee.loan",
//         "method": "create",
//         "sudo": 1,
//         "dict": loanData,
//       }
//     };
//
//     try {
//       final response = await http.post(
//         url,
//         headers: {
//           'Content-Type': 'application/json',
//           'x-api-key': AppGlobals.apiKey,
//         },
//         body: jsonEncode(requestBody),
//       );
//
//       if (response.statusCode == 200) {
//         final Map<String, dynamic> result = jsonDecode(response.body);
//
//
//         if (result['result'] != null && result['result']['success'] == true) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(
//               content: Text("✅ Loan created successfully (ID: ${result['result']['id']})"),
//               backgroundColor: Colors.green,
//             ),
//           );
//         } else {
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(
//               content: Text("❌ Failed to create loan"),
//               backgroundColor: Colors.red,
//             ),
//           );
//         }
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(
//             content: Text("❌ Server error: ${response.statusCode}"),
//             backgroundColor: Colors.red,
//           ),
//         );
//       }
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           content: Text("❌ Error: $e"),
//           backgroundColor: Colors.red,
//         ),
//       );
//     }
//   }
// }

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class EmployeeLoanService {
  static Future<bool> createLoanRecord({
    required BuildContext context,
    required Map<String, dynamic> loanData,
  }) async {
    final url = Uri.parse(AppGlobals.apiUrlCreateUpdate);

    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "employee.loan",
        "method": "create",
        "sudo": 1,
        "dict": loanData,
      }
    };
String errorMessage="";
    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': AppGlobals.apiKey,
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        final result = body['result'];
        if(result["error"]!= null) {
          errorMessage = result["error"];
        }
        if (result != null && result['success'] == true) {


          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("✅ Loan created successfully (ID: ${result['id']})"),
              backgroundColor: Colors.green,
            ),
          );
          return true;
        } else {
          final String errorMessage = result?['error']?.toString() ?? "❌ Unknown error occurred.";
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage ),//errorMessage
              backgroundColor: Colors.red,
            ),
          );
          return false;
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("❌ Server error: ${response.statusCode}"),
            backgroundColor: Colors.red,
          ),
        );
        return false;
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("❌ Exception: $e"),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
  }
}

