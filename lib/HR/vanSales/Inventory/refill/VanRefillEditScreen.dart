import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class VanRefillEditScreen extends StatefulWidget {
  final Map<String, dynamic> request;
  final int employeeId;
  final String model;

  const VanRefillEditScreen({
    super.key,
    required this.request,
    required this.employeeId,
    this.model = "van.refill.request",
  });

  @override
  State<VanRefillEditScreen> createState() => _VanRefillEditScreenState();
}

class _VanRefillEditScreenState extends State<VanRefillEditScreen> {
  List<Map<String, dynamic>> _lines = [];
  final List<Map<String, dynamic>> _products = [];
  bool _loading = true;

  // ---- helpers ----
  int? _toId(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toInt();
    if (v is List && v.isNotEmpty) {
      final first = v[0];
      if (first is num) return first.toInt();
    }
    return null;
  }

  String _toName(dynamic v, {String fallback = ''}) {
    if (v is List && v.length > 1) return (v[1] ?? '').toString();
    if (v is String) return v;
    return fallback;
  }

  double _toDouble(dynamic v, {double def = 0}) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? def;
    return def;
  }
  // ------------------

  @override
  void initState() {
    super.initState();
    _initializeLinesFromRequest();
    fetchProducts();
  }

  void _initializeLinesFromRequest() {
    final raw = widget.request['line_ids'] ?? [];
    final list = (raw is List)
        ? raw
        : <dynamic>[]; // guard against unexpected shapes

    // Expecting a list of maps (already read via your backend). If it's ids only,
    // you must fetch lines first. This code assumes maps are present.
    _lines = list.whereType<Map<String, dynamic>>().map((line) {
      final prod = line['product_id'];
      final uom = line['product_uom_id'];
      return {
        'line_id'       : _toId(line['id']),
        'product_id'    : _toId(prod),
        'product_uom_id': _toId(uom) ?? 1,
        'quantity'      : _toDouble(line['quantity'], def: 0),
        'product_name'  : _toName(prod),
        'isNew'         : false,
      };
    }).toList();
  }

  Future<void> fetchProducts() async {
    try {
      final body = {
        "jsonrpc": "2.0",
        "params": {
          "model": "product.product",
          "fields": ["name","id","sale_ok","list_price","product_tmpl_id","qty_available","default_code","type"],
          "domain": [
            "&",
            ["sale_ok", "=", true],
            ["type", "in", ["consu", "product"]],
          ],
          "sudo": 1,
          "limit": 6000,
        },
      };

      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final ok = data is Map && data['result'] != null && data['result']['status'] == 200;

      if (!ok) {
        setState(() => _loading = false);
        _show('Failed to load products');
        return;
      }

      final list = List<Map<String, dynamic>>.from(data['result']['response'] as List);
      // de-dupe by id
      final byId = <int, Map<String, dynamic>>{};
      for (final p in list) {
        final id = _toId(p['id']);
        if (id != null) byId[id] = p;
      }
      final deduped = byId.values.toList()
        ..sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));

      setState(() {
        _products
          ..clear()
          ..addAll(deduped);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _show('Error: $e');
    }
  }

  void _addNewLine() {
    setState(() {
      _lines.add({
        'line_id'       : null,
        'product_id'    : null,
        'product_uom_id': 1,
        'quantity'      : 1.0,
        'product_name'  : '',
        'isNew'         : true,
      });
    });
  }

  void _removeLine(int index) {
    setState(() {
      if (_lines[index]['isNew'] == true) {
        _lines.removeAt(index);
      } else {
        _lines[index]['toDelete'] = true;
      }
    });
  }

  Future<void> _submitChanges() async {
    setState(() => _loading = true);
    final List lineIds = [];

    for (final line in _lines) {
      final int? lineId = line['line_id'] as int?;
      final bool toDelete = line['toDelete'] == true;
      final bool isNew = line['isNew'] == true;
      final int? productId = line['product_id'] as int?;
      final int productUomId = (line['product_uom_id'] as int?) ?? 1;
      final double qty = _toDouble(line['quantity'], def: 0);

      if (toDelete && lineId != null) {
        lineIds.add([3, lineId]);
      } else if (isNew && productId != null) {
        lineIds.add([0, 0, {
          "product_id": productId,
          "product_uom_id": productUomId,
          "quantity": qty,
        }]);
      } else if (lineId != null) {
        lineIds.add([1, lineId, {
          "product_uom_id": productUomId,
          "quantity": qty,
        }]);
      }
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": widget.model,
        "domain": [
          ["id", "=", widget.request["id"]]
        ],
        "method": "update",
        "dict": {
          "employee_id": widget.employeeId,
          "line_ids": lineIds,
        }
      }
    };

    try {
      final resp = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {"Content-Type": "application/json", "api_key": AppGlobals.apiKey},
        body: jsonEncode(body),
      );
      final data = jsonDecode(resp.body);
      final success = data['result']?['success'] ?? false;
      if (success) {
        _show(tr("request_updated_successfully"));
        if (mounted) Navigator.pop(context, true);
      } else {
        _show('Failed: ${data['result']?['message'] ?? 'Unknown error'}');
      }
    } catch (e) {
      _show('Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final title = tr("edit_refill_request");
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: _lines.length,
              itemBuilder: (context, index) {
                final line = _lines[index];
                if (line['toDelete'] == true) return const SizedBox.shrink();

                final productsById = <int, Map<String, dynamic>>{
                  for (final p in _products) (_toId(p['id']) ?? -1): p,
                };

                final int? selectedId = line['product_id'] as int?;
                final String fallbackName = (line['product_name']?.toString().trim().isNotEmpty ?? false)
                    ? line['product_name'].toString()
                    : tr("selected_product");

                final items = productsById.entries
                    .where((e) => e.key != -1)
                    .map((e) => DropdownMenuItem<int>(
                  value: e.key,
                  child: Text((e.value['name'] ?? tr("unnamed")).toString()),
                ))
                    .toList();

                if (selectedId != null && !productsById.containsKey(selectedId)) {
                  items.insert(
                    0,
                    DropdownMenuItem<int>(
                      value: selectedId,
                      child: Text(fallbackName),
                    ),
                  );
                }

                final safeValue = (selectedId != null && items.any((i) => i.value == selectedId))
                    ? selectedId
                    : null;

                return Card(
                  margin: const EdgeInsets.all(8),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<int>(
                          value: safeValue,
                          decoration: InputDecoration(labelText: tr("product")),
                          items: items,
                          onChanged: line['isNew'] == true
                              ? (val) => setState(() {
                            line['product_id'] = val;
                            if (val != null) {
                              final p = productsById[val];
                              if (p != null) line['product_name'] = (p['name'] ?? '').toString();
                            }
                          })
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          initialValue: _toDouble(line['quantity']).toString(),
                          decoration: InputDecoration(labelText: tr("quantity")),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (val) => line['quantity'] =
                              double.tryParse(val.replaceAll(',', '.')) ?? 0.0,
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _removeLine(index),
                            tooltip: tr("delete"),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.add),
                  label: Text(tr("add_line")),
                  onPressed: _addNewLine,
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: Text(tr("submit")),
                  onPressed: _submitChanges,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
