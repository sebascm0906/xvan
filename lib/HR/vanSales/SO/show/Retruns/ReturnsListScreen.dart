// lib/HR/vanSales/Returns/ReturnsListScreen.dart
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/Retruns/ReturnDetailsScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/listOflines/SalesOrderLinesOnlyScreen.dart';

const _bg = Color(0xFFF3F4F6);
const _card = Color(0xFFF9FAFB);
const _primary = AppGlobals.primaryColor;

int _i(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  if (v is bool) return v ? 1 : 0;
  return 0;
}

double _d(dynamic v) {
  if (v == null) return 0.0;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? 0.0;
  return 0.0;
}

String _s(dynamic v) => (v == null || v == false) ? '' : v.toString();
String? _m2oName(dynamic v) => (v is List && v.length >= 2) ? v[1]?.toString() : null;

class _ReturnLite {
  final int id;
  final String name;
  final String state;          // draft, posted, cancel
  final String paymentState;   // not_paid, paid, partial, etc.
  final String? partnerName;
  final String currency;
  final String date;           // keep as string to avoid tz headaches
  final double amountTotal;
  final String? origin;

  const _ReturnLite({
    required this.id,
    required this.name,
    required this.state,
    required this.paymentState,
    required this.partnerName,
    required this.currency,
    required this.date,
    required this.amountTotal,
    required this.origin,
  });
}

class ReturnsListScreen extends StatefulWidget {
  /// Either pass [customerId], or pass [visit] containing ["customer_id"] = [id, name]
  final int? customerId; // <-- now optional
  final Map<String, dynamic>? visit; // <-- optional; if present, we use visit["customer_id"][0]

  const ReturnsListScreen({
    super.key,
    this.customerId,
    this.visit,
  });

  @override
  State<ReturnsListScreen> createState() => _ReturnsListScreenState();
}

class _ReturnsListScreenState extends State<ReturnsListScreen> {
  late Future<List<_ReturnLite>> _future;
  final _searchCtl = TextEditingController();
  String _query = '';
  List<_ReturnLite> _all = [];
  List<_ReturnLite> _filtered = [];

  int get _resolvedCustomerId {
    // Prefer visit -> customer_id
    final v = widget.visit;
    if (v != null) {
      final cid = v["customer_id"];
      if (cid is List && cid.isNotEmpty) {
        final id = _i(cid[0]);
        if (id > 0) return id;
      }
    }
    // Fallback to explicit customerId
    return _i(widget.customerId);
  }

  bool get _canCreateNew => _resolvedCustomerId > 0 && widget.visit != null;

  @override
  void initState() {
    super.initState();
    _future = _fetchReturns();
  }

  Future<List<_ReturnLite>> _fetchReturns() async {
    final customerId = _resolvedCustomerId;
    if (customerId <= 0) {
      _all = [];
      _applyFilter();
      return [];
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.move",
        "sudo": 1,
        "limit": 50,
        "domain": [
          ["move_type", "=", "out_refund"],
          ["partner_id.id", "=", customerId],
        ],
        "fields": [
          "id",
          "name",
          "state",
          "payment_state",
          "partner_id",
          "currency_id",
          "invoice_date",
          "amount_total",
          "invoice_origin"
        ],
      }
    };

    final res = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }

    final decoded = jsonDecode(res.body);
    final rows = (decoded['result']?['response'] as List?) ?? const [];

    final list = rows.whereType<Map<String, dynamic>>().map((r) {
      return _ReturnLite(
        id: _i(r['id']),
        name: _s(r['name']),
        state: _s(r['state']),
        paymentState: _s(r['payment_state']),
        partnerName: _m2oName(r['partner_id']),
        currency:  _m2oName(r['currency_id']) ?? '',
        date: _s(r['invoice_date']),
        amountTotal: _d(r['amount_total']),
        origin: _s(r['invoice_origin']).isEmpty ? null : _s(r['invoice_origin']),
      );
    }).toList();

    _all = list;
    _applyFilter();
    return list;
  }

  void _applyFilter() {
    final q = _query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = List.of(_all);
      } else {
        _filtered = _all.where((x) {
          final name = x.name.toLowerCase();
          final idStr = x.id.toString();
          final partner = (x.partnerName ?? '').toLowerCase();
          final origin = (x.origin ?? '').toLowerCase();
          return name.contains(q) || idStr.contains(q) || partner.contains(q) || origin.contains(q);
        }).toList();
      }
    });
  }

  Future<void> _refresh() async {
    setState(() => _future = _fetchReturns());
    await _future;
  }

  Color _stateColor(String s) {
    switch (s) {
      case 'draft': return Colors.orange;
      case 'posted': return Colors.blue;
      case 'cancel': return Colors.red;
      default: return Colors.grey;
    }
  }

  Color _payColor(String s) {
    switch (s) {
      case 'paid': return Colors.green;
      case 'partial': return Colors.blue;
      case 'in_payment': return Colors.indigo;
      case 'not_paid': return Colors.orange;
      default: return Colors.grey;
    }
  }

  Widget _chip(String text, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
    child: Text(text.toUpperCase(), style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
  );

  void _openAddNew() {
    // Requires a visit with customer_id to fill both filterId and visit param
    final v = widget.visit!;
    final filterId = _i((v["customer_id"] is List && v["customer_id"].isNotEmpty) ? v["customer_id"][0] : null);
    if (filterId <= 0) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SalesOrderLinesOnlyScreen(
          filterType: 'customer',
          filterId: filterId,
          visit: v,
        ),
      ),
    ).then((_) {
      // After returning, refresh list
      _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = _canCreateNew;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(tr("returns")),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
        onPressed: _openAddNew,
        icon: const Icon(Icons.add),
        label: Text(tr("add_new")),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
      )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchCtl,
              decoration: InputDecoration(
                labelText: tr("search"),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (t) {
                _query = t;
                _applyFilter();
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<List<_ReturnLite>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('${tr("error_with_colon")} ${snap.error}'));
                }

                final items = _filtered;
                if (items.isEmpty) {
                  return Center(child: Text(tr("no_data")));
                }

                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final r = items[i];
                      return Card(
                        color: _card,
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          onTap: () {
                            final header = ReturnHeader(
                              id: r.id,
                              name: r.name.isEmpty ? '#${r.id}' : r.name,
                              partnerName: r.partnerName ?? '',
                              date: r.date,
                              amountTotal: r.amountTotal,
                              currency: r.currency,
                              state: r.state,
                              paymentState: r.paymentState.isEmpty ? 'not_paid' : r.paymentState,
                              origin: r.origin ?? '',
                            );
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReturnDetailsScreen(moveId: r.id, header: header),
                              ),
                            );
                          },
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: CircleAvatar(
                            backgroundColor: _primary.withOpacity(0.1),
                            child: const Icon(Icons.undo, color: _primary),
                          ),
                          title: Text(
                            '${tr("credit_note")} • ${r.name.isEmpty ? "#${r.id}" : r.name}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (r.partnerName?.isNotEmpty == true)
                                  Text('${tr("customer")}: ${r.partnerName!}',
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                if (r.origin != null)
                                  Text('${tr("origin")}: ${r.origin}',
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          _chip(r.state, _stateColor(r.state)),
                                          _chip(
                                            r.paymentState.isEmpty ? 'not_paid' : r.paymentState,
                                            _payColor(r.paymentState),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (r.date.isNotEmpty)
                                      Text(
                                        r.date,
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                        textAlign: TextAlign.right,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          trailing: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 72),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  r.amountTotal.toStringAsFixed(r.amountTotal % 1 == 0 ? 0 : 2),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                // Text(r.currency, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
