import 'dart:convert';
import 'dart:typed_data';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_serviceStatic.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/widgets/CollapsibleStockInfo.dart';

class VanRefillRequestScreen extends StatefulWidget {
  const VanRefillRequestScreen({super.key});

  @override
  State<VanRefillRequestScreen> createState() => _VanRefillRequestScreenState();
}

class _VanRefillRequestScreenState extends State<VanRefillRequestScreen> {
  final List<Map<String, dynamic>> _products = [];
  final List<Map<String, dynamic>> _selectedLines = []; // {product_id, product_uom_id, quantity}
  final Map<int, Uint8List> _imageCache = {};
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  bool _showOnlyAvailable = true;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  Future<void> _fetchProducts() async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "product.product",
        "fields": ["name", "id", "sale_ok", "list_price", "product_tmpl_id", "qty_available", "default_code"],
        "domain": [["sale_ok", "=", "True"]],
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
    setState(() {
      _products.clear();
      if (data['result'] != null && data['result']['status'] == 200) {
        _products.addAll(List<Map<String, dynamic>>.from(data['result']['response']));
        _products.sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));
      }
      _isLoading = false;
    });
  }

  Future<Uint8List> _getCachedImage(int productId) async {
    if (_imageCache.containsKey(productId)) return _imageCache[productId]!;
    final bytes = await OdooServiceStatic().fetchImageBytes(
      '${AppGlobals.baseUrl}web/image/product.product/$productId/image_1920',
    );
    _imageCache[productId] = bytes;
    return bytes;
  }

  int _selectedQty(int productId) {
    final idx = _selectedLines.indexWhere((e) => e['product_id'] == productId);
    if (idx == -1) return 0;
    return _selectedLines[idx]['quantity'] as int;
  }

  void _setQty(int productId, int qty) {
    final idx = _selectedLines.indexWhere((e) => e['product_id'] == productId);
    if (qty <= 0) {
      if (idx != -1) setState(() => _selectedLines.removeAt(idx));
      return;
    }
    if (idx == -1) {
      setState(() => _selectedLines.add({"product_id": productId, "product_uom_id": 1, "quantity": qty}));
    } else {
      setState(() => _selectedLines[idx]['quantity'] = qty);
    }
  }

  void _updateQty(int productId, int delta) {
    final current = _selectedQty(productId);
    _setQty(productId, current + delta);
  }

  void _addOrEditProductLine(Map<String, dynamic> product, {int? indexToEdit}) {
    int quantity = indexToEdit != null
        ? _selectedLines[indexToEdit]['quantity']
        : (_selectedQty(product['id']) == 0 ? 1 : _selectedQty(product['id']));
    final TextEditingController qtyController = TextEditingController(text: quantity.toString());
    final code = (product['default_code'] ?? '').toString();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            double unitPrice = (product['list_price'] ?? 0) * 1.0;
            double totalPrice = unitPrice * quantity;
            int onHand = product['qty_available']?.toInt() ?? 0;

            return AlertDialog(
              title: Text(
                '${indexToEdit != null ? tr("edit") : tr("add")} ${product['name']}${code.isNotEmpty ? " [$code]" : ""}',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FutureBuilder<Uint8List>(
                      future: _getCachedImage(product['id']),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const SizedBox(width: 200, height: 200, child: Center(child: CircularProgressIndicator()));
                        } else if (snapshot.hasData) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(snapshot.data!, width: 200, height: 200, fit: BoxFit.cover),
                          );
                        } else {
                          return const Icon(Icons.image, size: 100);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Slider(
                      value: quantity.toDouble().clamp(1, 500),
                      min: 1,
                      max: 500,
                      divisions: 499,
                      label: quantity.toString(),
                      onChanged: (val) {
                        setDialogState(() {
                          quantity = val.toInt();
                          qtyController.text = quantity.toString();
                        });
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: quantity > 1
                              ? () {
                            setDialogState(() {
                              quantity--;
                              qtyController.text = quantity.toString();
                            });
                          }
                              : null,
                        ),
                        SizedBox(
                          width: 64,
                          child: TextField(
                            controller: qtyController,
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(isDense: true),
                            onChanged: (val) {
                              final parsed = int.tryParse(val);
                              if (parsed != null && parsed > 0) {
                                setDialogState(() => quantity = parsed);
                              }
                            },
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () {
                            setDialogState(() {
                              quantity++;
                              qtyController.text = quantity.toString();
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text("${tr("unit_price")}: ${unitPrice.toStringAsFixed(2)} SAR"),
                    Text("${tr("amount")}: ${totalPrice.toStringAsFixed(2)} SAR"),
                    Text("${tr("on_hand")}: $onHand"),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('cancel'))),
                ElevatedButton(
                  onPressed: () {
                    final idx = _selectedLines.indexWhere((e) => e['product_id'] == product['id']);
                    final line = {
                      "product_id": product['id'],
                      "product_uom_id": 1,
                      "quantity": quantity,
                    };
                    setState(() {
                      if (indexToEdit != null) {
                        _selectedLines[indexToEdit] = line;
                      } else if (idx != -1) {
                        _selectedLines[idx] = line; // overwrite
                      } else {
                        _selectedLines.add(line);
                      }
                    });
                    Navigator.pop(context);
                  },
                  child: Text(indexToEdit != null ? tr("save") : tr("add")),
                ),
              ],
            );
          },
        );
      },
    );
  }

  double _calculateTotalValue() {
    double total = 0;
    for (var line in _selectedLines) {
      final product = _products.firstWhere((p) => p['id'] == line['product_id'], orElse: () => {});
      final unitPrice = product['list_price'] ?? 0;
      total += unitPrice * (line['quantity'] as int);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final filteredProducts = _products.where((p) {
      final query = _searchController.text.trim().toLowerCase();
      final name = (p['name'] ?? '').toString().toLowerCase();
      final code = (p['default_code'] ?? '').toString().toLowerCase();

      final matchesSearch = query.isEmpty || name.contains(query) || code.contains(query);
      final hasStock = !_showOnlyAvailable || (p['qty_available'] ?? 0) > 0;
      return matchesSearch && hasStock;
    }).toList();

    final totalQty = _selectedLines.fold<int>(0, (s, e) => s + (e['quantity'] as int));

    return Scaffold(
      appBar: AppBar(
        title: Text(tr("refill_stock")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          // Stock Info
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: CollapsibleStockInfo(
              currentValue: GlobalUser.stock_current_value!,
              limitValue: GlobalUser.stock_value_limit!,
              title: tr("stock_usage"),
              currentLabel: tr("current_stock_value"),
              limitLabel: tr("stock_value_limit"),
            ),
          ),

          // Search + Toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: tr("search_product"),
                hintText: "Name or Code",
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _showOnlyAvailable ? tr("showing_in_stock") : tr("showing_all_products"),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
                Switch(
                  value: _showOnlyAvailable,
                  onChanged: (val) => setState(() => _showOnlyAvailable = val),
                  activeColor: AppGlobals.primaryColor,
                ),
              ],
            ),
          ),

          // Product List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              itemCount: filteredProducts.length,
              itemBuilder: (context, i) {
                final product = filteredProducts[i];
                final pid = product['id'] as int;
                final selQty = _selectedQty(pid);
                final code = (product['default_code'] ?? '').toString();

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  elevation: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _addOrEditProductLine(product),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FutureBuilder<Uint8List>(
                            future: _getCachedImage(pid),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState == ConnectionState.waiting) {
                                return const SizedBox(width: 100, height: 100, child: Center(child: CircularProgressIndicator()));
                              } else if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(snapshot.data!, width: 100, height: 100, fit: BoxFit.cover),
                                );
                              } else {
                                return const Icon(Icons.image, size: 100);
                              }
                            },
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        product['name'],
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (selQty > 0)
                                      Container(
                                        margin: const EdgeInsets.only(left: 8),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppGlobals.primaryColor.withOpacity(.12),
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(color: AppGlobals.primaryColor),
                                        ),
                                        child: Text(
                                          "x$selQty",
                                          style: TextStyle(color: AppGlobals.primaryColor, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                if (code.isNotEmpty)
                                  Text(
                                    code,
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                const SizedBox(height: 4),
                                Text("${tr("unit_price")}: ${product['list_price'] ?? 0} SAR"),
                                Text("${tr("on_hand")}: ${product['qty_available'] ?? 0}"),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    IconButton(
                                      tooltip: tr('decrease'),
                                      icon: const Icon(Icons.remove_circle_outline),
                                      onPressed: selQty > 0 ? () => _updateQty(pid, -1) : null,
                                    ),
                                    ElevatedButton(
                                      onPressed: () => _updateQty(pid, 1),
                                      child: Text(tr("add")),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Selected Items Panel (inline controls to reduce qty)
          if (_selectedLines.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr("selected_products_summary", namedArgs: {
                      "items": _selectedLines.length.toString(),
                      "qty": totalQty.toString(),
                    }),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _selectedLines.length,
                      separatorBuilder: (_, __) => const Divider(height: 8),
                      itemBuilder: (context, i) {
                        final line = _selectedLines[i];
                        final pid = line['product_id'] as int;
                        final qty = line['quantity'] as int;
                        final product = _products.firstWhere((p) => p['id'] == pid, orElse: () => {});
                        final name = (product['name'] ?? '').toString();
                        final price = (product['list_price'] ?? 0) * 1.0;
                        final lineTotal = price * qty;
                        final code = (product['default_code'] ?? '').toString();

                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    code.isNotEmpty ? '$name  [$code]' : name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  Text("${tr('unit_price')}: ${price.toStringAsFixed(2)} • ${tr('amount')}: ${lineTotal.toStringAsFixed(2)}"),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: tr('decrease'),
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () => _updateQty(pid, -1),
                            ),
                            Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                            IconButton(
                              tooltip: tr('increase'),
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () => _updateQty(pid, 1),
                            ),
                            IconButton(
                              tooltip: tr('remove'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _setQty(pid, 0),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr("total_refill_value", namedArgs: {"value": _calculateTotalValue().toStringAsFixed(2)}),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppGlobals.primaryColor),
                  ),
                ],
              ),
            ),
          ],

          // Big Save Button
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.save_outlined, size: 24),
                  label: Text(tr("save"), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  onPressed: _selectedLines.isEmpty ? null : _submitRequest,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppGlobals.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    elevation: 3,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitRequest() async {
    final double totalRequestValue = _calculateTotalValue();
    final double stockLimit = GlobalUser.stock_value_limit ?? 0;
    final double currentStock = GlobalUser.stock_current_value ?? 0;
    final double available = stockLimit - currentStock;

    if (totalRequestValue > available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "${tr('warning')}: ${tr('refill_limit_reached')}\n${tr('available')}: ${available.toStringAsFixed(2)} SAR",
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.refill.request",
        "method": "create",
        "dict": {
          "employee_id": GlobalUser.employeeId,
          "line_ids": _selectedLines.map((line) => [0, 0, line]).toList(),
        },
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {
        "Content-Type": "application/json",
        "api_key": AppGlobals.apiKey
      },
      body: jsonEncode(body),
    );

    final result = jsonDecode(response.body);
    if (response.statusCode == 200 && result['result'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("${tr('request_created')}: ID ${result['result']}")));
      setState(() => _selectedLines.clear());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr("failed_to_create_request"))));
    }
  }
}
