// lib/HR/vanSales/SO/show/list/SalesOrderLinesOnlyScreen.dart
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

const _bg = Color(0xFFF3F4F6);
const _primary = AppGlobals.primaryColor;

/// ---------- input formatter: comma-friendly, max N fractional digits ----------
class DecimalCommaToDotFormatter extends TextInputFormatter {
  final int fractionDigits;
  DecimalCommaToDotFormatter({this.fractionDigits = 2});

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.replaceAll(',', '.');
    final buf = StringBuffer();
    bool seenDot = false;
    int fracCount = 0;

    for (int i = 0; i < raw.length; i++) {
      final ch = raw[i];
      final isDigit = ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
      if (isDigit) {
        if (seenDot) {
          if (fracCount < fractionDigits) {
            buf.write(ch);
            fracCount++;
          }
        } else {
          buf.write(ch);
        }
      } else if (ch == '.') {
        if (!seenDot) {
          buf.write('.');
          seenDot = true;
          fracCount = 0;
        }
      }
    }

    final out = buf.toString();
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

// ---------- helpers ----------
double _d(dynamic v) {
  if (v == null) return 0.0;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? 0.0;
  if (v is bool) return v ? 1.0 : 0.0;
  return 0.0;
}
double _parseDecimal(String s) => double.tryParse(s.replaceAll(',', '.')) ?? 0.0;
int _i(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  if (v is bool) return v ? 1 : 0;
  return 0;
}
String _s(dynamic v) => (v == null || v == false) ? '' : v.toString();
int? _m2oId(dynamic v) {
  if (v == null || v == false) return null;
  if (v is List && v.isNotEmpty) {
    final x = v.first;
    if (x is int) return x;
    if (x is num) return x.toInt();
    if (x is String) return int.tryParse(x);
  }
  return null;
}
String _m2oName(dynamic v) {
  if (v is List && v.length >= 2) return v[1]?.toString() ?? '';
  return '';
}

// ---------- DTO ----------
class _LineRow {
  final int id;
  final int orderId;
  final String orderName;
  final int productId;
  final int uomId;
  final String productNameOrLine;
  final String uom;
  final double qtySold;
  final double unitPrice;
  final double taxRate;

  const _LineRow({
    required this.id,
    required this.orderId,
    required this.orderName,
    required this.productId,
    required this.uomId,
    required this.productNameOrLine,
    required this.uom,
    required this.qtySold,
    required this.unitPrice,
    required this.taxRate,
  });
}

// ---------- selection model ----------
// class _SelectItem {
//   final int lineId;
//   final int orderId;
//   final String orderName;
//   final int productId;
//   final int uomId;
//   final String title;
//   final String uom;
//   final double maxQty;
//   final double unitPrice;
//   final double taxRate;
//   bool selected;
//   double qty;
//   final TextEditingController controller;
//   _SelectItem({
//     required this.lineId,
//     required this.orderId,
//     required this.orderName,
//     required this.productId,
//     required this.uomId,
//     required this.title,
//     required this.uom,
//     required this.maxQty,
//     required this.unitPrice,
//     required this.taxRate,
//   }) : controller = TextEditingController(text: '0');
// }
class _SelectItem {
  final int lineId;
  final int orderId;
  final String orderName;
  final int productId;
  final int uomId;
  final String title;
  final String uom;
  final double maxQty;
  final double unitPrice;
  final double taxRate;
  bool selected;
  double qty;
  final TextEditingController controller;

  _SelectItem({
    required this.lineId,
    required this.orderId,
    required this.orderName,
    required this.productId,
    required this.uomId,
    required this.title,
    required this.uom,
    required this.maxQty,
    required this.unitPrice,
    required this.taxRate,
    this.selected = false,
    this.qty = 0,
  }) : controller = TextEditingController(text: qty.toString());
}

// ---------- screen ----------
class SalesOrderLinesOnlyScreen extends StatefulWidget {
  /// filterType: 'order' | 'customer' | 'salesman'
  final String filterType;
  final int filterId;
  final Map<String, dynamic> visit;

  const SalesOrderLinesOnlyScreen({
    super.key,
    required this.filterType,
    required this.filterId,
    required this.visit,
  });

  @override
  State<SalesOrderLinesOnlyScreen> createState() => _SalesOrderLinesOnlyScreenState();
}

class _SalesOrderLinesOnlyScreenState extends State<SalesOrderLinesOnlyScreen> {
  late Future<List<_LineRow>> _future;
  final _searchCtl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _fetchLines();
  }

  List _buildDomain() {
    switch (widget.filterType) {
      case 'order':
        return [["order_id.id", "=", widget.filterId]];
      case 'customer':
        return [["order_id.partner_id.id", "=", widget.filterId]];
      case 'salesman':
      case 'user':
        return [["order_id.user_id.id", "=", widget.filterId]];
      default:
        return [["order_id.id", "=", widget.filterId]];
    }
  }

  Future<List<_LineRow>> _fetchLines() async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order.line",
        "domain": _buildDomain(),
        "sudo": 1,
        "fields": [
          "id","name","product_uom_qty","price_unit","price_subtotal","price_tax",
          "product_uom","product_id","order_id"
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

    final list = <_LineRow>[];
    for (final r in rows.whereType<Map<String, dynamic>>()) {
      final subtotal = _d(r['price_subtotal']);
      final tax = _d(r['price_tax']);
      final rate = subtotal > 0 ? (tax / subtotal) : 0.0;
      final productId = _m2oId(r['product_id']) ?? 0;
      final uomId = _m2oId(r['product_uom']) ?? 0;
      final orderId = _m2oId(r['order_id']) ?? 0;

      list.add(_LineRow(
        id: _i(r['id']),
        orderId: orderId,
        orderName: _m2oName(r['order_id']),
        productId: productId,
        uomId: uomId,
        productNameOrLine: _m2oName(r['product_id']).isNotEmpty ? _m2oName(r['product_id']) : _s(r['name']),
        uom: _m2oName(r['product_uom']),
        qtySold: _d(r['product_uom_qty']),
        unitPrice: _d(r['price_unit']),
        taxRate: rate,
      ));
    }

    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      return list.where((l) =>
      l.productNameOrLine.toLowerCase().contains(q) ||
          l.orderName.toLowerCase().contains(q)
      ).toList();
    }
    return list;
  }

  Future<void> _refresh() async {
    final fut = _fetchLines();           // start async work
    setState(() => _future = fut);       // sync state update only
    await fut;                           // await outside setState
  }

  Future<Map<int,int>> _fetchPartnersForOrders(Set<int> orderIds) async {
    if (orderIds.isEmpty) return {};
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": [["id","in", orderIds.toList()]],
        "sudo": 1,
        "fields": ["id","partner_id","name"],
        "file": "url"
      }
    };
    final res = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) return {};
    final decoded = jsonDecode(res.body);
    final rows = (decoded['result']?['response'] as List?) ?? const [];
    final map = <int,int>{};
    for (final r in rows.whereType<Map<String,dynamic>>()) {
      final oid = _i(r['id']);
      final pid = _m2oId(r['partner_id']) ?? 0;
      if (oid > 0 && pid > 0) map[oid] = pid;
    }
    return map;
  }

  Future<void> _submitReturnAccountMoves(List<_SelectItem> selected) async {
    final messenger = ScaffoldMessenger.of(context);
    if (selected.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Select at least one line')));
      return;
    }

    final byOrder = <int, List<_SelectItem>>{};
    for (final it in selected) {
      if (it.qty <= 0) continue;
      byOrder.putIfAbsent(it.orderId, () => []).add(it);
    }
    if (byOrder.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Select at least one line')));
      return;
    }

    final partnerMap = await _fetchPartnersForOrders(byOrder.keys.toSet());

    for (final entry in byOrder.entries) {
      final orderId = entry.key;
      final lines = entry.value;
      final partnerId = partnerMap[orderId] ?? 0;
      final invoiceOrigin = lines.first.orderName;

      if (partnerId <= 0) {
        messenger.showSnackBar(SnackBar(content: Text('Missing partner for order $invoiceOrigin')));
        continue;
      }

      final editedLines = lines.map((it) => {
        "product_id": it.productId,
        "quantity": it.qty,
        "price_unit": it.unitPrice,
        "product_uom_id": it.uomId,
        "name": it.title,
      }).toList();

      final payload = {
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "model": "account.move",
          "method": "create",
          "dict": [
            {
              "move_type": "out_refund",
              "partner_id": partnerId,
              "invoice_origin": invoiceOrigin,
              "invoice_date": DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now()),
              "invoice_line_ids": editedLines.map((item) => [
                0, 0,
                {
                  "product_id": item["product_id"],
                  "quantity": item["quantity"],
                  "price_unit": item["price_unit"],
                  "product_uom_id": item["product_uom_id"],
                  "name": item["name"],
                }
              ]).toList(),
            }
          ],
          "sudo": 1,
        }
      };

      try {
        final resp = await http.post(
          Uri.parse(AppGlobals.apiUrlCreateUpdate),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        );
        final data = jsonDecode(resp.body);

        if (resp.statusCode == 200 && data["result"]?["success"] == true) {
          messenger.showSnackBar(
            SnackBar(content: Text('✅ Credit Note Created (ID: ${data["result"]["id"]}) • $invoiceOrigin')),
          );
        } else {
          throw Exception(data["result"]?["message"] ?? "Unknown error");
        }
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('❌ Failed for $invoiceOrigin: $e')));
      }
    }
  }

  Future<void> _openSmartReturn(List<_LineRow> lines) async {
    final items = [
      for (final l in lines)
        _SelectItem(
          lineId: l.id,
          orderId: l.orderId,
          orderName: l.orderName,
          productId: l.productId,
          uomId: l.uomId,
          title: l.productNameOrLine,
          uom: l.uom,
          maxQty: l.qtySold,
          unitPrice: l.unitPrice,
          taxRate: l.taxRate,
        )
    ];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ReturnSheet(
        items: items,
        // IMPORTANT: return a Future but DO NOT make this 'async' (no await here).
        // Chain the work and refresh afterwards, outside of setState.
        onSubmit: (selected) {
          final f = _submitReturnAccountMoves(selected);
          // when the submit work completes, refresh the list
          f.whenComplete(() async {
            if (mounted) {
              await _refresh();
            }
          });
          return f; // still returns a Future<void>
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(
          tr('sales_orders_lines'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
        backgroundColor: _primary,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh)],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtl,
              decoration: InputDecoration(
                labelText: tr('search'),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (t) {
                _query = t;
                final fut = _fetchLines();     // async work first
                setState(() => _future = fut); // sync state update
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<List<_LineRow>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('${tr("error_with_colon")} ${snap.error}'));
                }
                final lines = snap.data ?? const <_LineRow>[];
                if (lines.isEmpty) {
                  return Center(child: Text(tr('no_matching_orders')));
                }

                return Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        itemCount: lines.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final l = lines[i];
                          return ListTile(
                            title: Text(
                              l.productNameOrLine,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${l.orderName}  •  ${l.qtySold.toStringAsFixed(2)} ${l.uom}  •  ${l.unitPrice.toStringAsFixed(2)} ${tr("sar")}',
                            ),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.reply_all_outlined),
                            label: Text(tr('return_items')),
                            onPressed: () => _openSmartReturn(lines),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- bottom sheet ----------------
class _ReturnSheet extends StatefulWidget {
  final List<_SelectItem> items;
  final Future<void> Function(List<_SelectItem> selected) onSubmit;
  const _ReturnSheet({required this.items, required this.onSubmit});

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  bool _selectAll = false;

  final _searchCtl = TextEditingController();
  String _q = '';

  double get _sumSubtotal {
    double s = 0;
    for (final it in widget.items) {
      if (!it.selected || it.qty <= 0) continue;
      s += it.qty * it.unitPrice;
    }
    return s;
  }

  double get _sumTax {
    double t = 0;
    for (final it in widget.items) {
      if (!it.selected || it.qty <= 0) continue;
      t += (it.qty * it.unitPrice) * it.taxRate;
    }
    return t;
  }

  @override
  Widget build(BuildContext context) {
    final total = _sumSubtotal + _sumTax;

    final visible = _q.isEmpty
        ? widget.items
        : widget.items.where((e) =>
    e.title.toLowerCase().contains(_q) ||
        e.orderName.toLowerCase().contains(_q) ||
        e.uom.toLowerCase().contains(_q)
    ).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 12, right: 12, top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: CheckboxListTile(
                  value: _selectAll,
                  onChanged: (v) {
                    final newVal = v ?? false;
                    for (final it in widget.items) {
                      it.selected = newVal;
                      if (newVal && it.qty <= 0) {
                        it.qty = 1.0;
                        it.controller.text = '1';
                      }
                      if (!newVal) {
                        it.qty = 0.0;
                        it.controller.text = '0';
                      }
                    }
                    setState(() => _selectAll = newVal);
                  },
                  title: Text(tr('select_all')),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              IconButton(
                tooltip: tr('fill_max'),
                onPressed: () {
                  for (final it in widget.items) {
                    if (it.selected) {
                      it.qty = it.maxQty;
                      it.controller.text = it.maxQty.toStringAsFixed(2);
                    }
                  }
                  setState(() {});
                },
                icon: const Icon(Icons.done_all),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              controller: _searchCtl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: tr('search'),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (t) => setState(() => _q = t.trim().toLowerCase()),
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: visible.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final it = visible[i];
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: it.selected,
                      onChanged: (v) {
                        it.selected = v ?? false;
                        if (it.selected && it.qty <= 0) {
                          it.qty = 1.0;
                          it.controller.text = '1';
                        }
                        if (!it.selected) {
                          it.qty = 0.0;
                          it.controller.text = '0';
                        }
                        setState(() {
                          _selectAll = widget.items.isNotEmpty && widget.items.every((e) => e.selected);
                        });
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            '${tr("sold")}: ${it.maxQty.toStringAsFixed(2)} ${it.uom} • ${tr("unit")}: ${it.unitPrice.toStringAsFixed(2)} ${tr("sar")}',
                            style: const TextStyle(color: Colors.black54, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 96,
                      child: Focus(
                        onFocusChange: (hasFocus) {
                          if (!hasFocus) {
                            final v = _parseDecimal(it.controller.text);
                            final clamped = v.clamp(0.0, it.maxQty).toDouble();
                            it.qty = clamped;
                            final fixed = it.qty.toStringAsFixed(2);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              it.controller.value = it.controller.value.copyWith(
                                text: fixed,
                                selection: TextSelection.collapsed(offset: fixed.length),
                              );
                              setState(() {});
                            });
                          }
                        },
                        child: TextField(
                          enabled: it.selected,
                          controller: it.controller,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [DecimalCommaToDotFormatter(fractionDigits: 2)],
                          decoration: InputDecoration(
                            labelText: tr('qty'),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          ),
                          onChanged: (val) {
                            var v = _parseDecimal(val);
                            if (v < 0) v = 0.0;
                            if (v > it.maxQty) v = it.maxQty;
                            it.qty = v;
                            setState(() {}); // state only
                          },
                          onEditingComplete: () {
                            final v = _parseDecimal(it.controller.text);
                            final clamped = v.clamp(0.0, it.maxQty).toDouble();
                            it.qty = clamped;
                            final fixed = it.qty.toStringAsFixed(2);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              it.controller.value = it.controller.value.copyWith(
                                text: fixed,
                                selection: TextSelection.collapsed(offset: fixed.length),
                              );
                              setState(() {});
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${tr("subtotal")}: ${_sumSubtotal.toStringAsFixed(2)} ${tr("mxn")}'),
                    Text('${tr("tax")}: ${_sumTax.toStringAsFixed(2)} ${tr("mxn")}'),
                    Text('${tr("total")}: ${total.toStringAsFixed(2)} ${tr("mxn")}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.reply_all_outlined),
                label: Text(tr('return')),
                onPressed: widget.items.any((e) => e.selected && e.qty > 0)
                    ? () {
                  final selected = widget.items.where((e) => e.selected && e.qty > 0).toList();

                  // Close the bottom sheet FIRST (sync), then run async after frame
                  Navigator.of(context).pop();

                  // Run submission AFTER pop, not inside setState or during frame build
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    // fire and forget; parent refresh is handled in onSubmit.whenComplete
                    widget.onSubmit(selected);
                  });
                }
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
