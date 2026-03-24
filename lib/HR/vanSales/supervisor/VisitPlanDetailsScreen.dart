import 'dart:async';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/CustomerDetailScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderListScreen.dart';

class VisitPlanDetailsScreen extends StatefulWidget {
  final int planId;
  final Map<String, dynamic>? initialPlan; // optional to avoid refetch flash

  const VisitPlanDetailsScreen({super.key, required this.planId, this.initialPlan});

  @override
  State<VisitPlanDetailsScreen> createState() => _VisitPlanDetailsScreenState();
}

class _VisitPlanDetailsScreenState extends State<VisitPlanDetailsScreen> {
  // Networking
  late final http.Client _client;
  Uri get _url => Uri.parse(AppGlobals.baseUrlGetRecords18);

  // Plan
  Map<String, dynamic>? _plan;
  bool _planLoading = true;

  // Lines data
  final List<dynamic> _lines = [];
  bool _initialLoading = true;

  // Paging
  final ScrollController _scroll = ScrollController();
  final int _limit = 50;
  int _offset = 0;
  bool _hasMore = true;
  bool _loadingMore = false;

  // Search
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _query = "";

  @override
  void initState() {
    super.initState();
    _client = http.Client();

    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200 &&
          !_loadingMore && _hasMore && !_initialLoading) {
        _loadMore();
      }
    });

    _searchController.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        final q = _searchController.text.trim();
        if (_query != q) {
          _query = q;
          _fetchLines(reset: true);
        }
      });
    });

    _plan = widget.initialPlan;
    _fetchPlan();
    _fetchLines(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _searchController.dispose();
    _client.close();
    super.dispose();
  }

  Map<String, String> _headers() => {
    "Content-Type": "application/json",
    if (AppGlobals.includeApiKey) "apikey": AppGlobals.apiKey,
  };

  Future<void> _fetchPlan() async {
    setState(() => _planLoading = true);
    try {
      final body = {
        "jsonrpc": "2.0",
        "params": {
          "model": "salesperson.visit.plan",
          "fields": [
            "id",
            "name",
            "visit_date",
            "weekday_name",
            "employee_id",
            "employee_id_actual",
            "orders_total",
            "payments_total",
            "success_count",
            "success_rate",
            "top_items_text",
            "expected_distance_km",
            "is_in_allowed_date",
            "state",
            "summary",
            "summary_ar"
          ],
          "domain": [
            ["id", "=", widget.planId]
          ],
          "sudo": 1,
          "limit": 1
        }
      };

      final r = await _client
          .post(_url, headers: _headers(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));

      final j = jsonDecode(r.body);
      final ok = j["result"]?["status"] == 200;
      if (!ok) throw "RPC error";

      final list = (j["result"]["response"] as List?) ?? [];
      if (list.isNotEmpty) _plan = Map<String, dynamic>.from(list.first);
    } catch (_) {
      // keep whatever initialPlan we had; just don’t crash
    } finally {
      if (mounted) setState(() => _planLoading = false);
    }
  }

  List<dynamic> _searchDomain(String q) {
    if (q.isEmpty) return [];
    // search by customer name / group / state
    return [
      "|", "|",
      ["customer_name", "ilike", q],
      ["customer_group_name", "ilike", q],
      ["state", "ilike", q],
    ];
  }

  Future<void> _fetchLines({bool reset = false}) async {
    if (reset) {
      setState(() {
        _initialLoading = true;
        _lines.clear();
        _offset = 0;
        _hasMore = true;
      });
    }
    if (!_hasMore) return;
    _loadingMore = true;

    final fields = [
      "id",
      "visit_plan_id",
      "customer_id",
      "customer_name",
      "customer_group_name",
      "customer_kyc_complete",
      "customer_kyc_missing_fields",
      "customer_approved_by_coach",
      "sale_order_count",
      "payment_count",
      "is_success",
      "state",
      "actual_start_time",
      "actual_end_time",
      "google_maps_url",
      "google_maps_url_combined",
      "image_count",
      "allow_from_date",
      "allow_to_date",
      "is_in_allowed_date",
      "source_zone_id",
      "warehouse_id_actual",
      "employee_id_actual",
      "visit_date",
      "write_date",
      "create_date",
    ];

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.line",
        "fields": fields,
        "domain": [
          ["visit_plan_id", "=", widget.planId],
          ..._searchDomain(_query),
        ],
        "sudo": 1,
        "limit": _limit,
        "offset": _offset,
        "order": "state asc, id asc",
      },
    };

    try {
      final r = await _client
          .post(_url, headers: _headers(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
      final j = jsonDecode(r.body);
      final ok = j["result"]?["status"] == 200;
      final list = (j["result"]?["response"] as List?) ?? [];

      if (!mounted) return;

      if (ok) {
        setState(() {
          _lines.addAll(list);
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

  Future<void> _refreshAll() async {
    await _fetchPlan();
    await _fetchLines(reset: true);
  }

  Future<void> _loadMore() => _fetchLines(reset: false);

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  String _fmtDate(String? s) {
    if (s == null || s.isEmpty) return "-";
    try {
      final dt = DateTime.parse(s);
      // return DateFormat.yMMMd(AppGlobals.localeName).format(dt);
      return DateFormat.yMMMd('yyyy-MM-dd'/*AppGlobals.localeName*/).format(dt);

    } catch (_) {
      return s;
    }
  }

  String _fmtTime(String? s) {
    if (s == null || s.isEmpty) return "";
    try {
      final dt = DateTime.parse(s).toLocal();
      return DateFormat.Hm().format(dt);
    } catch (_) {
      return s;
    }
  }

  Color _stateColor(String? state) {
    switch (state) {
      case 'completed':
        return Colors.green;
      case 'in_progress':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  Widget _stateChip(String? state) {
    final label = () {
      switch (state) {
        case 'completed':
          return tr("completed");
        case 'in_progress':
          return tr("in_progress");
        case 'pending':
        default:
          return tr("pending");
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

  Widget _kycBadge(bool complete, bool approved, String missing) {
    final color = complete ? Colors.green : Colors.orange;
    final text = complete
        ? tr("kyc_ok")
        : (missing.isNotEmpty ? "${tr("kyc_missing_with_colon")}$missing" : tr("kyc_missing"));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(complete ? Icons.verified : Icons.warning_amber_rounded, size: 14, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color.shade800, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Icon(
            approved ? Icons.check_circle : Icons.pending,
            size: 14,
            color: approved ? Colors.green : Colors.orange,
          ),
        ],
      ),
    );
  }

  Widget _headerCard() {
    final p = _plan;
    if (p == null) return const SizedBox.shrink();

    final name = (p['name'] ?? '').toString();
    final date = _fmtDate(p['visit_date']?.toString());
    final weekday = (p['weekday_name'] ?? '').toString();
    final state = (p['state'] ?? 'draft').toString();
    final bool allowed = p['is_in_allowed_date'] == true;

    String emp([dynamic v]) => (v is List && v.length > 1) ? v[1].toString() : "-";
    final empPlanned = emp(p['employee_id']);
    final empActual = emp(p['employee_id_actual']);

    final isAr = AppGlobals.getLocalePrefix(context).toLowerCase().contains("ar");
    final summary = (isAr ? p['summary_ar'] : p['summary'])?.toString() ?? "";

    final orders = p['orders_total'];
    final payments = p['payments_total'];
    final successCount = p['success_count'];
    final successRate = p['success_rate'];

    final distanceKm = (p['expected_distance_km'] is num)
        ? (p['expected_distance_km'] as num).toDouble()
        : null;

    final kpi = <String>[];
    if (orders is num && orders > 0) {
      kpi.add("${tr("orders_total_sar")}${NumberFormat.decimalPattern().format(orders)}");
    }
    if (payments is num && payments > 0) {
      kpi.add("${tr("payments_total_sar")}${NumberFormat.decimalPattern().format(payments)}");
    }
    if (successCount is int && successCount > 0) {
      final sr = (successRate is num) ? successRate.toStringAsFixed(1) : "-";
      kpi.add("${tr("success_with_colon")}$successCount ($sr%)");
    }
    if (distanceKm != null && distanceKm > 0) {
      kpi.add("${tr("expected_distance_km_with_colon")}${distanceKm.toStringAsFixed(1)}");
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Tooltip(
                  message: name,
                  child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              _stateChip(state),
            ],
          ),
          const SizedBox(height: 8),
          Row(children: [
            Text("$date • $weekday", style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            _allowedBadge(allowed),
          ]),
          const SizedBox(height: 6),
          Text("${tr("employee_with_colon")}$empPlanned  •  ${tr("actual_employee_with_colon")}$empActual"),
          if (kpi.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(kpi.join("  •  ")),
          ],
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(summary),
          ],
        ]),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _lineTile(dynamic l) {
    final String custName = (l['customer_name'] ?? '').toString();
    final String group = (l['customer_group_name'] ?? '').toString();
    final bool kyc = l['customer_kyc_complete'] == true;
    final bool approved = l['customer_approved_by_coach'] == true;
    final String missing = (l['customer_kyc_missing_fields'] ?? '').toString().trim();

    final String state = (l['state'] ?? 'pending').toString();
    final int soCount = (l['sale_order_count'] is int) ? l['sale_order_count'] : 0;
    final int payCount = (l['payment_count'] is int) ? l['payment_count'] : 0;
    final int imgCount = (l['image_count'] is int) ? l['image_count'] : 0;

    final String start = _fmtTime(l['actual_start_time']?.toString());
    final String end   = _fmtTime(l['actual_end_time']?.toString());
    final bool allowed = l['is_in_allowed_date'] == true;
    final String mapsUrl = (l['google_maps_url'] ?? '').toString();
    final int? customerId = (l['customer_id'] is List && l['customer_id'].isNotEmpty) ? l['customer_id'][0] as int : null;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: InkWell(
        onTap: () {
          // Open customer sales (or your line details screen when ready)
          if (customerId != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SalesOrderListScreen(
                  filterType: 'customer',
                  filterId: customerId,
                ),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Tooltip(
                      message: custName,
                      child: Text(
                        custName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _stateChip(state),
                ],
              ),

              const SizedBox(height: 8),

              // KYC badge + (optional) long missing text
              _kycBadge(kyc, approved, ""), // keep badge short
              if (!kyc && missing.isNotEmpty) ...[
                const SizedBox(height: 6),
                Tooltip(
                  message: missing,
                  child: Text(
                    missing,
                    maxLines: 4,                          // clamp to avoid overflow
                    overflow: TextOverflow.ellipsis,
                    softWrap: true,
                    style: const TextStyle(height: 1.25),
                  ),
                ),
              ],

              const SizedBox(height: 8),

              // Compact info lines
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  if (group.isNotEmpty) Text("${tr("group_with_colon")} $group"),
                  Text("${tr("orders_with_colon")}$soCount"),
                  Text("${tr("payments_with_colon")}$payCount"),
                  if (imgCount > 0) Text("${tr("images_with_colon")}$imgCount"),
                ],
              ),

              if (start.isNotEmpty || end.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text("${tr("time_with_colon")}$start - $end"),
              ],

              const SizedBox(height: 8),

              // Bottom action row (no overflow)
              Row(
                children: [
                  _allowedBadge(allowed),
                  const Spacer(),
                  IconButton(
                    tooltip: tr("open_map"),
                    icon: const Icon(Icons.map),
                    onPressed: mapsUrl.isEmpty ? null : () => _openUrl(mapsUrl),
                  ),
                  IconButton(
                    tooltip: tr("open_customer"),
                    icon: const Icon(Icons.person),
                    onPressed: customerId == null
                        ? null
                        : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CustomerDetailScreen(customerId: customerId),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final title = (_plan?['name'] ?? tr("visit_plan")).toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: tr("refresh"),
            onPressed: _refreshAll,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_planLoading && _plan == null)
            const LinearProgressIndicator(minHeight: 2)
          else
            _headerCard(),

          // Search
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: tr("search_hint"),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),

          Expanded(
            child: _initialLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
              onRefresh: _refreshAll,
              child: _lines.isEmpty
                  ? ListView(children: [
                const SizedBox(height: 120),
                Center(child: Text(tr("no_data"))),
              ])
                  : ListView.builder(
                controller: _scroll,
                itemCount: _lines.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _lines.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _lineTile(_lines[i]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
