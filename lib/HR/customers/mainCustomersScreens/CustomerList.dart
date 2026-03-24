import 'dart:async';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';


import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/CustomerDetailScreen.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/NewCustomerScreen.dart';
import 'package:xvanFieldOpt/HR/customers/customer_statement/CustomerStatementScreen.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';


// imports (top of file)


class CustomersList extends StatefulWidget {
  const CustomersList({super.key});
  @override
  State<CustomersList> createState() => _CustomersListState();
}

class _CustomersListState extends State<CustomersList> {

  String? _fmtOdooDateTime(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final dt = DateTime.parse(s).toLocal(); // Odoo gives "YYYY-MM-DD HH:mm:ss"
      return DateFormat.yMd().add_Hm().format(dt);
    } catch (_) {
      return s;
    }
  }


  // Networking
  late final http.Client _client;

  // Data
  final List<dynamic> _customers = [];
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

  List<dynamic> _baseEmployeeDomain() => [
    "|",
    "|",
    "|",
    ["employee_id", "=", GlobalUser.employeeId],
    ["employee_parent_id", "=", GlobalUser.employeeId],
    ["employee_grandparent_id", "=", GlobalUser.employeeId],
    ["employee_coach_id", "=", GlobalUser.employeeId],
  ];

  List<dynamic> _searchDomain(String q) {
    if (q.isEmpty) return [];
    // | | ORs for name/email/mobile ilike
    return [
      "|",
      "|",
      ["name", "ilike", q],
      ["email", "ilike", q],
      ["mobile", "ilike", q],
    ];
  }

  Future<void> _fetch({bool reset = false}) async {
    if (!mounted) return;

    if (reset) {
      setState(() {
        _initialLoading = true;
        _customers.clear();
        _offset = 0;
        _hasMore = true;
      });
    }

    if (!_hasMore) return;

    _loadingMore = true;

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "res.partner",
        // Trim heavy fields; avatars are loaded via URL
        "fields": ["id", "name", "group_id", "email", "mobile","approved_by_coach","write_date"],
        "domain": [
          ..._baseEmployeeDomain(),
          ..._searchDomain(_query),
        ],
        "sudo": 1,
        "limit": _limit,
        "offset": _offset,
        "order": "write_date",
      },
    };

    try {
      final resp = await _client
          .post(
        _url,
        headers: {
          "Content-Type": "application/json",
          "apikey": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 20));

      final json = jsonDecode(resp.body);
      final ok = json["result"]?["status"] == 200;
      final list = (json["result"]?["response"] as List?) ?? [];

      if (!mounted) return;

      if (ok) {
        setState(() {
          _customers.addAll(list);
          _offset += list.length;
          _hasMore = list.length == _limit;
          _initialLoading = false;
        });
      } else {
        setState(() => _initialLoading = false);
        _showSnack(tr("failed_to_load_data"));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _initialLoading = false);
      _showSnack(tr("network_error_try_again"));
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _loadMore() => _fetch(reset: false);

  Future<void> _refresh() async => _fetch(reset: true);

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _imgUrl(int id) =>
      "${AppGlobals.baseUrl}/web/image?model=res.partner&id=$id&field=avatar_128";

  Widget _avatar(dynamic c) {
    final id = c['id'] as int?;
    if (id == null) {
      return const CircleAvatar(child: Icon(Icons.person));
    }
    return CircleAvatar(
      radius: 20,
      foregroundImage: NetworkImage(_imgUrl(id)),
      onForegroundImageError: (_, __) {},
      child: const Icon(Icons.person),
    );
  }



  Widget _customerTile(dynamic c) {
    final String name = (c['name'] ?? '').toString();
    final String group = (c['group_id'] is List && c['group_id'].length > 1 ? c['group_id'][1] : '-').toString();
    final String? email = (c['email'] is String && (c['email'] as String).trim().isNotEmpty) ? c['email'] as String : null;
    final String? mobileRaw = (c['mobile'] is String && (c['mobile'] as String).trim().isNotEmpty) ? c['mobile'] as String : null;
    final String? mobile = _cleanPhone(mobileRaw);
    final bool approved = c['approved_by_coach'] == true;

    // write_date (+3h)
    String? editedAt;
    final wd = c['write_date']?.toString();
    if (wd != null && wd.isNotEmpty) {
      try {
        final dt = DateTime.parse(wd).add(const Duration(hours: 3));
        editedAt = DateFormat.yMd().add_Hm().format(dt);
      } catch (_) {
        editedAt = wd;
      }
    }

    // subtitle lines
    final List<Widget> lines = [];
    if (group.isNotEmpty && group != '-') {
      lines.add(Text("${context.tr("group_with_colon")} $group"));
    }
    if (email != null) {
      lines.add(Text("${context.tr("email_with_colon")}$email"));
    }
    if (mobile != null) {
      lines.add(
        Row(
          children: [
            Text(context.tr("mobile_with_colon")),
            const SizedBox(width: 4),
            Expanded(
              child: SelectableText(
                mobile,
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: context.tr("call"),
              icon: const Icon(Icons.phone),
              onPressed: () => _callNumber(mobile),
            ),
            IconButton(
              tooltip: context.tr("copy"),
              icon: const Icon(Icons.copy),
              onPressed: () => _copyToClipboard(mobile),
            ),
          ],
        ),
      );
    }
    if (editedAt != null) {
      lines.add(Text("${context.tr("last_edit_with_colon")}$editedAt"));
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: _avatar(c),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Tooltip(
                    message: name, // show full on hover/long-press
                    child: Text(
                      name,
                      maxLines: 2,                    // allow 2 lines
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _coachBadge(approved),
              ],
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: lines,
        ),
        isThreeLine: true,
        dense: true,
        visualDensity: VisualDensity.compact,
        trailing: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CustomerStatementScreen(
                  customerId: c['id'],
                  customerName: name,
                ),
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.grey,
            foregroundColor: Colors.white,
            minimumSize: const Size(80, 36),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Text(context.tr("transactions")),
        ),
        onTap: () async {
          final changed = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: c['id'])),
          );
          if (changed == true) {
            if (!mounted) return;
            await _refresh();
          }
        },
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    final countText = !_initialLoading ? "${_customers.length}${_hasMore ? "+" : ""}" : "";

    return Scaffold(
      appBar: AppBar(
        title: Text(tr("my_customers")),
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
                Text(tr("show_n_customers")),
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
              child: _customers.isEmpty
                  ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Center(child: Text(tr("no_customers_found"))),
                ],
              )
                  : ListView.builder(
                controller: _scroll,
                itemCount: _customers.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _customers.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _customerTile(_customers[i]);
                },
              ),
            ),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        foregroundColor: Colors.white,
        backgroundColor: AppGlobals.primaryColor,
        child: const Icon(Icons.person_add),
        onPressed: () async {
          if (GlobalUser.allow_create_customer == true) {
            final created = await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NewCustomerScreen()),
            );
            if (created == true) await _refresh();
          } else {
            _showSnack(context.tr("not_allowed_to_create_customer"));
          }
        },
      ),
    );
  }



  Widget _coachBadge(bool approved) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: approved ? Colors.green.withOpacity(0.12) : Colors.orange.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: approved ? Colors.green : Colors.orange, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(approved ? Icons.check_circle : Icons.pending, size: 14),
          const SizedBox(width: 4),
          Text(
            approved ? context.tr("approved_by_coach") : context.tr("pending_coach"),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }



// inside _CustomersListState
  String? _fmtEditDate(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      // Odoo value appears -3h; add +3h to show local (Riyadh) time
      final dt = DateTime.parse(s).add(const Duration(hours: 3));
      return DateFormat.yMd().add_Hm().format(dt);
    } catch (_) {
      return s;
    }
  }



  String? _cleanPhone(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    // remove spaces only (keeps + and digits)
    return s.replaceAll(RegExp(r'\s+'), '');
  }

  Future<void> _callNumber(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _showSnack(context.tr("call_not_supported"));
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _showSnack(context.tr("copied_to_clipboard"));
  }



}
