import 'dart:async';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/supervisor/VisitPlanDetailsScreen.dart'; // for GlobalUser

class VisitPlansListScreen extends StatefulWidget {
  const VisitPlansListScreen({super.key});

  @override
  State<VisitPlansListScreen> createState() => _VisitPlansListScreenState();
}

class _VisitPlansListScreenState extends State<VisitPlansListScreen> {
  // Networking
  late final http.Client _client;

  // Data
  final List<dynamic> _plans = [];
  bool _initialLoading = true;

  // Paging
  final ScrollController _scroll = ScrollController();
  int _limit = 50;
  final List<int> _limitOptions = const [25, 50, 100, 200, 600];
  int _offset = 0;
  bool _hasMore = true;
  bool _loadingMore = false;

  // Search (server-side)
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _query = "";

  Uri get _url => Uri.parse(AppGlobals.baseUrlGetRecords18);

  @override
  void initState() {
    super.initState();
    _client = http.Client();

    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200 &&
          !_loadingMore &&
          _hasMore &&
          !_initialLoading) {
        _loadMore();
      }
    });

    _searchController.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        final q = _searchController.text.trim();
        if (_query != q) {
          _query = q;
          _fetch(reset: true);
        }
      });
    });

    _fetch(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _searchController.dispose();
    _client.close();
    super.dispose();
  }

  // Show only my plans (employee or actual employee)
  List<dynamic> _baseDomain() => [
    "|",
    ["employee_id", "=", GlobalUser.employeeId],
    ["employee_id_actual", "=", GlobalUser.employeeId],
  ];

  List<dynamic> _searchDomain(String q) {
    if (q.isEmpty) return [];
    // name / status text (state) / weekday_name
    return [
      "|", "|",
      ["name", "ilike", q],
      ["weekday_name", "ilike", q],
      ["state", "ilike", q],
    ];
  }

  Future<void> _fetch({bool reset = false}) async {
    if (!mounted) return;

    if (reset) {
      setState(() {
        _initialLoading = true;
        _plans.clear();
        _offset = 0;
        _hasMore = true;
      });
    }

    if (!_hasMore) return;
    _loadingMore = true;

    final fields = [
      "id",
      "name",
      "visit_date",
      "weekday_name",
      "employee_id",
      "employee_id_actual",
      "warehouse_id",
      "warehouse_id_actual",
      "orders_count",
      "orders_total",
      "payments_total",
      "top_items_text",
      "status_breakdown",
      "success_count",
      "success_rate",
      "summary",
      "summary_ar",
      "expected_distance_km",
      "is_in_allowed_date",
      "state",
      "write_date", // for possible future sorting/display
      "create_date",
    ];

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.plan",
        "fields": fields,
        "domain": [
          ..._baseDomain(),
          ..._searchDomain(_query),
        ],
        "sudo": 1,
        "limit": _limit,
        "offset": _offset,
        "order": "visit_date desc, id desc",
      },
    };

    try {
      final resp = await _client
          .post(
        _url,
        headers: {
          "Content-Type": "application/json",
          if (AppGlobals.includeApiKey) "apikey": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 25));

      final json = jsonDecode(resp.body);
      final ok = json["result"]?["status"] == 200;
      final list = (json["result"]?["response"] as List?) ?? [];

      if (!mounted) return;

      if (ok) {
        setState(() {
          _plans.addAll(list);
          _offset += list.length;
          _hasMore = list.length == _limit;
          _initialLoading = false;
        });
      } else {
        setState(() => _initialLoading = false);
        _snack(tr("failed_to_load_data"));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _initialLoading = false);
      _snack("${tr("network_error_try_again")}: $e");
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _loadMore() => _fetch(reset: false);
  Future<void> _refresh() async => _fetch(reset: true);

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _fmtDate(String? s) {
    if (s == null || s.isEmpty) return "-";
    try {
      final dt = DateTime.parse(s); // Odoo date "YYYY-MM-DD"
      return DateFormat.yMMMd('yyyy-MM-dd'/*AppGlobals.localeName*/).format(dt);
    } catch (_) {
      return s;
    }
  }

  String _fmtMoney(num? v) =>
      v == null ? "0" : NumberFormat.decimalPattern().format(v);

  Color _stateColor(String? state) {
    switch (state) {
      case 'done':
        return Colors.green;
      case 'confirmed':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Widget _stateChip(String? state) {
    final label = () {
      switch (state) {
        case 'done':
          return tr("completed");
        case 'confirmed':
          return tr("confirmed");
        case 'draft':
        default:
          return tr("draft");
      }
    }();
    final color = _stateColor(state);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }

  Widget _allowedBadge(bool allowed) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: allowed ? Colors.teal.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: allowed ? Colors.teal : Colors.orange),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(allowed ? Icons.check_circle : Icons.schedule, size: 14, color: allowed ? Colors.teal : Colors.orange),
          const SizedBox(width: 4),
          Text(
            allowed ? tr("allowed_today") : tr("out_of_window"),
            style: TextStyle(
              color: allowed ? Colors.teal[800] : Colors.orange[800],
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _planTile(dynamic p) {
    final String name = (p['name'] ?? '').toString();
    final String date = _fmtDate(p['visit_date']?.toString());
    final String weekday = (p['weekday_name'] ?? '').toString();
    final String? emp = (p['employee_id'] is List && p['employee_id'].length > 1) ? p['employee_id'][1] : null;
    final String? empActual = (p['employee_id_actual'] is List && p['employee_id_actual'].length > 1) ? p['employee_id_actual'][1] : null;

    final num? ordersTotal = (p['orders_total'] is num) ? p['orders_total'] : null;
    final num? paymentsTotal = (p['payments_total'] is num) ? p['payments_total'] : null;
    final int successCount = (p['success_count'] is int) ? p['success_count'] : (p['success_count'] ?? 0);
    final num successRate = (p['success_rate'] is num) ? p['success_rate'] : 0;
    final String? topItems = (p['top_items_text'] is String && (p['top_items_text'] as String).isNotEmpty)
        ? p['top_items_text'] as String
        : null;

    final String state = (p['state'] ?? 'draft').toString();
    final bool allowed = p['is_in_allowed_date'] == true;
    final double? distanceKm = (p['expected_distance_km'] is num) ? (p['expected_distance_km'] as num).toDouble() : null;

    // Summary localized
    final bool isAr = AppGlobals.getLocalePrefix(context).toLowerCase().contains("ar");
    final String summary = (isAr ? p['summary_ar'] : p['summary'])?.toString() ?? "";

    final subtitleLines = <Widget>[];

    subtitleLines.add(
      Text("$date  •  $weekday",
          style: const TextStyle(fontWeight: FontWeight.w600)),
    );

    if (emp != null || empActual != null) {
      subtitleLines.add(
        Text(
          [
            if (emp != null) "${tr("employee_with_colon")}$emp",
            if (empActual != null) "${tr("actual_employee_with_colon")}$empActual",
          ].join("  •  "),
        ),
      );
    }

    final kpiLine = <String>[];
    if (ordersTotal != null && ordersTotal > 0) kpiLine.add("${tr("orders_total_sar")}${_fmtMoney(ordersTotal)}");
    if (paymentsTotal != null && paymentsTotal > 0) kpiLine.add("${tr("payments_total_sar")}${_fmtMoney(paymentsTotal)}");
    if (successCount > 0) kpiLine.add("${tr("success_with_colon")}$successCount (${successRate.toStringAsFixed(1)}%)");
    if (kpiLine.isNotEmpty) {
      subtitleLines.add(Text(kpiLine.join("  •  ")));
    }

    if (topItems != null && topItems.isNotEmpty) {
      subtitleLines.add(Text("${tr("top_items_with_colon")}$topItems"));
    }

    if (distanceKm != null && distanceKm > 0) {
      subtitleLines.add(Text("${tr("expected_distance_km_with_colon")}${distanceKm.toStringAsFixed(1)}"));
    }

    if (summary.isNotEmpty) {
      subtitleLines.add(Text(summary, maxLines: 3, overflow: TextOverflow.ellipsis));
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Tooltip(
                message: name,
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _stateChip(state),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            ...subtitleLines,
            const SizedBox(height: 6),
            _allowedBadge(allowed),
          ],
        ),
        onTap: () {


          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VisitPlanDetailsScreen(
                planId: p['id'],
                initialPlan: p, // optional
              ),
            ),
          );
        },

      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final countText = !_initialLoading ? "${_plans.length}${_hasMore ? "+" : ""}" : "";

    return Scaffold(
      appBar: AppBar(
        title: Text(tr("visit_plans")),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh, tooltip: tr("refresh")),
        ],
      ),
      body: Column(
        children: [
          // Limit + Count
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 12, right: 12),
            child: Row(
              children: [
                Text(tr("show_n_records")),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: _limit,
                  onChanged: (v) {
                    if (v == null || v == _limit) return;
                    setState(() => _limit = v);
                    _fetch(reset: true);
                  },
                  items: _limitOptions
                      .map((n) => DropdownMenuItem<int>(value: n, child: Text(n.toString())))
                      .toList(),
                ),
                const Spacer(),
                if (countText.isNotEmpty) Text(countText),
              ],
            ),
          ),

          // Search
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: tr("search_hint"),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),

          // List
          Expanded(
            child: _initialLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
              onRefresh: _refresh,
              child: _plans.isEmpty
                  ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Center(child: Text(tr("no_data"))),
                ],
              )
                  : ListView.builder(
                controller: _scroll,
                itemCount: _plans.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _plans.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _planTile(_plans[i]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
