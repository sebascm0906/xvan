
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/CreateSalesOrderScreen.dart';

const _cardColor = Color(0xFFF9FAFB);
const _secondaryText = Color(0xFF6B7280);
const _primary = AppGlobals.primaryColor;

/// A screen that displays a list of sales orders, filterable by customer or salesman.
///
/// This widget is stateful and fetches sales order data from a remote server.
/// It allows users to view, search, and filter sales orders. It also provides
/// a way to create new sales orders.
class SalesOrderListScreenSafe extends StatefulWidget {
  /// Determines how to filter the sales orders.
  /// Can be 'customer' or 'salesman'.
  final String filterType;

  /// The ID of the customer or salesman to filter by.
  final int filterId;

  /// A map containing visit details, passed to the create sales order screen.
  final Map<String, dynamic> visit;

  /// Creates a [SalesOrderListScreenSafe] widget.
  const SalesOrderListScreenSafe({
    super.key,
    required this.filterType,
    required this.filterId,
    required this.visit,
  });

  @override
  State<SalesOrderListScreenSafe> createState() => _SalesOrderListScreenSafeState();
}

/// The state for [SalesOrderListScreenSafe].
///
/// Handles data fetching, state management, and UI rendering for the sales order list.
class _SalesOrderListScreenSafeState extends State<SalesOrderListScreenSafe> {
  /// A future that holds the list of sales orders.
  late Future<List<_OrderDTO>> _future;

  /// A number formatter for currency values.
  final _money = NumberFormat('#,##0.00', 'en_US');

  /// The available status options for filtering.
  final _statusOptions = const ['All', 'draft', 'sale', 'done', 'cancel'];

  /// The currently selected status filter.
  String _selectedStatus = 'All';

  /// A controller for the search input field.
  final _searchCtl = TextEditingController();

  /// The current search query.
  String _query = '';

  /// A set of order IDs that are currently expanded.
  final Set<int> _expanded = {};

  /// The complete list of sales orders fetched from the server.
  List<_OrderDTO> _all = [];

  /// The filtered list of sales orders to be displayed.
  List<_OrderDTO> _filtered = [];

  // ---------- SAFE PARSERS ----------
  /// Safely parses a dynamic value into a double.
  static double _d(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    if (v is bool) return v ? 1.0 : 0.0;
    return 0.0;
  }

  /// Safely parses a dynamic value into an integer.
  static int _i(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    if (v is bool) return v ? 1 : 0;
    return 0;
  }

  /// Safely parses a dynamic value into a string.
  static String _s(dynamic v) {
    if (v == null || v == false) return '';
    return v.toString();
  }

  /// Safely parses a dynamic value into a list of maps.
  static List<Map<String, dynamic>> _listOfMap(dynamic v) {
    if (v is List) return v.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  /// Safely extracts the name from a Many2one field.
  static String? _m2oName(dynamic v) {
    if (v == null || v == false) return null;
    if (v is List && v.length >= 2) {
      final n = v[1];
      if (n == null || n == false) return null;
      return n.toString();
    }
    return null;
  }

  // ---------- DATA ----------
  @override
  void initState() {
    super.initState();

    // prevent red-screens from killing build while you test
    ErrorWidget.builder = (details) {
      return Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFFCFCF)),
        ),
        child: Text('⚠ ${details.exception}',
            style: const TextStyle(color: Colors.red, fontSize: 12)),
      );
    };

    _future = _fetch();
  }

  /// Fetches sales orders from the remote server.
  Future<List<_OrderDTO>> _fetch() async {
    final key = widget.filterType == 'customer' ? 'partner_id.id' : 'salesman_id.id';
    final domain = [
      [key, '=', widget.filterId]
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
        "many": ["order_line"],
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
    final ordersRaw = rows.whereType<Map<String, dynamic>>().toList();

    // FULL SANITIZE -> DTOs (no bools leak through)
    final orders = <_OrderDTO>[];
    for (final o in ordersRaw) {
      final id = _i(o['id']);
      final partner = _m2oName(o['partner_id']) ?? '';
      final state = _s(o['state']);
      final total = _d(o['amount_total']);
      final date = _s(o['date_order']);

      final linesRaw = _listOfMap(o['order_line']);
      final lines = <_LineDTO>[];
      for (final l in linesRaw) {
        final name = _s(l['name']);
        final qty = _d(l['product_uom_qty']);
        final qtyInv = _d(l['qty_invoiced']);
        final finalQty = qty > 0 ? qty : qtyInv;
        final price = _d(l['price_unit']);
        final subRaw = _d(l['price_subtotal']);
        final subtotal = subRaw > 0 ? subRaw : finalQty * price;
        lines.add(_LineDTO(name: name, qty: finalQty, price: price, subtotal: subtotal));
      }

      orders.add(_OrderDTO(
        id: id,
        partnerName: partner,
        state: state,
        amountTotal: total,
        dateOrder: date,
        lines: lines,
      ));
    }

    _all = orders;
    _applyFilter();
    return orders;
  }

  /// Applies the current search query to filter the list of orders.
  void _applyFilter() {
    final q = _query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = List.of(_all);
      } else {
        _filtered = _all.where((o) {
          final c = (o.partnerName ?? '').toLowerCase();
          final pHit = o.lines.any((l) => l.name.toLowerCase().contains(q));
          return c.contains(q) || pHit;
        }).toList();
      }
    });
  }

  /// Refreshes the list of sales orders.
  Future<void> _refresh() async {
    setState(() => _future = _fetch());
    await _future;
  }

  // ---------- UI ----------
  /// Returns a color based on the order state.
  Color _stateColor(String s) {
    switch (s) {
      case 'draft':
        return Colors.orange;
      case 'sale':
        return Colors.blue;
      case 'done':
        return Colors.green;
      case 'cancel':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Returns a tag widget for the order state.
  Widget _tag(String state) {
    final c = _stateColor(state);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(state.toUpperCase(), style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }

  /// Formats a number as currency.
  String _fmtMoney(num v) => _money.format(v);

  /// Formats a number as a quantity.
  String _fmtQty(num v) => v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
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
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CreateSalesOrderScreen(visit: widget.visit),
          ));
        },
        icon: const Icon(Icons.add),
        label: Text(tr("new_order")),
      ),
      body: Column(
        children: [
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
                      _future = _fetch();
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
            child: FutureBuilder<List<_OrderDTO>>(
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
                    itemBuilder: (context, idx) {
                      final o = orders[idx];
                      final expanded = _expanded.contains(o.id);

                      return Card(
                        color: _cardColor,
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
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            leading: CircleAvatar(
                              radius: 22,
                              backgroundColor: _primary.withOpacity(0.1),
                              child: const Icon(Icons.receipt_long_outlined, color: _primary),
                            ),
                            title: Text(
                              '${tr("order")} #${o.id} • ${o.partnerName ?? ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _tag(o.state),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${tr("total")}: ${_money.format(o.amountTotal)} ${tr("sar")}',
                                          style: const TextStyle(color: _secondaryText),
                                        ),
                                      ),
                                      if (o.dateOrder.isNotEmpty)
                                        Text(
                                          '${tr("date")}: ${o.dateOrder}',
                                          style: const TextStyle(color: _secondaryText),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            children: [
                              const Divider(height: 1),
                              _LinesSanitized(order: o, money: (n) => _money.format(n)),
                              const SizedBox(height: 8),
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

/* ===================== DTOs (already sanitized) ===================== */

/// A Data Transfer Object for a sales order.
class _OrderDTO {
  /// The unique identifier of the order.
  final int id;

  /// The state of the order (e.g., 'draft', 'sale').
  final String state;

  /// The date of the order.
  final String dateOrder;

  /// The total amount of the order.
  final double amountTotal;

  /// The name of the partner (customer).
  final String? partnerName;

  /// The list of lines in the order.
  final List<_LineDTO> lines;

  /// Creates an [_OrderDTO].
  _OrderDTO({
    required this.id,
    required this.state,
    required this.dateOrder,
    required this.amountTotal,
    required this.partnerName,
    required this.lines,
  });
}

/// A Data Transfer Object for a sales order line.
class _LineDTO {
  /// The name of the product.
  final String name;

  /// The quantity of the product.
  final double qty;

  /// The unit price of the product.
  final double price;

  /// The subtotal for the line.
  final double subtotal;

  /// Creates a [_LineDTO].
  _LineDTO({
    required this.name,
    required this.qty,
    required this.price,
    required this.subtotal,
  });
}

/* ===================== Lines (uses sanitized DTO) ===================== */

/// A widget that displays the lines of a sales order.
class _LinesSanitized extends StatelessWidget {
  /// The order DTO.
  final _OrderDTO order;

  /// A function to format numbers as currency.
  final String Function(num) money;

  /// Creates a [_LinesSanitized] widget.
  const _LinesSanitized({required this.order, required this.money});

  /// Formats a number as a quantity string.
  String _q(num v) => v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    if (order.lines.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(tr("no_lines"), style: const TextStyle(color: _secondaryText)),
      );
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          const Expanded(flex: 4, child: Text('Product', style: TextStyle(fontWeight: FontWeight.w600))),
          // Expanded(flex: 2, child: Text(tr("qty"), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
          // Expanded(flex: 2, child: Text(tr("price"), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
          // Expanded(flex: 2, child: Text(tr("subtotal"), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );

    final itemsxxx = ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: order.lines.length,
      separatorBuilder: (_, __) => const Divider(height: 8, thickness: 0.5),
      itemBuilder: (context, i) {
        final l = order.lines[i];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              // Expanded(
              //   flex: 4,
              //   child: Text(l.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
              // ),
              // Expanded(flex: 2, child: Text(_q(l.qty), textAlign: TextAlign.end)),
              // Expanded(flex: 2, child: Text(money(l.price), textAlign: TextAlign.end)),
              // Expanded(flex: 2, child: Text(money(l.subtotal), textAlign: TextAlign.end)),
            ],
          ),
        );
      },
    );
    final itemsZero = const SizedBox.shrink();
    final items = ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: order.lines.length,
      separatorBuilder: (_, __) => const Divider(height: 8, thickness: 0.5),
      itemBuilder: (context, i) {
        return const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [Expanded(child: Text('•'))]),
        );
      },
    );



    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${tr("total")}: ${money(order.amountTotal)} ${tr("MXN")}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (order.dateOrder.isNotEmpty)
            Text('${tr("date")}: ${order.dateOrder}', style: const TextStyle(color: _secondaryText)),
        ],
      ),
    );

    return Column(children: [header, items, footer]);
  }
}
