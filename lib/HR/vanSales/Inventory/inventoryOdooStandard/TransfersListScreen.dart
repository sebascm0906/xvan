import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/inventoryOdooStandard/Transfers.dart';

class TransfersListScreen extends StatefulWidget {
  const TransfersListScreen({super.key});
  @override
  State<TransfersListScreen> createState() => _TransfersListScreenState();
}

class _TransfersListScreenState extends State<TransfersListScreen> {
  final _items = <Map<String, dynamic>>[];
  final _searchCtl = TextEditingController();
  final _scrollCtl = ScrollController();

  bool _busy = false;
  bool _hasMore = true;
  int _offset = 0;
  final int _limit = 40;

  int? _myLocId;
  String? _myLocName;

  // tap to filter states: draft/confirmed/assigned/done/cancel
  final Set<String> _stateFilter = {};

  OdooService get _svc => OdooService();
  void _log(Object? s) => debugPrint(s?.toString(), wrapWidth: 4096);

  @override
  void initState() {
    super.initState();
    _myLocId = GlobalUser.warehouse_id; // make sure this is a stock.location id
    _loadMyLocName();
    _scrollCtl.addListener(_onScroll);
    _refresh();
  }

  @override
  void dispose() {
    _scrollCtl.dispose();
    _searchCtl.dispose();
    super.dispose();
  }

  Future<dynamic> _callKw(String model, String method, List args, {Map<String, dynamic>? kwargs}) async {
    final sid = await _svc.login_and_get_session();
    final base = _svc.odooUrl;
    if (sid == null || base == null) {
      _log('RPC blocked: no session/base URL.');
      throw Exception('No Odoo session');
    }

    final payload = {
      'jsonrpc': '2.0',
      'method': 'call',
      'params': {'model': model, 'method': method, 'args': args, 'kwargs': kwargs ?? {}},
      'id': DateTime.now().millisecondsSinceEpoch
    };
    _log('RPC → $model.$method  kwargs=${jsonEncode(kwargs ?? {})}');

    final resp = await http.post(
      Uri.parse('${base}web/dataset/call_kw/$model/$method'),
      headers: {'Content-Type': 'application/json', 'Cookie': 'session_id=$sid'},
      body: jsonEncode(payload),
    );

    if (resp.statusCode != 200) {
      _log('HTTP ${resp.statusCode} ← ${resp.body}');
      throw Exception('HTTP ${resp.statusCode}');
    }

    final body = jsonDecode(resp.body);
    if (body['error'] != null) {
      final e = body['error'] as Map<String, dynamic>;
      final data = (e['data'] ?? {}) as Map<String, dynamic>;
      _log('RPC ERROR ← code=${e['code']} message=${e['message']}');
      if (data.isNotEmpty) {
        _log('• name: ${data['name']}');
        _log('• type: ${data['type'] ?? data['exception_type']}');
        _log('• message: ${data['message']}');
        if (data['debug'] != null) _log('• debug:\n${data['debug']}');
      }
      throw Exception(data['message'] ?? e['message'] ?? 'RPC error');
    }
    return body['result'];
  }

  Future<void> _loadMyLocName() async {
    if (_myLocId == null) return;
    try {
      final res = await _callKw('stock.location', 'name_get', [[_myLocId]]) as List;
      if (res.isNotEmpty) setState(() => _myLocName = res.first[1] as String);
    } catch (_) {}
  }

  // Build a valid Odoo domain:
  // - operator lists ('|','&','!') must NOT be wrapped
  // - single leaves must be wrapped at top-level as [ leaf ]
  List<dynamic> _domainWithSearch() {
    final loc  = _myLocId;
    final term = _searchCtl.text.trim();

    // Build segments as FLAT token lists
    final List<dynamic> segLoc   = (loc == null)
        ? []
        : ['|', ['location_id', '=', loc], ['location_dest_id', '=', loc]];

    final List<dynamic> segText  = term.isEmpty
        ? []
        : ['|', ['name', 'ilike', term], ['origin', 'ilike', term]];

    final List<dynamic> segState = _stateFilter.isEmpty
        ? []
        : [ ['state', 'in', _stateFilter.toList()] ]; // single leaf segment

    // AND-join segments without nesting operator nodes
    List<dynamic> dom = [];
    void andSeg(List<dynamic> seg) {
      if (seg.isEmpty) return;
      dom = dom.isEmpty ? seg : ['&', ...dom, ...seg];
    }
    andSeg(segLoc);
    andSeg(segText);
    andSeg(segState);

    // If nothing selected → empty domain
    return dom;
  }


  Future<void> _refresh() async {
    setState(() {
      _offset = 0;
      _hasMore = true;
      _items.clear();
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _busy) return;
    setState(() => _busy = true);
    try {
      final domain = _domainWithSearch();
      _log('Using domain: ${jsonEncode(domain)}');

      final res = await _callKw('stock.picking', 'search_read', [], kwargs: {
        'domain': domain,
        'fields': [
          'name',
          'state',
          'scheduled_date',
          'date_done',
          'picking_type_id',
          'origin',
          'location_id',
          'location_dest_id',
        ],
        'limit': _limit,
        'offset': _offset,
        'order': 'id desc',
      }) as List<dynamic>;

      if (!mounted) return;
      setState(() {
        _items.addAll(res.cast<Map<String, dynamic>>());
        _offset += res.length;
        _hasMore = res.length == _limit;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr("failed")}: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onScroll() {
    if (!_hasMore || _busy) return;
    final pos = _scrollCtl.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      _loadMore();
    }
  }

  String _m2oName(dynamic v) =>
      (v is List && v.length >= 2) ? (v[1]?.toString() ?? '') : '';
  String _fmtOdooDate(dynamic s) {
    if (s == null) return '';
    final str = s.toString();
    final iso = str.contains('T') ? str : str.replaceFirst(' ', 'T');
    try {
      final dt = DateTime.parse(iso);
      return DateFormat('yyyy-MM-dd HH:mm').format(dt);
    } catch (_) {
      return str;
    }
  }

  Color _stateColor(String? s) {
    switch (s) {
      case 'draft':
        return Colors.grey;
      case 'confirmed':
        return Colors.orange;
      case 'assigned':
        return Colors.blue;
      case 'done':
        return Colors.green;
      case 'cancel':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _stateLabel(String? s) {
    if (s == null) return '';
    final key = 'state_$s';
    final val = tr(key);
    return (val == key) ? s : val;
  }

  Widget _buildFilters() {
    final chips = <Map<String, String>>[
      {'k': 'draft', 't': tr('state_draft')},
      {'k': 'confirmed', 't': tr('state_confirmed')},
      {'k': 'assigned', 't': tr('state_assigned')},
      {'k': 'done', 't': tr('state_done')},
      {'k': 'cancel', 't': tr('state_cancel')},
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          FilterChip(
            label: Text(tr('all')),
            selected: _stateFilter.isEmpty,
            onSelected: (_) {
              setState(() => _stateFilter.clear());
              _refresh();
            },
          ),
          const SizedBox(width: 8),
          ...chips.map((c) {
            final key = c['k']!;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(c['t']!),
                selected: _stateFilter.contains(key),
                onSelected: (sel) {
                  setState(() {
                    if (sel) {
                      _stateFilter.add(key);
                    } else {
                      _stateFilter.remove(key);
                    }});
                  _refresh();
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _myLocName == null
                ? tr('my_location')
                : '${tr("my_location")}: $_myLocName  (${tr("id")}: $_myLocId)',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtl,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('search_by_name_origin'),
                    isDense: true,
                    filled: true,
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _refresh(),
                ),
              ),
              IconButton(
                tooltip: tr('clear'),
                onPressed: () {
                  if (_searchCtl.text.isEmpty) return;
                  _searchCtl.clear();
                  _refresh();
                },
                icon: const Icon(Icons.clear),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildFilters(),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(tr('transfers_title'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(tr('create_transfer')),
        onPressed: () async {
          final result = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const CreateTransferScreen()),
          );
          if (result == true && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(tr('created_success'))),
            );
            _refresh();
          }
        },
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Column(
          children: [
            header,
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: _scrollCtl,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: _items.length + (_hasMore ? 1 : 0),
                itemBuilder: (_, i) {
                  if (i >= _items.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: _busy
                            ? const CircularProgressIndicator()
                            : TextButton(
                          onPressed: _loadMore,
                          child: Text(tr('load_more')),
                        ),
                      ),
                    );
                  }

                  final m = _items[i];
                  final name = (m['name'] ?? '').toString();
                  final state = m['state']?.toString();
                  final origin = (m['origin'] ?? '').toString();
                  final type = _m2oName(m['picking_type_id']);
                  final src = _m2oName(m['location_id']);
                  final dst = _m2oName(m['location_dest_id']);
                  final sch = _fmtOdooDate(m['scheduled_date']);
                  final done = _fmtOdooDate(m['date_done']);

                  return Card(
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _stateColor(state),
                        child: const Icon(Icons.swap_horiz, color: Colors.white),
                      ),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (type.isNotEmpty) Text('${tr("type")}: $type'),
                            Text('${tr("source")}: ${src.isEmpty ? "-" : src}'),
                            Text('${tr("destination")}: ${dst.isEmpty ? "-" : dst}'),
                            if (origin.isNotEmpty) Text('${tr("origin")}: $origin'),
                            if (sch.isNotEmpty) Text('${tr("scheduled")}: $sch'),
                            if (done.isNotEmpty) Text('${tr("done_on")}: $done'),
                          ],
                        ),
                      ),
                      trailing: Chip(
                        label: Text(_stateLabel(state)),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onTap: () {
                        // TODO: navigate to details if needed
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
