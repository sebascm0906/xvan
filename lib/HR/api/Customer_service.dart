import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/Customer_Group_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/models/CustomerDetails.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class CustomerService {
  static Future<Map<String, dynamic>?> getCustomerDetails(
    int customerId,
  ) async {
    final requestBody = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "res.partner",
        "fields": [
          "approved_by_coach",
          "allow_change_gps_location",
          "total_debit",
          "total_paid_posted",
          "total_paid_draft",
          "favorite_summary",
          "total_sales_amount",
          "credit_limit",
          "vat",
          "property_product_pricelist",
          "property_payment_term_id",
          "group_id",
          "phone",
          "mobile",
          "max_unpaid_invoice_count",
          "unpaid_invoice_count",
          "allowedDistance",
          "latitude",
          "longitude",

          "due_unpaid_invoice_count",
          "non_due_unpaid_invoice_count",
          "allow_skip_limit_once",
          "id",
        ],
        "domain": [
          ["id", "=", customerId],
        ],
        "sudo": 1,
        "limit": 1,

      },
    });

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {"Content-Type": "application/json"},
        body: requestBody,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["result"]["status"] == 200 && data["result"]["count"] > 0) {
          return data["result"]["response"][0];
        }
      } else {
        throw Exception("Failed to fetch customer details");
      }
    } catch (e) {
      debugPrint("Error: ${e.toString()}");
    }

    return null;
  }



















  // If you are using get_it for dependency injection
  // final AppGlobals appGlobals = GetIt.I<AppGlobals>();  // Access AppGlobals through GetIt

  Future<bool> updateCustomerLocation(
    int customerId,
    double lat,
    double lng,
    BuildContext context,
  ) async {
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "lang": AppGlobals.getLocalePrefix(context),
      "params": {
        "model": "res.partner",
        "method": "update",
        "ids": [customerId],
        "dict": {"latitude": lat, "longitude": lng},
        "app": "blazorPage",
        "app_ver": "1.0.0",
      },
    });

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {"Content-Type": "application/json"},
      body: body,
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data["result"]["success"] == true) {
      // Access _showSnackBar through the context
      _showSnackBar(context, "✅ Customer location updated.", Colors.green);
      return true;
    } else {
      throw Exception("Customer update failed: ${data["result"]["message"]}");
    }
  }

  // Make _showSnackBar a top-level function or put it in a helper class
  void _showSnackBar(BuildContext context, String message, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }





  Future<void> updateVisitLocation(int visitId, String url,
  BuildContext context) async {
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "lang": AppGlobals.getLocalePrefix(context),
      "params": {
        "model": "salesperson.visit.line",
        "method": "update",
        "ids": [visitId],
        "dict": {"google_maps_url": url},
        "app": "update_location_ext",
        "app_ver": "1.0.0",
      },
    });

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {"Content-Type": "application/json"},
      body: body,
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data["result"]["success"] == true) {
      _showSnackBar(context ,"Visit Updated with Google Maps URL!", Colors.blue);
    } else {
      throw Exception("Visit update failed: ${data["result"]["message"]}");
    }
  }





  Future<CustomerGroup?> fetchCustomerGroupOnLoad(CustomerDetails? customerDetails) async {
    if (customerDetails?.groupId != null) {
      final group = await fetchCustomerGroup(customerDetails!.groupId!);
      return group;
    }
    return null;
  }

}
