import 'dart:async';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart'; // GlobalUser.warehouse_id

class TransferLine {
  int? productId;
  String? productName;
  double qty;
  int? uomId;
  String? name;
  TransferLine({this.productId, this.productName, this.qty = 1, this.uomId, this.name});
}

class CreateTransferScreen extends StatefulWidget {
  const CreateTransferScreen({
    super.key,
    this.disableDirectionChange = false,        // lock the toggle if true
    this.forceFromMyLocation = false,            // value used when locked
    this.operationTypeInitiallyExpanded = false // collapsed by default
  });

  final bool disableDirectionChange;
  final bool forceFromMyLocation;
  final bool operationTypeInitiallyExpanded;

  @override
  State<CreateTransferScreen> createState() => _CreateTransferScreenState();
}

class _CreateTransferScreenState extends State<CreateTransferScreen> {
  // Picking type (selection)
  int? _pickingTypeId;
  String? _pickingTypeName;
  String? _pickingTypeCode;

  // My location (from GlobalUser)
  int? _myLocId;
  String? _myLocName;

  // Other location (user selects)
  int? _otherLocId;
  String? _otherLocName;

  // Direction toggle
  bool _fromMyLocation = true;

  // Header
  final _noteCtl = TextEditingController();
  DateTime? _scheduled;

  // Lines
  final _lines = <TransferLine>[TransferLine()];

  // Workflow
  bool _confirmNow = true;
  bool _assignNow = true;
  bool _validateNow = false;

  bool _busy = false;
  OdooService get _svc => OdooService();

  String _odooDt(DateTime dt) => DateFormat('yyyy-MM-dd HH:mm:ss').format(dt);

  @override
  void initState() {
    super.initState();
    _fromMyLocation = widget.forceFromMyLocation;
    _myLocId = GlobalUser.warehouse_id;
    _loadMyLocName();
    _loadDefaultPickingType();
  }

  @override
  void dispose() {
    _noteCtl.dispose();
    super.dispose();
  }

  Future<dynamic> _callKw(String model, String method, List args, {Map<String, dynamic>? kwargs}) async {
    final sessionId = await _svc.login_and_get_session();
    final baseUrl = _svc.odooUrl;
    if (sessionId == null || baseUrl == null) throw Exception('No Odoo session');
    final resp = await http.post(
      Uri.parse('${baseUrl}web/dataset/call_kw/$model/$method'),
      headers: {'Content-Type': 'application/json', 'Cookie': 'session_id=$sessionId'},
      body: jsonEncode({
        'jsonrpc': '2.0',
        'method': 'call',
        'params': {'model': model, 'method': method, 'args': args, 'kwargs': kwargs ?? {}},
        'id': DateTime.now().millisecondsSinceEpoch,
      }),
    );
    if (resp.statusCode != 200) throw Exception('HTTP ${resp.statusCode}: ${resp.body}');
    final body = jsonDecode(resp.body);
    if (body['error'] != null) throw Exception(body['error']['data']?['message'] ?? 'RPC error');
    return body['result'];
  }

  // Future<void> _loadMyLocName() async {  // was working in odoo17
  //   if (_myLocId == null) return;
  //   try {
  //     final res = await _callKw('stock.location', 'name_get', [[_myLocId]]) as List<dynamic>;
  //     if (res.isNotEmpty) setState(() => _myLocName = res.first[1] as String);
  //   } catch (_) {}
  // }

  Future<void> _loadMyLocName() async {///changed for odoo18
    final id = _myLocId;
    if (id == null) return;
    try {
      final rows = await _callKw('stock.location', 'search_read', [], kwargs: {
        'domain': [
          ['id', '=', id]
        ],
        'fields': ['display_name', 'complete_name', 'name'],
        'limit': 1,
      }) as List;

      if (!mounted || rows.isEmpty) return;
      final m = rows.first as Map<String, dynamic>;
      final name = (m['display_name'] ?? m['complete_name'] ?? m['name'] ?? '').toString();
      if (name.isNotEmpty) {
        setState(() => _myLocName = name);
      }
    } catch (e) {
      debugPrint('loadMyLocName error: $e');
    }
  }


  Future<void> _loadDefaultPickingType() async {
    try {
      var r = await _callKw('stock.picking.type', 'search_read', [], kwargs: {
        'domain': [
          ['code', '=', 'internal'] // prefer Transfer
        ],
        'fields': ['name', 'code'],
        'limit': 1
      }) as List<dynamic>;
      if (r.isEmpty) {
        r = await _callKw('stock.picking.type', 'search_read', [], kwargs: {
          'domain': [
            ['name', 'ilike', 'transfer']
          ],
          'fields': ['name', 'code'],
          'limit': 1
        }) as List<dynamic>;
      }
      if (r.isNotEmpty) {
        final m = r.first as Map<String, dynamic>;
        setState(() {
          _pickingTypeId = m['id'] as int;
          _pickingTypeName = m['name'] as String;
          _pickingTypeCode = m['code'] as String?;
        });
      }
    } catch (_) {}
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _scheduled ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _scheduled = d);
  }

  Future<void> _openLocationPicker() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LocationPickerSheet(callKw: _callKw),
    );
    if (picked != null) {
      setState(() {
        _otherLocId = picked['id'] as int;
        _otherLocName = picked['name'] as String;
      });
    }
  }

  Future<void> _openProductPicker(int lineIndex) async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProductPickerSheet(callKw: _callKw),
    );
    if (picked != null) {
      setState(() {
        final l = _lines[lineIndex];
        l.productId = picked['id'] as int;
        l.productName = picked['name'] as String;
        l.uomId = picked['uomId'] as int?;
        l.name = l.productName;
      });
    }
  }

  Future<void> _openPickingTypePicker() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PickingTypePickerSheet(callKw: _callKw),
    );
    if (picked != null) {
      setState(() {
        _pickingTypeId = picked['id'] as int;
        _pickingTypeName = picked['name'] as String;
        _pickingTypeCode = picked['code'] as String?;
      });
    }
  }

  Future<void> _createTransfer() async {
    final myLoc = _myLocId;
    final otherLoc = _otherLocId;
    final ptId = _pickingTypeId;
    if (ptId == null || myLoc == null || otherLoc == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("err_pick_type_and_locations"))));
      return;
    }
    final src = _fromMyLocation ? myLoc : otherLoc;
    final dst = _fromMyLocation ? otherLoc : myLoc;

    if (_lines.isEmpty || _lines.any((l) => l.productId == null || l.qty <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("err_add_product"))));
      return;
    }

    setState(() => _busy = true);
    try {
      final moveCmds = _lines.map((l) {
        final m = {
          'name': l.name ?? l.productName ?? 'Transfer',
          'product_id': l.productId,
          'product_uom_qty': l.qty,
          'location_id': src,
          'location_dest_id': dst,
        };
        if (l.uomId != null) m['product_uom'] = l.uomId;
        return [0, 0, m];
      }).toList();

      final vals = {
        'picking_type_id': ptId,
        'location_id': src,
        'location_dest_id': dst,
        if (_noteCtl.text.isNotEmpty) 'note': _noteCtl.text,
        if (_scheduled != null) 'scheduled_date': _odooDt(_scheduled!),
        'move_ids_without_package': moveCmds,
      };

      final pickingId = await _callKw('stock.picking', 'create', [vals]) as int;

      if (_confirmNow) await _callKw('stock.picking', 'action_confirm', [[pickingId]]);
      if (_assignNow) await _callKw('stock.picking', 'action_assign', [[pickingId]]);
      if (_validateNow) await _callKw('stock.picking', 'button_validate', [[pickingId]]);

      // final ng = await _callKw('stock.picking', 'name_get', [[pickingId]]) as List;
      //
      // final display = ng.isNotEmpty ? ng.first[1] as String : 'Transfer $pickingId';
      //
      // if (!mounted) return;
      // ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${tr("created")}: $display')));
      // setState(() {
      //   _lines..clear()..add(TransferLine());
      // });

      try {
        // Get a human label using read
        final rows = await _callKw('stock.picking', 'read', [
          [pickingId],                       // ids
          ['display_name', 'name']           // fields to read
        ]) as List;

        final rec = rows.isNotEmpty ? rows.first as Map<String, dynamic> : null;
        final display = (rec?['display_name'] ?? rec?['name'] ?? 'Transfer $pickingId').toString();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr("created")}: $display')),
        );
        setState(() {
          _lines
            ..clear()
            ..add(TransferLine());
        });
      } catch (e) {
        if (!mounted) return;
        // Fallback: still notify user even if label fetch failed
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr("created")}: Transfer $pickingId')),
        );
      }

    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${tr("failed")}: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = const EdgeInsets.all(12);
    final src = _fromMyLocation ? (_myLocName ?? tr("my_location")) : (_otherLocName ?? tr("select_other_location"));
    final dst = _fromMyLocation ? (_otherLocName ?? tr("select_other_location")) : (_myLocName ?? tr("my_location"));

    return Scaffold(
      appBar: AppBar(title: Text(tr("screen_title"))),
      body: AbsorbPointer(
        absorbing: _busy,
        child: SingleChildScrollView(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Direction + locations
              Card(
                child: Padding(
                  padding: pad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr("direction"), style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Opacity(
                        opacity: widget.disableDirectionChange ? 0.6 : 1,
                        child: SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(value: true, label: Text(tr("from_my_location"))),
                            ButtonSegment(value: false, label: Text(tr("to_my_location"))),
                          ],
                          selected: {_fromMyLocation},
                          onSelectionChanged: widget.disableDirectionChange
                              ? null
                              : (s) => setState(() => _fromMyLocation = s.first),
                        ),
                      ),
                      if (widget.disableDirectionChange)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(children: [
                            const Icon(Icons.lock, size: 16),
                            const SizedBox(width: 6),
                            Text(tr("locked")),
                          ]),
                        ),
                      const SizedBox(height: 12),
                      ListTile(
                        leading: const Icon(Icons.home_work_outlined),
                        title: Text(_myLocName ?? tr("my_location")),
                        subtitle: Text('${tr("id")}: ${_myLocId ?? '-'}'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.swap_horiz),
                        title: Text(_otherLocName ?? tr("select_other_location")),
                        subtitle: Text('${tr("id")}: ${_otherLocId ?? '-'}'),
                        trailing: OutlinedButton.icon(
                          onPressed: _openLocationPicker,
                          icon: const Icon(Icons.search),
                          label: Text(tr("pick")),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text('${tr("computed")}  '),
                          Chip(label: Text('${tr("source")}: $src')),
                          const SizedBox(width: 8),
                          Chip(label: Text('${tr("destination")}: $dst')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Picking Type + Header (collapsed by default)
              Card(
                child: Padding(
                  padding: pad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr("header"), style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ExpansionTile(
                        initiallyExpanded: widget.operationTypeInitiallyExpanded,
                        leading: const Icon(Icons.category_outlined),
                        title: Text(tr("operation_type")),
                        subtitle: Text(_pickingTypeName ?? tr("select_picking_type")),
                        children: [
                          ListTile(
                            title: Text(_pickingTypeName ?? tr("select_picking_type")),
                            subtitle: Text(_pickingTypeCode == null
                                ? ''
                                : 'code: $_pickingTypeCode • ${tr("id")}: ${_pickingTypeId ?? "-"}'),
                            trailing: OutlinedButton.icon(
                              onPressed: _openPickingTypePicker,
                              icon: const Icon(Icons.search),
                              label: Text(tr("change")),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickDate,
                              icon: const Icon(Icons.date_range),
                              label: Text(_scheduled == null
                                  ? tr("scheduled_date_optional")
                                  : DateFormat('yyyy-MM-dd HH:mm').format(_scheduled!)),
                            ),
                          ),
                          if (_scheduled != null)
                            IconButton(
                              tooltip: tr("clear"),
                              onPressed: () => setState(() => _scheduled = null),
                              icon: const Icon(Icons.clear),
                            ),
                        ],
                      ),
                      TextField(
                        controller: _noteCtl,
                        decoration: InputDecoration(labelText: tr("note_optional")),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        children: [
                          FilterChip(
                            label: Text(tr("confirm_now")),
                            selected: _confirmNow,
                            onSelected: (v) => setState(() => _confirmNow = v),
                          ),
                          FilterChip(
                            label: Text(tr("assign_now")),
                            selected: _assignNow,
                            onSelected: (v) => setState(() => _assignNow = v),
                          ),
                          FilterChip(
                            label: Text(tr("validate_now")),
                            selected: _validateNow,
                            onSelected: (v) => setState(() => _validateNow = v),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Lines with product picker
              Card(
                child: Padding(
                  padding: pad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr("products"), style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ..._lines.asMap().entries.map((e) {
                        final i = e.key;
                        final l = e.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Column(
                            children: [
                              ListTile(
                                leading: const Icon(Icons.inventory_2_outlined),
                                title: Text(l.productName ?? tr("select_product")),
                                subtitle: Text(l.productId == null ? '' : '${tr("id")}: ${l.productId}'),
                                trailing: OutlinedButton.icon(
                                  onPressed: () => _openProductPicker(i),
                                  icon: const Icon(Icons.search),
                                  label: Text(tr("pick")),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      initialValue: l.qty.toString(),
                                      onChanged: (v) => l.qty = double.tryParse(v) ?? 1,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(labelText: tr("qty")),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      initialValue: l.name ?? '',
                                      onChanged: (v) => l.name = v,
                                      decoration: InputDecoration(labelText: tr("description_optional")),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _lines.length == 1 ? null : () => setState(() => _lines.removeAt(i)),
                                    icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                            ],
                          ),
                        );
                      }),
                      TextButton.icon(
                        onPressed: () => setState(() => _lines.add(TransferLine())),
                        icon: const Icon(Icons.add),
                        label: Text(tr("add_line")),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _createTransfer,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send),
                  label: Text(tr("create_transfer")),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Location Sheet ----------
class _LocationPickerSheet extends StatefulWidget {
  final Future<dynamic> Function(String, String, List, {Map<String, dynamic>? kwargs}) callKw;
  const _LocationPickerSheet({required this.callKw});
  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  String term = '';
  bool loading = true;
  List<dynamic> rows = [];
  int offset = 0;
  static const int page = 40;
  Timer? _deb;

  @override
  void initState() { super.initState(); _fetch(); }
  @override
  void dispose() { _deb?.cancel(); super.dispose(); }

  Future<void> _fetch() async {
    setState(() => loading = true);
    final domain = term.isEmpty ? [] : [['name', 'ilike', term]];
    final res = await widget.callKw('stock.location', 'search_read', [], kwargs: {
      'domain': domain, 'fields': ['name', 'complete_name', 'usage'],
      'limit': page, 'offset': offset, 'order': 'complete_name asc',
    }) as List<dynamic>;
    if (!mounted) return;
    setState(() { rows = res; loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 12, right: 12, top: 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr("select_location_title"), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr("search")),
          onChanged: (v) { term = v; offset = 0; _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 300), _fetch); },
        ),
        const SizedBox(height: 8),
        if (loading) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()) else
          SizedBox(
            height: 420,
            child: ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final r = rows[i] as Map<String, dynamic>;
                final id = r['id'] as int;
                final name = (r['complete_name'] ?? r['name']) as String;
                return ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text(name),
                  subtitle: Text('${tr("id")}: $id  • ${r['usage'] ?? ''}'),
                  onTap: () => Navigator.pop(context, {'id': id, 'name': name}),
                );
              },
            ),
          ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton.icon(onPressed: () { if (offset >= page) { offset -= page; _fetch(); } }, icon: const Icon(Icons.chevron_left), label: Text(tr("prev"))),
          TextButton.icon(onPressed: () { offset += page; _fetch(); }, icon: const Icon(Icons.chevron_right), label: Text(tr("next"))),
        ]),
        const SizedBox(height: 12),
      ]),
    );
  }
}

// ---------- Product Sheet ----------
class _ProductPickerSheet extends StatefulWidget {
  final Future<dynamic> Function(String, String, List, {Map<String, dynamic>? kwargs}) callKw;
  const _ProductPickerSheet({required this.callKw});
  @override
  State<_ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<_ProductPickerSheet> {
  String term = '';
  bool loading = true;
  List<dynamic> rows = [];
  int offset = 0;
  static const int page = 40;
  Timer? _deb;

  @override
  void initState() { super.initState(); _fetch(); }
  @override
  void dispose() { _deb?.cancel(); super.dispose(); }

  Future<void> _fetch() async {
    setState(() => loading = true);
    final domain = term.isEmpty ? [] : [['name', 'ilike', term]];
    final res = await widget.callKw('product.product', 'search_read', [], kwargs: {
      'domain': domain, 'fields': ['name', 'default_code', 'uom_id'],
      'limit': page, 'offset': offset, 'order': 'name asc',
    }) as List<dynamic>;
    if (!mounted) return;
    setState(() { rows = res; loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 12, right: 12, top: 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr("select_product_title"), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr("search")),
          onChanged: (v) { term = v; offset = 0; _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 300), _fetch); },
        ),
        const SizedBox(height: 8),
        if (loading) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()) else
          SizedBox(
            height: 420,
            child: ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final r = rows[i] as Map<String, dynamic>;
                final id = r['id'] as int;
                final name = r['name'] as String;
                // final code = (r['default_code'] ?? '') as String;
                final code = r['default_code'] is String ? r['default_code'] as String : '';
                final uom = r['uom_id'];
                final uomId = (uom is List && uom.isNotEmpty) ? uom[0] as int : null;
                return ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text(name),
                  subtitle: Text(code.isEmpty ? '${tr("id")}: $id' : '[$code]  ${tr("id")}: $id'),
                  onTap: () => Navigator.pop(context, {'id': id, 'name': name, 'uomId': uomId}),
                );
              },
            ),
          ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton.icon(onPressed: () { if (offset >= page) { offset -= page; _fetch(); } }, icon: const Icon(Icons.chevron_left), label: Text(tr("prev"))),
          TextButton.icon(onPressed: () { offset += page; _fetch(); }, icon: const Icon(Icons.chevron_right), label: Text(tr("next"))),
        ]),
        const SizedBox(height: 12),
      ]),
    );
  }
}

// ---------- Picking Type Sheet ----------
class _PickingTypePickerSheet extends StatefulWidget {
  final Future<dynamic> Function(String, String, List, {Map<String, dynamic>? kwargs}) callKw;
  const _PickingTypePickerSheet({required this.callKw});
  @override
  State<_PickingTypePickerSheet> createState() => _PickingTypePickerSheetState();
}

class _PickingTypePickerSheetState extends State<_PickingTypePickerSheet> {
  String term = '';
  bool loading = true;
  List<dynamic> rows = [];
  int offset = 0;
  static const int page = 40;
  Timer? _deb;

  @override
  void initState() { super.initState(); _fetch(initial: true); }
  @override
  void dispose() { _deb?.cancel(); super.dispose(); }

  Future<void> _fetch({bool initial = false}) async {
    setState(() => loading = true);
    final domain = initial && term.isEmpty
        ? ['|', ['code', '=', 'internal'], ['name', 'ilike', 'transfer']]
        : (term.isEmpty ? [] : [['name', 'ilike', term]]);
    final res = await widget.callKw('stock.picking.type', 'search_read', [], kwargs: {
      'domain': domain, 'fields': ['name', 'code'], 'limit': page, 'offset': offset, 'order': 'code asc, name asc',
    }) as List<dynamic>;
    if (!mounted) return;
    setState(() { rows = res; loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 12, right: 12, top: 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr("select_picking_type_title"), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr("search")),
          onChanged: (v) { term = v; offset = 0; _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 300), () => _fetch(initial: false)); },
        ),
        const SizedBox(height: 8),
        if (loading) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()) else
          SizedBox(
            height: 420,
            child: ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final r = rows[i] as Map<String, dynamic>;
                final id = r['id'] as int;
                final name = r['name'] as String;
                final code = (r['code'] ?? '') as String;
                return ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: Text(name),
                  subtitle: Text(code.isEmpty ? '${tr("id")}: $id' : 'code: $code • ${tr("id")}: $id'),
                  onTap: () => Navigator.pop(context, {'id': id, 'name': name, 'code': code}),
                );
              },
            ),
          ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton.icon(onPressed: () { if (offset >= page) { offset -= page; _fetch(initial: false); } }, icon: const Icon(Icons.chevron_left), label: Text(tr("prev"))),
          TextButton.icon(onPressed: () { offset += page; _fetch(initial: false); }, icon: const Icon(Icons.chevron_right), label: Text(tr("next"))),
        ]),
        const SizedBox(height: 12),
      ]),
    );
  }
}
