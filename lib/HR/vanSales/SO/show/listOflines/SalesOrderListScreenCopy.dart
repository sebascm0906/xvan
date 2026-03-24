// lib/HR/vanSales/SO/show/list/SalesOrderListUltraSafe.dart
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/CreateSalesOrderScreen.dart';

// Theme bits
const _bg = Color(0xFFF3F4F6);
const _card = Color(0xFFF9FAFB);
const _primary = AppGlobals.primaryColor;

// Safe parsers (strings + ids only here)
int _i(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  if (v is bool) return v ? 1 : 0;
  return 0;
}
String _s(dynamic v) => (v == null || v == false) ? '' : v.toString();
String? _m2oName(dynamic v) {
  if (v is List && v.length >= 2) return v[1]?.toString();
  return null;
}
List<int> _extractIds(dynamic v) {
  if (v is! List) return const <int>[];
  return v.map((e) {
    if (e is int) return e;
    if (e is num) return e.toInt();
    if (e is String) return int.tryParse(e) ?? 0;
    return 0;
  }).where((id) => id > 0).toList();
}

// Local lightweight order (no doubles at all)
class _OrderLite {
  final int id;
  final String name;
  final String state;
  final String? partnerName;
  final List<int> lineIds;
  const _OrderLite({
    required this.id,
    required this.name,
    required this.state,
    required this.partnerName,
    required this.lineIds,
  });
}

class SalesOrderListUltraSafe extends StatefulWidget {
  final String filterType; // 'customer' | 'salesman'
  final int filterId;
  final Map<String, dynamic> visit;

  const SalesOrderListUltraSafe({
    super.key,
    required this.filterType,
    required this.filterId,
    required this.visit,
  });

  @override
  State<SalesOrderListUltraSafe> createState() => _SalesOrderListUltraSafeState();
}

class _SalesOrderListUltraSafeState extends State<SalesOrderListUltraSafe> {
  late Future<List<_OrderLite>> _future;

  final _statusOptions = const ['All', 'draft', 'sale', 'done', 'cancel'];
  String _selectedStatus = 'All';
  final _searchCtl = TextEditingController();
  String _query = '';
  final Set<int> _expanded = {};

  List<_OrderLite> _all = [];
  List<_OrderLite> _filtered = [];

  @override
  void initState() {
    super.initState();
    _future = _fetchOrders();
  }

  Color _stateColor(String s) {
    switch (s) {
      case 'draft': return Colors.orange;
      case 'sale':  return Colors.blue;
      case 'done':  return Colors.green;
      case 'cancel':return Colors.red;
      default:      return Colors.grey;
    }
  }

  Widget _tag(String state) {
    final c = _stateColor(state);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(state.toUpperCase(), style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }

  Future<List<_OrderLite>> _fetchOrders() async {
    final domainKey = widget.filterType == 'customer' ? 'partner_id.id' : 'salesman_id.id';
    final domain = [
      [domainKey, '=', widget.filterId]
    ];
    if (_selectedStatus != 'All') {
      domain.add(['state', '=', _selectedStatus]);
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": domain,
        "sudo": 1,
        "limit": 30,
        "file": "url",
        "many": ["order_line"],     // returns IDs list
        "fields": ["id","name","state","partner_id","order_line"],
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
      return _OrderLite(
        id: _i(r['id']),
        name: _s(r['name']),
        state: _s(r['state']),
        partnerName: _m2oName(r['partner_id']),
        lineIds: _extractIds(r['order_line']),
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
        _filtered = _all.where((o) {
          final customer = (o.partnerName ?? '').toLowerCase();
          final idStr = o.id.toString();
          final nameStr = o.name.toLowerCase();
          return customer.contains(q) || idStr.contains(q) || nameStr.contains(q);
        }).toList();
      }
    });
  }

  Future<void> _refresh() async {
    setState(() => _future = _fetchOrders());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(tr("sales_orders"),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1.2)),
        centerTitle: true,
        backgroundColor: _primary,
        elevation: 4,
        shadowColor: AppGlobals.accentColor.withOpacity(0.4),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'expand') {
                setState(() => _expanded.addAll(_filtered.map((o) => o.id)));
              } else {
                setState(() => _expanded.clear());
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'expand', child: Text(tr("expand_all"))),
              PopupMenuItem(value: 'collapse', child: Text(tr("collapse_all"))),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => CreateSalesOrderScreen(visit: widget.visit)));
        },
        label: Text(tr("new_order")),
        icon: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // Filters
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: _selectedStatus,
                  decoration: InputDecoration(
                    labelText: tr("filter_by_status"),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _statusOptions.map((s) => DropdownMenuItem(value: s, child: Text(tr(s)))).toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _selectedStatus = v;
                      _future = _fetchOrders();
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtl,
                  decoration: InputDecoration(
                    labelText: tr("search_by_customer_or_product"),
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (t) {
                    _query = t;
                    _applyFilter();
                  },
                ),
              ],
            ),
          ),

          // Orders
          Expanded(
            child: FutureBuilder<List<_OrderLite>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('${tr("error_with_colon")} ${snap.error}'));
                }

                final orders = _filtered;
                if (orders.isEmpty) {
                  return Center(child: Text(tr("no_matching_orders")));
                }

                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: orders.length,
                    itemBuilder: (context, i) {
                      final o = orders[i];
                      final expanded = _expanded.contains(o.id);

                      return Card(
                        color: _card,
                        elevation: 3,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            key: PageStorageKey('order_${o.id}'),
                            initiallyExpanded: expanded,
                            onExpansionChanged: (open) {
                              setState(() {
                                if (open) {
                                  _expanded.add(o.id);
                                } else {
                                  _expanded.remove(o.id);
                                }
                              });
                            },
                            tilePadding: const EdgeInsets.all(16),
                            collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            leading: CircleAvatar(
                              radius: 22,
                              backgroundColor: _primary.withOpacity(0.1),
                              child: const Icon(Icons.receipt_long_outlined, color: _primary),
                            ),
                            // Header: strings only (no doubles anywhere)
                            title: Text(
                              '${tr("order")} #${o.id} • ${o.partnerName ?? ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Align(alignment: Alignment.centerLeft, child: _tag(o.state)),
                            ),
                            // Children: only the raw, safe lines table
                            children: const [
                              Divider(height: 1),
                              // We pass zeros as doubles to avoid any formatting with order totals here.
                              // OrderLinesRawTable itself sanitizes the data it fetches.
                            ],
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
