import 'dart:async';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class MyEmployeesListScreen extends StatefulWidget {
  const MyEmployeesListScreen({super.key});

  @override
  State<MyEmployeesListScreen> createState() => _MyEmployeesListScreenState();
}

class _MyEmployeesListScreenState extends State<MyEmployeesListScreen> {
  // net
  late final http.Client _client;
  Uri get _urlList => Uri.parse(AppGlobals.baseUrlGetRecords18);
  Uri get _urlUpdate => Uri.parse(AppGlobals.apiUrlCreateUpdate);

  // data
  final List<dynamic> _emps = [];
  bool _initialLoading = true;

  // paging
  final ScrollController _scroll = ScrollController();
  int _limit = 50;
  final List<int> _limitOptions = const [25, 50, 100, 200, 600];
  int _offset = 0;
  bool _hasMore = true;
  bool _loadingMore = false;

  // search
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

  // ------- helpers

  String _imgUrl(int id) =>
      "${AppGlobals.baseUrl}/web/image?model=hr.employee&id=$id&field=image_128";

  Widget _avatar(dynamic e) {
    final id = e['id'] as int?;
    if (id == null) return const CircleAvatar(child: Icon(Icons.person));
    return CircleAvatar(
      radius: 20,
      foregroundImage: NetworkImage(_imgUrl(id)),
      onForegroundImageError: (_, __) {},
      child: const Icon(Icons.person),
    );
  }

  String? _listName(dynamic m2o) {
    if (m2o is List && m2o.length > 1) return m2o[1].toString();
    return null;
  }

  String? _cleanPhone(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    return s.replaceAll(RegExp(r'\s+'), '');
  }

  Future<void> _callNumber(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _snack(tr("call_not_supported"));
    }
  }

  Future<void> _emailTo(String email) async {
    final uri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _snack(tr("email_not_available"));
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _snack(tr("copied_to_clipboard"));
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  double? _parseNum(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    // allow comma decimal
    return double.tryParse(t.replaceAll(',', '.'));
  }

  // ------- api

  List<dynamic> _baseDomain() => [
    "|",
    ["parent_id", "=", GlobalUser.employeeId],
    ["coach_id", "=", GlobalUser.employeeId],
  ];

  List<dynamic> _searchDomain(String q) {
    if (q.isEmpty) return [];
    return [
      "|", "|",
      ["name", "ilike", q],
      ["work_email", "ilike", q],
      ["mobile_phone", "ilike", q],
    ];
  }

  Future<void> _fetch({bool reset = false}) async {
    if (!mounted) return;

    if (reset) {
      setState(() {
        _initialLoading = true;
        _emps.clear();
        _offset = 0;
        _hasMore = true;
      });
    }
    if (!_hasMore) return;
    _loadingMore = true;

    final fields = [
      "id",
      "name",
      "job_title",
      "department_id",
      "work_email",
      "work_phone",
      "mobile_phone",
      "parent_id",
      "coach_id",
      "create_date",
      "write_date",
      // limits (read)
      "max_cash_limit",
      "stock_value_limit",
      "max_customer_credit_limit",
    ];

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.employee",
        "fields": fields,
        "domain": [
          ..._baseDomain(),
          ..._searchDomain(_query),
        ],
        "sudo": 1,
        "limit": _limit,
        "offset": _offset,
        "order": "name asc, id asc",
      },
    };

    try {
      final resp = await _client
          .post(
        _urlList,
        headers: {
          "Content-Type": "application/json",
          if (AppGlobals.includeApiKey) "apikey": AppGlobals.apiKey,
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
          _emps.addAll(list);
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

  Future<bool> _updateLimits({
    required int employeeId,
    required double? maxCash,
    required double? stockValue,
    required double? maxCustomerCredit,
  }) async {
    final dict = <String, dynamic>{
      "max_cash_limit": maxCash,
      "stock_value_limit": stockValue,
      "max_customer_credit_limit": maxCustomerCredit,
    };

    final body = {
      "jsonrpc": "2.0",
      "lang": "en",
      "params": {
        "model": "hr.employee",
        "method": "update",
        "ids": [employeeId],
        "dict": dict,
        "app": "vanSales",
        "app_ver": "1.5.0",
      }
    };

    try {
      final resp = await _client
          .post(
        _urlUpdate,
        headers: {
          "Content-Type": "application/json",
          if (AppGlobals.includeApiKey) "apikey": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      )
          .timeout(const Duration(seconds: 25));

      final json = jsonDecode(resp.body);
      final result = json["result"];
      final success = (result is Map && result["success"] == true);
      if (!success) {
        final msg = (result is Map ? result["message"] : null) ?? "Unknown error";
        throw Exception(msg.toString());
      }
      return true;
    } catch (e) {
      _snack("${tr("save_failed")}: $e");
      return false;
    }
  }

  // ------- UI

  Future<void> _openEditLimitsDialog(Map<String, dynamic> emp) async {
    final id = emp['id'] as int?;
    if (id == null) return;

    final cashCtrl = TextEditingController(
      text: (emp['max_cash_limit']?.toString() ?? "").replaceAll(RegExp(r'\.0$'), ''),
    );
    final stockCtrl = TextEditingController(
      text: (emp['stock_value_limit']?.toString() ?? "").replaceAll(RegExp(r'\.0$'), ''),
    );
    final creditCtrl = TextEditingController(
      text: (emp['max_customer_credit_limit']?.toString() ?? "").replaceAll(RegExp(r'\.0$'), ''),
    );

    final formKey = GlobalKey<FormState>();
    bool saving = false;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          Future<void> onSave() async {
            if (!formKey.currentState!.validate()) return;
            setLocal(() => saving = true);

            final ok = await _updateLimits(
              employeeId: id,
              maxCash: _parseNum(cashCtrl.text),
              stockValue: _parseNum(stockCtrl.text),
              maxCustomerCredit: _parseNum(creditCtrl.text),
            );

            if (ok) {
              // reflect in list
              setState(() {
                emp['max_cash_limit'] = _parseNum(cashCtrl.text);
                emp['stock_value_limit'] = _parseNum(stockCtrl.text);
                emp['max_customer_credit_limit'] = _parseNum(creditCtrl.text);
              });
              Navigator.pop(context);
              _snack(tr("saved_successfully"));
            } else {
              setLocal(() => saving = false);
            }
          }

          InputDecoration deco(String label) => InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
          );

          String? numValidator(String? v) {
            if (v == null || v.trim().isEmpty) return null; // allow blank
            if (_parseNum(v) == null) return tr("enter_valid_number");
            if (_parseNum(v)! < 0) return tr("must_be_non_negative");
            return null;
          }

          return AlertDialog(
            title: Text(tr("edit_limits")),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text((emp['name'] ?? '').toString(),
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: cashCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: deco(tr("max_cash_limit")),
                      validator: numValidator,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: stockCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: deco(tr("stock_value_limit")),
                      validator: numValidator,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: creditCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: deco(tr("max_customer_credit_limit")),
                      validator: numValidator,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(context),
                child: Text(tr("cancel")),
              ),
              ElevatedButton.icon(
                onPressed: saving ? null : onSave,
                icon: saving ? const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ) : const Icon(Icons.save),
                label: Text(tr("save")),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _limitsRow(Map e) {
    String fmt(v) => (v == null || (v is num && v.isNaN)) ? "-" : v.toString();
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        Text("${tr("max_cash_limit_with_colon")}${fmt(e['max_cash_limit'])}"),
        Text("${tr("stock_value_limit_with_colon")}${fmt(e['stock_value_limit'])}"),
        Text("${tr("max_customer_credit_limit_with_colon")}${fmt(e['max_customer_credit_limit'])}"),
      ],
    );
  }

  Widget _employeeCard(dynamic e) {
    final String name = (e['name'] ?? '').toString();
    final String? job = (e['job_title'] as String?)?.trim().isEmpty == true ? null : e['job_title'];
    final String? dept = _listName(e['department_id']);
    final String? email = (e['work_email'] is String && (e['work_email'] as String).isNotEmpty)
        ? e['work_email'] as String
        : null;

    final String? mobile = _cleanPhone(
      (e['mobile_phone'] is String && (e['mobile_phone'] as String).isNotEmpty)
          ? e['mobile_phone'] as String
          : (e['work_phone'] is String ? e['work_phone'] as String : null),
    );

    final String? manager = _listName(e['parent_id']);
    final String? coach = _listName(e['coach_id']);

    final info = <Widget>[];
    if (job != null) info.add(Text("${tr("job_with_colon")}$job"));
    if (dept != null) info.add(Text("${tr("dept_with_colon")}$dept"));
    if (manager != null || coach != null) {
      info.add(Wrap(
        spacing: 12,
        children: [
          if (manager != null) Text("${tr("manager_with_colon")}$manager"),
          if (coach != null) Text("${tr("coach_with_colon")}$coach"),
        ],
      ));
    }
    if (email != null) info.add(Text("${tr("email_with_colon")}$email"));

    if (mobile != null) {
      info.add(
        Row(
          children: [
            Text(tr("mobile_with_colon")),
            const SizedBox(width: 4),
            Expanded(
              child: SelectableText(
                mobile,
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: tr("call"),
              icon: const Icon(Icons.phone),
              onPressed: () => _callNumber(mobile),
            ),
            IconButton(
              tooltip: tr("copy"),
              icon: const Icon(Icons.copy),
              onPressed: () => _copyToClipboard(mobile),
            ),
            if (email != null)
              IconButton(
                tooltip: tr("email"),
                icon: const Icon(Icons.email),
                onPressed: () => _emailTo(email),
              ),
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _avatar(e),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: name,
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...info.map((w) => Padding(padding: const EdgeInsets.only(bottom: 4), child: w)),
                  const SizedBox(height: 6),
                  _limitsRow(e),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.tune, size: 18),
                  label: Text(tr("edit_limits")),
                  onPressed: () => _openEditLimitsDialog(e as Map<String, dynamic>),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final countText = !_initialLoading ? "${_emps.length}${_hasMore ? "+" : ""}" : "";

    return Scaffold(
      appBar: AppBar(
        title: Text(tr("my_team")),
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
              child: _emps.isEmpty
                  ? ListView(children: [
                const SizedBox(height: 120),
                Center(child: Text(tr("no_data"))),
              ])
                  : ListView.builder(
                controller: _scroll,
                itemCount: _emps.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == _emps.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _employeeCard(_emps[i]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
