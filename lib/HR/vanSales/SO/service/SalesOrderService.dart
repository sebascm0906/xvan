///updated for dgnx  dngx
library;

import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/ApiHelper_callModelFunction.dart';
import 'package:xvanFieldOpt/HR/api/Sales.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/payment_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesModels.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderDet/SalesOrderDetailScreen.dart';

class SalesOrderService {
  // ========= helpers (totals, parsing) =========
  static double _d(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  /// Subtotal de línea = qty * price_unit_base * (1 - discount/100)
  /// - price_unit_base: preferimos defaultPrice (precio “tachado/base”)
  /// - discount: % (ej 36.11)
  static double _lineNet(Map<String, dynamic> line) {
    final qty = _d(line["quantity"]);
    final priceUnitBase = _d(line["defaultPrice"] ?? line["price"]);
    final discountPct = _d(line["discount"]);
    final factor = (100.0 - discountPct) / 100.0;
    return qty * priceUnitBase * factor;
  }

  static double _orderNet(List<Map<String, dynamic>> lines) {
    return lines.fold(0.0, (sum, line) => sum + _lineNet(line));
  }

  // Static method to fetch a sales order by ID
  static Future<SaleOrder> fetchOrderById(int id) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": [
          ["id", "=", id],
        ],
        "sudo": 1,
        "many": ["order_line"], // Include related order lines
        "limit": 1,
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      final resultList = decoded['result']['response'] as List;

      if (resultList.isNotEmpty) {
        return SaleOrder.fromJson(resultList.first);
      } else {
        throw Exception('No order found for ID $id');
      }
    } else {
      throw Exception('Failed to fetch order: ${response.statusCode}');
    }
  }

  static Future<void> createSalesOrder_func({
    required BuildContext context,
    required int customerId,
    required String requestKey,
    required bool is_require_delivery,
    required bool is_require_merchandising,
    required int? visit_plan_id,
    required int? visit_line_id,
    required List<Map<String, dynamic>> orderLines,
    required GlobalKey<FormState> formKey,
    required Map<String, dynamic>? visit,
    required bool isVisitMode,
    required bool isDirectInvoice,
    required bool create_delivery,
    required bool isRequireDelivery,
    required bool isQuotation,
    Map<String, dynamic>? term,
    int? payment_term_id_int,

    // NEW TOGGLE + OPTIONALS (do not remove any existing params)
    bool useSoPayController = false,
    String? paymentNote,
    int? paymentMethodLineId,
  }) async {
    // ✅ FIX: total real = base * (1 - discount)
    double totalAmount = _orderNet(orderLines);

    if (!formKey.currentState!.validate()) return;
    if (orderLines.isEmpty) {
      _showError(context, tr("please_add_order_lines"));
      return;
    }

    final Uri url = Uri.parse(AppGlobals.apiUrlCreateUpdate);
    final requestBody = _buildRequestBody(
      customerId: customerId,
      requestKey: requestKey,
      payment_term_id: payment_term_id_int,
      is_require_delivery: is_require_delivery,
      is_require_merchandising: is_require_merchandising,
      visit_plan_id: visit_plan_id,
      visit_line_id: visit_line_id,
      orderLines: orderLines,
      isVisitMode: isVisitMode,
      visit: visit,
    );

    try {
      _showLoading(context, tr("creating_order"));
      final orderId = await _createSalesOrderWithIdempotency(
        url: url,
        requestBody: requestBody,
        customerId: customerId,
        requestKey: requestKey,
      );
      Navigator.of(context).pop(); // remove loading

      _showSuccess(context, "${tr('sales_order_created')} (ID: $orderId)");

      if (!isQuotation) {
        await confirmSalesOrderActionConfirm(orderId, context);

        if (create_delivery) {
          await Future.delayed(const Duration(seconds: 2));
          await ApiHelper.validateDeliveries(orderId);
        }

        if (isDirectInvoice) {
          final int invoiceId = await confirmSalesOrderAndCreateInvoice(
            orderId,
            context,
          );
          if (invoiceId != -1 && GlobalUser.allow_sales_direct_invoice_post!) {
            await postSingleInvoice(invoiceId, context);
          }
        }
      }

      final orderObject = await SalesOrderService.fetchOrderById(orderId);
      totalAmount = orderObject.amountTotal;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder:
              (_) => SalesOrderDetailScreen(visit: visit, order: orderObject),
        ),
      );

      SaleService.fetchAndGeneratePdf_saleOrder_byId(orderId);

      if (term != null && term["min_days"] == 0) {
        if (useSoPayController) {
          final ok = await _paySaleOrderViaController(
            saleOrderId: orderId,
            amount: totalAmount,
            journalId: GlobalUser.default_payment_journal_id!,
            paymentMethodLineId: paymentMethodLineId,
            communication: paymentNote ?? "Auto Payment",
            visitPlanId: visit_plan_id,
            visitLineId: visit_line_id,
          );
          if (ok) {
            print("✅ SO payment controller settled payment for SO $orderId");
          }
        } else {
          final paymentId =
              await PaymentService.createAndValidateCustomerPayment(
                customerId: customerId,
                amount: totalAmount,
                journalId: GlobalUser.default_payment_journal_id!,
                memo: "Auto Payment",
                employeeId: GlobalUser.employeeId!,
                visitId: visit_plan_id,
                visitLineId: visit_line_id,
              );

          if (paymentId != null) {
            print("✅ Payment created with ID: $paymentId");
          } else {
            print("❌ Payment creation failed");
          }
        }
      }
    } catch (e) {
      // si el loading dialog sigue abierto, intenta cerrarlo
      try {
        Navigator.of(context).pop();
      } catch (_) {}
      _showError(context, "${tr('error_occurred')}: $e");
    }
  }

  static Map<String, dynamic> _buildRequestBody({
    required int customerId,
    required String requestKey,
    required int? payment_term_id,
    required bool is_require_delivery,
    required bool is_require_merchandising,
    required int? visit_plan_id,
    required int? visit_line_id,
    required List<Map<String, dynamic>> orderLines,
    required bool isVisitMode,
    required Map<String, dynamic>? visit,
  }) {
    return {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "sudo": 1,
        "method": "create",
        "dict": {
          "partner_id": customerId,
          "note": "salesApp",
          "client_order_ref": _buildClientOrderRef(requestKey),
          "warehouse_id": GlobalUser.warehouse_id,
          "company_id": GlobalUser.company_id,

          if (GlobalUser.company_name.toLowerCase().contains("emdad") == true ||
              GlobalUser.company_name == "emtest")
            "workflow_id": false,

          if (payment_term_id != null) "payment_term_id": payment_term_id,
          "is_require_delivery": is_require_delivery,
          "is_require_merchandising": is_require_merchandising,
          if (isVisitMode && visit != null) "visit_plan_id": visit_plan_id,
          if (isVisitMode && visit != null) "visit_line_id": visit["id"],
          "employee_id": GlobalUser.employeeId,

          "order_line":
              orderLines.map((line) {
                final qty = _d(line["quantity"]);
                final discount = _d(line["discount"]);

                // ✅ FIX: manda a Odoo el precio base (tachado) + descuento
                final priceUnitBase = _d(line["defaultPrice"] ?? line["price"]);

                return [
                  0,
                  0,
                  {
                    "product_id": line["product_id"],
                    "product_uom_qty": qty,
                    "discount": discount,
                    "price_unit": priceUnitBase,
                    "lot_id": line["lot_id"],
                    "lot_name": line["lot_name"],
                  },
                ];
              }).toList(),
        },
      },
    };
  }

  static Future<int> _createSalesOrderWithIdempotency({
    required Uri url,
    required Map<String, dynamic> requestBody,
    required int customerId,
    required String requestKey,
  }) async {
    final existingId = await _findExistingOrderIdByRequestKey(
      customerId: customerId,
      requestKey: requestKey,
    );
    if (existingId != null) return existingId;

    final firstAttempt = await _postCreate(url, requestBody);
    if (firstAttempt != null && firstAttempt.statusCode == 200) {
      return extractIdFromResponse(firstAttempt.body);
    }

    for (int attempt = 0; attempt < 4; attempt++) {
      await Future.delayed(const Duration(seconds: 2));
      final recoveredOrderId = await _findExistingOrderIdByRequestKey(
        customerId: customerId,
        requestKey: requestKey,
      );
      if (recoveredOrderId != null) return recoveredOrderId;
    }

    throw Exception(tr("failed_to_create_order"));
  }

  static Future<http.Response?> _postCreate(
    Uri url,
    Map<String, dynamic> body,
  ) async {
    try {
      return await http
          .post(url, headers: _jsonHeaders(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      return null;
    }
  }

  static Future<int?> _findExistingOrderIdByRequestKey({
    required int customerId,
    required String requestKey,
  }) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "fields": ["id"],
        "domain": [
          ["client_order_ref", "=", _buildClientOrderRef(requestKey)],
          ["partner_id.id", "=", customerId],
          if (GlobalUser.employeeId != null)
            ["employee_id.id", "=", GlobalUser.employeeId],
        ],
        "sudo": 1,
        "limit": 1,
      },
    };

    try {
      final response = await http
          .post(
            Uri.parse(AppGlobals.baseUrlGetRecords18),
            headers: _jsonHeaders(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final result = decoded["result"] as Map<String, dynamic>?;
      final records = (result?["response"] as List?) ?? const [];
      if (records.isEmpty) return null;

      final id = records.first["id"];
      return id is int ? id : int.tryParse(id.toString());
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _jsonHeaders() {
    return {
      "Content-Type": "application/json",
      if (AppGlobals.apiKey.isNotEmpty) "api_key": AppGlobals.apiKey,
    };
  }

  static String _buildClientOrderRef(String requestKey) {
    return "MOBILE-SO-$requestKey";
  }

  static void _showLoading(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => AlertDialog(
            content: Row(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 16),
                Expanded(child: Text(message)),
              ],
            ),
          ),
    );
  }

  static void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("❌ $message"), backgroundColor: Colors.red),
    );
  }

  static void _showSuccess(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  static int extractIdFromResponse(String responseBody) {
    final decoded = jsonDecode(responseBody);
    return decoded['result']['id'];
  }

  static Future<int> confirmSalesOrderActionConfirm(
    int orderId,
    BuildContext context,
  ) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "method": "function",
        "sudo": 1,
        "ids": [orderId],
        "function": "confirm_if_draft",
        "dict": {},
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(body),
    );

    final data = jsonDecode(response.body);
    final result = data['result'];

    if (result != null && result.containsKey('error')) {
      _showError(context, result['error']);
      return -1;
    }

    return -1; // (tu código original ya lo dejaba así)
  }

  static Future<int> confirmSalesOrderAndCreateInvoice(
    int orderId,
    BuildContext context,
  ) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "method": "function",
        "sudo": 1,
        "ids": [orderId],
        "function": "confirm_and_create_invoice",
        "dict": {},
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final result = data['result'];

      if (result != null && result.containsKey('error')) {
        _showError(context, result['error']);
        return -1;
      }

      final success = result?['success'] ?? false;
      final invoiceId = result?['result']?['invoice_id'] ?? -1;

      if (success && invoiceId != -1) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sales Order confirmed. Invoice ID: $invoiceId'),
          ),
        );
        return invoiceId;
      } else {
        _showError(
          context,
          'Sales Order confirmed, but no invoice was created',
        );
        return -1;
      }
    } catch (e) {
      _showError(context, 'Error during confirmation: $e');
      return -1;
    }
  }

  static Future<void> postSingleInvoice(
    int invoiceId,
    BuildContext context,
  ) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.move",
        "method": "function",
        "sudo": 1,
        "ids": [invoiceId],
        "function": "post_single_invoice",
        "dict": {},
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final result = data['result'];
      final success = result?['success'] ?? false;

      if (success && result["result"]["invoice_posted"] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Invoice ${result["result"]['invoice_id']} posted successfully',
            ),
          ),
        );
      } else {
        final error = result?['error'] ?? 'Failed to post invoice';
        _showError(context, error);
      }
    } catch (e) {
      _showError(context, 'Error posting invoice: $e');
    }
  }

  // NEW: helper that calls /api/sale/pay
  static Future<bool> _paySaleOrderViaController({
    required int saleOrderId,
    required double amount,
    required int journalId,
    int? paymentMethodLineId,
    String? communication,
    int? visitPlanId,
    int? visitLineId,
  }) async {
    final url = Uri.parse("${AppGlobals.baseUrl}api/sale/pay");

    final payload = <String, dynamic>{
      "sale_order_id": saleOrderId,
      "journal_id": journalId,
      "amount": amount,
      "payment_date": DateTime.now().toIso8601String().split('T').first,
      if (paymentMethodLineId != null)
        "payment_method_line_id": paymentMethodLineId,
      if (communication != null && communication.isNotEmpty)
        "communication": communication,
      if (visitPlanId != null) "visit_plan_id": visitPlanId,
      if (visitLineId != null) "visit_line_id": visitLineId,
    };

    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    final resp = await http.post(
      url,
      headers: headers,
      body: jsonEncode(payload),
    );
    if (resp.statusCode != 200) {
      throw Exception("SO pay API failed: ${resp.statusCode} ${resp.body}");
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    if (decoded["ok"] == true) {
      return true;
    } else {
      final err = decoded["error"] ?? "Unknown error";
      throw Exception("SO pay API returned error: $err");
    }
  }
}
