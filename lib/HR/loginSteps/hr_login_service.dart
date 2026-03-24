import 'dart:convert';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/api/ApiHelper_callModelFunction.dart';
import 'package:xvanFieldOpt/HR/api/OdooApiService.dart';
import 'package:xvanFieldOpt/HR/api/os_api_client.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/HomeScreen.dart';
import 'package:xvanFieldOpt/HR/loginSteps/logging/LogLoginHostoryInMSSQL.dart';

class GlobalUser {
  static bool get isEmdadCompany =>
      GlobalUser.company_name.toLowerCase().contains("emdad");

  static int? employeeId;

  static int? parent_id;
  static int? parent_id1;
  static int? parent_id2;

  static int? warehouse_id;
  static String? warehouse_name;

  static int? company_id;
  static String? employeeName;
  static String? parent_name;
  static String company_vat_number = '';
  static String company_address = '';

  static String company_name = '';
  static List<dynamic> customer_ids = [];
  static int? main_account_id;
  static int? default_payment_journal_id;
  static int? default_cash_account_id; //aug 2025

  static double? stock_value_limit;
  static double? stock_current_value;
  static double? max_cash_limit;

  static double? total_customer_credit;
  static double? total_customer_debit;

  static int? default_source_warehouse_id;
  static bool? allow_create_customer = false;
  static bool? allow_free_visits_mode = false;
  static bool? can_change_terms_of_payment = false;
  static bool? allow_confirm_payment = false;
  static bool? is_supervisor = false;
  static bool? allow_delivery_screen = false;

  static bool? is_inventory_admin = false;

  static bool? allow_sales_direct_invoice = false;
  static bool? allow_sales_direct_invoice_post = false;
  static bool? allow_sales_direct_delivery = false;

  static bool? must_take_photos_to_end_visit = false;
  static bool? block_sale_if_unpaid_invoices = false;
  static bool? can_request_delivery = false;
  static bool? can_request_merchandising = false;
  static bool? allow_offdate_visits = false;
  static bool? allow_off_distance_visits = false;

  //other calc
  static double emp_journal_total_value_cashInHand = 0.0;
  static String warehouse_inventory_summary = "";
}

// """Product: Quantity On Hand
// 95 RAS: 100001.0
// test_lot: 200.0
// eggs: 200.0

class HrLoginService {
  String _normalizeBaseUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }

  Uri _buildUri(String baseUrl, String path) {
    final base = _normalizeBaseUrl(baseUrl);
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse('$base$cleanPath');
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  Future<Map<String, dynamic>> _employeeSignIn({
    required String barcode,
    required String pin,
  }) async {
    final response = await http.post(
      _buildUri(AppGlobals.baseUrl, '/api/employee-sign-in'),
      headers: const {"Content-Type": "application/json"},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "barcode": barcode,
          "pin": pin,
          "db": AppGlobals.odooDatabase,
        },
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Server error: ${response.statusCode}");
    }

    final decoded = jsonDecode(response.body);
    final result = decoded is Map<String, dynamic> ? decoded["result"] : null;
    if (result is! Map<String, dynamic>) {
      throw Exception("Respuesta invalida de employee-sign-in");
    }

    return result;
  }

  Future<String?> loginHrUser({
    required BuildContext context,
    required String barcode,
    required String pin,
    required bool rememberMe,
  }) async {
    // if (AppGlobals.companyName.toLowerCase() == "petroly"//only hr
    // //  ||        AppGlobals.companyName.toLowerCase() == "od17"
    // )
    //   Navigator.push(
    //     context,
    //     MaterialPageRoute(builder: (context) => FuelTransactionsScreen()),
    //   );

    if (AppGlobals.companyName.toLowerCase() ==
        "petrogen" //only hr
    //  ||        AppGlobals.companyName.toLowerCase() == "od17"
    ) {
      AppGlobals.includeExtraFields = false;
    }

    // if (company)

    Map<String, dynamic> signInResult;
    try {
      signInResult = await _employeeSignIn(barcode: barcode, pin: pin);
    } catch (e) {
      return "Login failed: $e";
    }

    final status = _asInt(signInResult["status"]) ?? 0;
    if (status != 200) {
      return signInResult["error"]?.toString() ??
          signInResult["message"]?.toString() ??
          "Invalid login";
    }

    final apiKey = signInResult["api_key"]?.toString() ?? "";
    if (apiKey.isEmpty) {
      return "Invalid login: missing Api-Key";
    }
    final gfEmployeeToken =
        signInResult["gf_employee_token"]?.toString().trim() ?? "";

    AppGlobals.apiKey = apiKey;
    AppGlobals.gfEmployeeToken = gfEmployeeToken;
    try {
      await OsApiClient(
        baseUrl: AppGlobals.baseUrl,
        db: AppGlobals.odooDatabase,
      ).saveApiKey(apiKey);
    } catch (_) {}

    final employeeMap = signInResult["employee"];
    final signedInEmployeeId =
        employeeMap is Map<String, dynamic> ? _asInt(employeeMap["id"]) : null;

    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.employee",
        "fields": [
          "id",
          "name",
          "company_id",
          if (AppGlobals.includeExtraFields) ...[
            "warehouse_id",
            "parent_id",
            "warehouse_inventory_summary",
            "company_vat_number",
            "company_address",
            "customer_ids",
            "default_payment_journal_id",
            "default_cash_account_id",
            "stock_value_limit",
            "stock_current_value",
            "max_cash_limit",
            "default_source_warehouse_id",
            "allow_create_customer",
            "allow_free_visits_mode",
            "can_change_terms_of_payment",
            "allow_confirm_payment",
            "total_customer_credit",
            "total_customer_debit",
            "allow_sales_direct_invoice",
            "allow_sales_direct_invoice_post",
            "allow_sales_direct_delivery",
            "must_take_photos_to_end_visit",
            "block_sale_if_unpaid_invoices",
            "can_request_delivery",
            "can_request_merchandising",
            "allow_offdate_visits",
            "allow_off_distance_visits",
            "is_supervisor",
            "is_inventory_admin",
            "allow_delivery_screen",
          ],
        ],
        "domain":
            signedInEmployeeId != null
                ? [
                  ["id", "=", signedInEmployeeId],
                ]
                : [
                  "&",
                  ["barcode", "=", barcode],
                  ["pin", "=", pin],
                ],
        "sudo": 1,
        "limit": 2,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {
          "Content-Type": "application/json",
          "Api-Key": apiKey,
          "api_key": apiKey,
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode != 200) {
        return "Server error: ${response.statusCode}";
      }

      final responseData = jsonDecode(response.body);
      final result =
          responseData is Map<String, dynamic> ? responseData["result"] : null;
      if (result is! Map<String, dynamic>) {
        return "Invalid login response";
      }
      if (_asInt(result["status"]) != 200) {
        return result["message"]?.toString() ?? "Invalid login";
      }

      final rows = result["response"];
      if (rows is! List || rows.isEmpty) {
        return "Employee not found";
      }

      final user = rows[0];
      if (user is! Map<String, dynamic>) {
        return "Invalid employee payload";
      }
      GlobalUser.employeeId = user["id"];
      if (user["parent_id"] != null)
        if (user["parent_id"] != false) {
          GlobalUser.parent_id = user["parent_id"][0];
          GlobalUser.parent_name = user["parent_id"][1];
        } else {
          GlobalUser.parent_id = GlobalUser.employeeId;
        }

      GlobalUser.company_name = user["company_id"][1];
      GlobalUser.company_id = user["company_id"][0];
      GlobalUser.customer_ids = user["customer_ids"] ?? [];

      if (user["default_cash_account_id"] != null)
        if (user["default_cash_account_id"] is! bool) {
          GlobalUser.default_cash_account_id =
              user["default_cash_account_id"][0];
        }

      if (user["default_payment_journal_id"] != null)
        if (user["default_payment_journal_id"] is! bool) {
          GlobalUser.default_payment_journal_id =
              user["default_payment_journal_id"][0];
          GlobalUser.emp_journal_total_value_cashInHand =
              await OdooApiService.getAccountMoveLineSums2();
        }

      //get_update_emp_calculated_fields
      //action_update_customer_sales_data
      await ApiHelper.callModelFunction(
        // context: context,
        model: "hr.employee",
        method: "function",
        ids: [GlobalUser.employeeId!],
        function: "action_update_customer_sales_data",
        successMessage: "emp refresh",
        errorMessage: "Cannot refresh",
      );

      GlobalUser.stock_value_limit =
          (user["stock_value_limit"] ?? 0).toDouble();
      GlobalUser.stock_current_value =
          (user["stock_current_value"] ?? 0).toDouble();
      GlobalUser.max_cash_limit = (user["max_cash_limit"] ?? 0).toDouble();

      GlobalUser.allow_create_customer = user["allow_create_customer"] ?? false;
      GlobalUser.allow_free_visits_mode =
          user["allow_free_visits_mode"] ?? false;
      GlobalUser.can_change_terms_of_payment =
          user["can_change_terms_of_payment"] ?? false;
      GlobalUser.allow_confirm_payment = user["allow_confirm_payment"] ?? false;

      GlobalUser.total_customer_credit =
          (user["total_customer_credit"] ?? 0).toDouble();
      GlobalUser.total_customer_debit =
          (user["total_customer_debit"] ?? 0).toDouble();

      GlobalUser.allow_sales_direct_invoice =
          user["allow_sales_direct_invoice"] ?? false;
      GlobalUser.allow_sales_direct_invoice_post =
          user["allow_sales_direct_invoice_post"] ?? false;
      GlobalUser.allow_sales_direct_delivery =
          user["allow_sales_direct_delivery"] ?? false;

      GlobalUser.must_take_photos_to_end_visit =
          user["must_take_photos_to_end_visit"] ?? false;
      GlobalUser.block_sale_if_unpaid_invoices =
          user["block_sale_if_unpaid_invoices"] ?? false;

      GlobalUser.can_request_delivery = user["can_request_delivery"] ?? false;
      GlobalUser.can_request_merchandising =
          user["can_request_merchandising"] ?? false;
      GlobalUser.allow_offdate_visits = user["allow_offdate_visits"] ?? false;
      GlobalUser.allow_off_distance_visits =
          user["allow_off_distance_visits"] ?? false;

      GlobalUser.is_supervisor = user["is_supervisor"] ?? false;
      GlobalUser.is_inventory_admin = user["is_inventory_admin"] ?? false;
      GlobalUser.allow_delivery_screen = user["allow_delivery_screen"] ?? false;

      if (user["default_source_warehouse_id"] != null &&
          user["default_source_warehouse_id"] is List) {
        GlobalUser.default_source_warehouse_id =
            user["default_source_warehouse_id"][0];
      } else {
        GlobalUser.default_source_warehouse_id = null;
      }

      GlobalUser.main_account_id = user["main_account_id"];

      if (AppGlobals.includeExtraFields) {
        if (user["warehouse_id"] == null ||
            user["warehouse_id"] is! List ||
            user["warehouse_id"].isEmpty) {
          return "No warehouse is set for the employee";
        } else {
          GlobalUser.warehouse_id = user["warehouse_id"][0];
          GlobalUser.warehouse_name = user["warehouse_id"][1] ?? '';
          GlobalUser.warehouse_inventory_summary =
              user["warehouse_inventory_summary"] ?? '';
        }

        if (user["company_vat_number"] == null ||
            user["company_vat_number"] is bool) {
          return "No company VAT number is set for the employee";
        } else {
          GlobalUser.company_vat_number = user["company_vat_number"];
        }

        if (user["company_address"] == null ||
            user["company_address"] is bool) {
          return "No company VAT number is set for the employee";
        } else {
          GlobalUser.company_address = user["company_address"];
        }
      }
      GlobalUser.employeeName = user["name"] ?? '';

      OdooService().initialize(
        odooUrl: AppGlobals.baseUrl,
        db: AppGlobals.odooDatabase,
        login: AppGlobals.userName,
        password: AppGlobals.password,
      );

      if (rememberMe) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('barcode', barcode);
        await prefs.setString('pin', pin);
        await prefs.setBool('rememberMe', true);
        await prefs.setString('gf_employee_token', gfEmployeeToken);
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('barcode');
        await prefs.remove('pin');
        await prefs.setBool('rememberMe', false);
        await prefs.setString('gf_employee_token', gfEmployeeToken);
      }

      if (!context.mounted) return null;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );

      // Fire and forget - non-blocking
      Future.microtask(() {
        OdooService_log.logUserLogin(
          companyCredentialId: GlobalUser.company_id!,
          loggedInBy: barcode, // or get it from result
        );
      });

      return null;
    } catch (e) {
      return "Login failed: $e";
    }
  }
}
