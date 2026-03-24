import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

/// Ultra-safe lines table: fetch -> sanitize -> render
class OrderLinesRawTable extends StatefulWidget {
  final int orderId;               // required
  final double amountUntaxed;      // show summary
  final double amountTax;
  final double grandTotal;

  const OrderLinesRawTable({
    super.key,
    required this.orderId,
    required this.amountUntaxed,
    required this.amountTax,
    required this.grandTotal,
  });

  @override
  State<OrderLinesRawTable> createState() => _OrderLinesRawTableState();
}

class _OrderLinesRawTableState extends State<OrderLinesRawTable> {
  late Future<List<Map<String, dynamic>>> _future;

  // ---- safe coercion helpers ----
  double _d(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    if (v is bool) return v ? 1.0 : 0.0;
    return 0.0;
  }
  String _s(dynamic v) => (v == null || v == false) ? '' : v.toString();

  @override
  void initState() {
    super.initState();
    _future = _fetchLinesByOrderId(widget.orderId);
  }

  Future<List<Map<String, dynamic>>> _fetchLinesByOrderId(int orderId) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order.line",
        "domain": [
          ["order_id.id", "=", orderId]   // <<< FIXED: use .id on the M2O
        ],
        "sudo": 1,
        "fields": [
          "id","name","product_uom_qty","price_unit","discount",
          "price_subtotal","price_tax","price_total"
        ],
        "file": "url"
      }
    };

    final res = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');

    final decoded = jsonDecode(res.body);
    final rows = (decoded['result']?['response'] as List?) ?? const [];
    return rows.whereType<Map<String, dynamic>>().toList();
  }

  @override
  Widget build(BuildContext context) {
    const cellStyle = TextStyle(color: Colors.black87);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Error: ${snap.error}', style: const TextStyle(color: Colors.red)),
          );
        }

        final lines = snap.data ?? const <Map<String, dynamic>>[];
        if (lines.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No lines'),
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 42,
                headingRowColor: WidgetStateProperty.all(const Color(0xFFE3E8F0)),
                dataRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                columns: const [
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Qty')),
                  DataColumn(label: Text('Original')),
                  DataColumn(label: Text('Discount %')),
                  DataColumn(label: Text('Unit (After)')),
                  DataColumn(label: Text('Subtotal')),
                  DataColumn(label: Text('VAT')),
                  DataColumn(label: Text('Total (Incl. VAT)')),
                ],
                rows: List<DataRow>.generate(lines.length, (i) {
                  final l = lines[i];
                  final name = _s(l['name']);
                  final qty = _d(l['product_uom_qty']);
                  final unitOriginal = _d(l['price_unit']);
                  final discPct = _d(l['discount']);
                  final unitAfter = unitOriginal * (1 - discPct / 100.0);
                  final subtotal = _d(l['price_subtotal']);
                  final vat = _d(l['price_tax']);
                  final total = _d(l['price_total']);

                  return DataRow(cells: [
                    DataCell(SizedBox(
                      width: 220,
                      child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: cellStyle),
                    )),
                    DataCell(Text(qty.toStringAsFixed(2), style: cellStyle)),
                    DataCell(Text(unitOriginal.toStringAsFixed(2), style: cellStyle)),
                    DataCell(Text(
                      discPct.toStringAsFixed(discPct % 1 == 0 ? 0 : 2),
                      style: cellStyle,
                    )),
                    DataCell(Text(unitAfter.toStringAsFixed(2), style: cellStyle)),
                    DataCell(Text(subtotal.toStringAsFixed(2), style: cellStyle)),
                    DataCell(Text(vat.toStringAsFixed(2), style: cellStyle)),
                    DataCell(Text('${total.toStringAsFixed(2)} MXN', style: cellStyle)),
                  ]);
                }),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Subtotal (excl. VAT): ${widget.amountUntaxed.toStringAsFixed(2)} MXN'),
                    Text('VAT: ${widget.amountTax.toStringAsFixed(2)} MXN'),
                    Text(
                      'Total (incl. VAT): ${widget.grandTotal.toStringAsFixed(2)} MXN',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppGlobals.primaryColor,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
