import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/ApiHelper_callModelFunction.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/SalesOrderDetailsPrintHelper.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/service/SalesOrderService.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesModels.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderDet/OrderLinesTable.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderDet/PaymentStatusBanner.dart';

// If you use these sections from elsewhere, keep imports as-is.

class SalesOrderDetailScreen extends StatefulWidget {
  final SaleOrder order;
  final Map<String, dynamic>? visit;

  const SalesOrderDetailScreen({
    super.key,
    required this.order,
    this.visit,
  });

  @override
  State<SalesOrderDetailScreen> createState() => _SalesOrderDetailScreenState();
}

class _SalesOrderDetailScreenState extends State<SalesOrderDetailScreen>
    with SingleTickerProviderStateMixin {
  static const double _eps = 1e-6;

  late SaleOrder _order; // always render from this, not widget.order
  double _grandTotal = 0;

  PdfPageFormat _selectedFormat = PdfPageFormat.roll80;
  String get _selectedFormatLabel =>
      _selectedFormat == PdfPageFormat.a4 ? 'A4' :
      _selectedFormat == PdfPageFormat.roll57 ? '57' :
      _selectedFormat == PdfPageFormat.roll80 ? '80' : '';

  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  // --- Helpers ---
  List<String> get _lineInvStatuses =>
      _order.orderLines.map((l) => (l.invoice_status ?? '').toLowerCase()).toList();

  List<double> get _lineQtyToDeliver =>
      _order.orderLines.map((l) => l.qty_to_deliver ?? 0.0).toList();

  bool get _allDelivered =>
      _lineQtyToDeliver.isNotEmpty && _lineQtyToDeliver.every((q) => q <= _eps);
  bool get _allNotDelivered =>
      _lineQtyToDeliver.isNotEmpty && _lineQtyToDeliver.every((q) => q > _eps);
  bool get _partiallyDelivered => !_allDelivered && !_allNotDelivered;

  // Delivery flags
  bool get _isDelivered => _allDelivered;
  bool get _isNotDelivered => _allNotDelivered;
  bool get _isPartiallyDelivered => _partiallyDelivered;

  // Show buttons
  bool get _showDeliverBtn =>
      _isConfirmed && !_isDelivered && _order.state.toLowerCase() != 'cancel';

  bool get _showInvoiceBtn => _isConfirmed && _any('to invoice');

  bool _all(String v) =>
      _lineInvStatuses.isNotEmpty && _lineInvStatuses.every((s) => s == v);
  bool _any(String v) => _lineInvStatuses.any((s) => s == v);

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    _recalcTotals();

    _controller =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  void _recalcTotals() {
    double subtotal = 0, tax = 0;
    for (final l in _order.orderLines) {
      subtotal += l.price_subtotal;
      tax += l.price_tax;
    }
    _grandTotal = subtotal + tax;
  }

  Future<void> _reloadOrder() async {
    try {
      final fresh = await SalesOrderService.fetchOrderById(_order.id);
      setState(() {
        _order = fresh;
        _recalcTotals();
      });
    } catch (_) {/* keep old UI if refresh fails */}
  }

  // --- Payment flags ---
  bool get _isFullyPaid => _order.amountUnpaid <= _eps;
  bool get _isPartiallyPaid => _order.amountPaid > _eps && !_isFullyPaid;
  bool get _isNotPaid => _order.amountPaid <= _eps;

  // --- Invoicing flags ---
  bool get _isFullyInvoiced => _all('invoiced');
  bool get _isNotInvoiced => _all('no');
  bool get _isPartiallyInvoiced => !_isFullyInvoiced && !_isNotInvoiced;

  double get _qtyToDeliverSum =>
      _order.orderLines.fold(0.0, (a, l) => a + (l.qty_to_deliver));

  int get _linesToInvoiceCount =>
      _lineInvStatuses.where((s) => s == 'to invoice').length;

  // --- Actions ---
  Future<void> _handleDeliver() async {
    final m = ScaffoldMessenger.of(context);
    try {
      m.showSnackBar(SnackBar(content: Text(tr("processing_delivery"))));
      await ApiHelper.validateDeliveries(_order.id);
      m.showSnackBar(SnackBar(content: Text(tr("delivery_created_emoji"))));
      await _reloadOrder();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('${tr("delivery_failed")}: $e')));
    }
  }

  Future<void> _handleInvoice() async {
    final m = ScaffoldMessenger.of(context);
    try {
      m.showSnackBar(SnackBar(content: Text(tr("creating_invoice"))));
      final int invoiceId =
      await SalesOrderService.confirmSalesOrderAndCreateInvoice(_order.id, context);
      if (invoiceId != -1 && GlobalUser.allow_sales_direct_invoice_post!) {
        await SalesOrderService.postSingleInvoice(invoiceId, context);
      }
      m.showSnackBar(SnackBar(
          content: Text('${tr("invoice_created_emoji")} #$invoiceId')));
      await _reloadOrder();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('${tr("invoice_failed")}: $e')));
    }
  }

  void _onReturnItems() {
    final lines = _order.orderLines.map((line) => {
      "product_id": line.product_id,
      "product_uom_id": line.product_uom,
      "name": '${tr("refunded")} ${line.name.trim()}',
      "quantity": line.product_uom_qty,
      "price_unit": line.price_unit,
    }).toList();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          double total = 0.0, tax = 0.0;
          for (int i = 0; i < lines.length; i++) {
            final item = lines[i];
            final qty = (item["quantity"] ?? 0) as num;
            final price = (item["price_unit"] ?? 0) as num;
            total += qty * price;

            final originalLine = _order.orderLines[i];
            if (originalLine.price_subtotal > 0) {
              tax += (originalLine.price_tax / originalLine.price_subtotal) * (qty * price);
            }
          }
          final grand = total + tax;

          return AlertDialog(
            title: Text(tr("return_items")),
            content: SingleChildScrollView(
              child: Column(
                children: [
                  ...List.generate(lines.length, (index) {
                    final item = lines[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((item["name"] ?? "").toString(),
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          TextFormField(
                            initialValue: item["quantity"].toString(),
                            keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (val) => setState(() {
                              item["quantity"] = double.tryParse(val) ?? 0;
                            }),
                            decoration: InputDecoration(labelText: tr("qty")),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(),
                  Text('${tr("subtotal")}: ${total.toStringAsFixed(2)} ${tr("sar")}'),
                  Text('${tr("tax")}: ${tax.toStringAsFixed(2)} ${tr("sar")}'),
                  Text('${tr("total")}: ${grand.toStringAsFixed(2)} ${tr("sar")}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr("cancel"))),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context, true);
                  await _submitReturn(lines);
                  await _reloadOrder();
                },
                child: Text(tr("submit")),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _submitReturn(List<Map<String, dynamic>> editedLines) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final payload = {
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "model": "account.move",
          "method": "create",
          "dict": [
            {
              "move_type": "out_refund",
              "partner_id": _order.partnerId,
              "invoice_origin": _order.name,
              "invoice_date":
              DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now()),
              "invoice_line_ids": editedLines
                  .map((item) => [
                0,
                0,
                {
                  "product_id": item["product_id"],
                  "quantity": item["quantity"],
                  "price_unit": item["price_unit"],
                  "product_uom_id": item["product_uom_id"],
                  "name": item["name"],
                }
              ])
                  .toList(),
            }
          ],
          "sudo": 1,
        }
      };

      final resp = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );
      final data = jsonDecode(resp.body);

      if (resp.statusCode == 200 && data["result"]?["success"] == true) {
        messenger.showSnackBar(SnackBar(
            content: Text('${tr("credit_note_created")} (${tr("id")}: ${data["result"]["id"]})')));
      } else {
        throw Exception(data["result"]?["message"] ?? "Unknown error");
      }
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('${tr("credit_note_failed")}: $e')));
    }
  }

  // --- UI ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              '${tr("order")} #${_order.id} - ${_order.partnerName ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),
            Text(_order.name,
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis),
          ],
        ),
        centerTitle: true,
        elevation: 4,
        actions: [
          Row(
            children: [
              Text(_selectedFormatLabel,
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
              PopupMenuButton<PdfPageFormat>(
                icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                tooltip: tr("select_paper_size"),
                onSelected: (format) => setState(() => _selectedFormat = format),
                itemBuilder: (context) => [
                  PopupMenuItem(
                      value: PdfPageFormat.roll80, child: Text(tr("roll_80"))),
                  PopupMenuItem(
                      value: PdfPageFormat.a4, child: Text(tr("a4"))),
                  PopupMenuItem(
                      value: PdfPageFormat.roll57, child: Text(tr("roll_57"))),
                ],
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: tr("print"),
            onPressed: () {
              final printer = SalesOrderDetailsPrinter(
                _selectedFormat,
                salesOrderId: _order.id,
                customerId: _order.partnerId!,
              );
              printer.printSalesOrderDetails();
            },
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: tr("share_invoice"),
            onPressed: () {
              final printer = SalesOrderDetailsPrinter(
                _selectedFormat,
                salesOrderId: _order.id,
                customerId: _order.partnerId!,
              );
              printer.printSalesOrderDetails_WHATASAPP();
            },
          ),
        ],
      ),
      backgroundColor: const Color(0xFFF9FAFB),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: RefreshIndicator(
          onRefresh: _reloadOrder,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Payment banner
                PaymentStatusBanner(
                  isFullyPaid: _isFullyPaid,
                  isPartiallyPaid: _isPartiallyPaid,
                  amountPaid: _order.amountPaid,
                ),

                // Badges
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: [
                      if (_isFullyPaid)
                        _statusBadge(tr("paid"), Colors.green),
                      if (_isPartiallyPaid)
                        _statusBadge(tr("partially_paid"), Colors.orange),
                      if (_isNotPaid) _statusBadge(tr("not_paid"), Colors.red),

                      if (_isFullyInvoiced)
                        _statusBadge(tr("invoiced"), Colors.teal)
                      else if (_isPartiallyInvoiced)
                        _statusBadge(tr("partially_invoiced"), Colors.deepOrange)
                      else
                        _statusBadge(tr("not_invoiced"), Colors.redAccent),

                      if (_isDelivered)
                        _statusBadge(tr("delivered"), Colors.green)
                      else if (_isPartiallyDelivered)
                        _statusBadge(tr("partially_delivered"), Colors.orange)
                      else
                        _statusBadge(tr("not_delivered"), Colors.redAccent),
                    ],
                  ),
                ),

                // Action buttons
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (_showConfirmBtn)
                        ElevatedButton.icon(
                          icon: const Icon(Icons.verified_outlined),
                          label: Text(tr("confirm")),
                          onPressed: _handleConfirm,
                        ),
                      if (_showDeliverBtn)
                        ElevatedButton.icon(
                          icon: const Icon(Icons.local_shipping_outlined),
                          label: Text(tr("deliver")),
                          onPressed: _handleDeliver,
                        ),
                      if (_showInvoiceBtn)
                        ElevatedButton.icon(
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: Text(tr("invoice")),
                          onPressed: _handleInvoice,
                        ),
                    ],
                  ),
                ),

                CollapsibleSection(
                  title: tr("order_info"),
                  initiallyExpanded: false,
                  children: [
                    _infoRow(tr("state"), _order.state),
                    _infoRow(tr("picking_policy"), _order.pickingPolicy),
                    _infoRow(tr("country"), _order.countryCode),
                    _infoRow(tr("currency_rate"), '${_order.currencyRate}'),
                    _infoRow(tr("price_includes_tax"), _order.companyPriceInclude),
                  ],
                ),
                CollapsibleSection(
                  title: tr("amounts_invoicing"),
                  children: [
                    _infoRow(tr("amount_untaxed"),
                        '${_order.amountUntaxed} ${tr("sar")}'),
                    _infoRow(tr("amount_tax"),
                        '${_order.amountTax} ${tr("sar")}'),
                    _infoRow(tr("total_amount"),
                        '${_order.amountTotal} ${tr("sar")}'),
                    _infoRow(tr("to_invoice"),
                        '${_order.amountToInvoice} ${tr("sar")}'),
                    _infoRow(tr("invoiced"),
                        '${_order.amountInvoiced} ${tr("sar")}'),
                    _infoRow(tr("paid"),
                        '${_order.amountPaid} ${tr("sar")}'),
                    _infoRow(tr("unpaid"),
                        '${_order.amountUnpaid} ${tr("sar")}'),
                    _infoRow(tr("invoice_status"), _order.invoiceStatus),
                    _infoRow(tr("to_invoice_lines"), '$_linesToInvoiceCount'),
                  ],
                ),
                CollapsibleSection(
                  title: tr("dates_delivery"),
                  children: [
                    _infoRow(tr("order_date"), _formatDate(_order.dateOrder)),
                    _infoRow(tr("validity_date"), _order.validityDate),
                    _infoRow(tr("expected_delivery"),
                        _formatDate(_order.expectedDate)),
                    _infoRow(tr("qty_to_deliver_sum"),
                        _qtyToDeliverSum.toStringAsFixed(2)),
                  ],
                ),
                CollapsibleSection(
                  title: tr("order_lines"),
                  initiallyExpanded: true,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 4)
                        ],
                      ),
                      child: OrderLinesTable(
                        order: _order,
                        orderLines: _order.orderLines,
                        amountUntaxed: _order.amountUntaxed,
                        amountTax: _order.amountTax,
                        grandTotal: _grandTotal,
                        memo: _order.id.toString(),
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 20),

                ActionButtonsSection(
                  customerId: _order.partnerId!,
                  customerName: _order.partnerName ?? '',
                  grandTotal: _grandTotal,
                  amountUnpaid: _order.amountUnpaid,
                  onReturnItems: _onReturnItems,
                  onPaymentSuccess: _reloadOrder,
                  memo: _order.id.toString(),
                  order: _order,
                  isFullyPaid: _isFullyPaid,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- helpers ---
  Widget _statusBadge(String text, Color color) => Chip(
    label: Text(text,
        style: const TextStyle(
            fontWeight: FontWeight.w600, fontSize: 11, color: Colors.white)),
    backgroundColor: color,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
    labelPadding: const EdgeInsets.symmetric(horizontal: 6),
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        SizedBox(
          width: 160,
          child: Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                  fontSize: 13)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis),
        ),
      ],
    ),
  );

  String _formatDate(String s) {
    if (s.isEmpty) return '-';
    try {
      return DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(s));
    } catch (_) {
      return s;
    }
  }

  // --- Confirmation only when quotation ---
  bool get _showConfirmBtn {
    final s = _order.state.toLowerCase();
    return s == 'draft' || s == 'sent' || s == 'quotation' || s == 'quote';
  }

  Future<void> _handleConfirm() async {
    final m = ScaffoldMessenger.of(context);
    try {
      m.showSnackBar(SnackBar(content: Text(tr("confirming_quotation"))));
      await SalesOrderService.confirmSalesOrderActionConfirm(
        _order.id,
        context,
      );
      m.showSnackBar(SnackBar(content: Text(tr("quotation_confirmed_emoji"))));
      await _reloadOrder();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('${tr("confirm_failed")}: $e')));
    }
  }

  bool get _isConfirmed {
    final s = _order.state.toLowerCase();
    return s == 'sale' || s == 'done';
  }
}
