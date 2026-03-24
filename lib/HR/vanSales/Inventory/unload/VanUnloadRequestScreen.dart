import 'dart:convert';
import 'dart:typed_data';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_serviceStatic.dart';
import 'package:xvanFieldOpt/HR/api/ProductService.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class VanUnloadRequestScreen extends StatefulWidget {
  const VanUnloadRequestScreen({super.key});

  @override
  State<VanUnloadRequestScreen> createState() => _VanUnloadRequestScreenState();
}

class _VanUnloadRequestScreenState extends State<VanUnloadRequestScreen> {
  List<Map<String, dynamic>> _products = [];
  final List<Map<String, dynamic>> _selectedLines = []; // {product_id, product_uom_id, quantity}
  final Map<int, Uint8List> _imageCache = {};
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  bool _showOnlyAvailable = true;

  @override
  void initState() {
    super.initState();
    _fetchProducts_get_onhand_products();
  }

  int _pid(Map<String, dynamic> p) => (p['id'] ?? p['product_id']) as int;
  String _pname(Map<String, dynamic> p) => (p['product_name'] ?? p['name'] ?? tr("unnamed_product")).toString();
  double _price(Map<String, dynamic> p) => ((p['list_price'] ?? 0) as num).toDouble();
  int _onHand(Map<String, dynamic> p) => ((p['quantity'] ?? p['qty_available'] ?? 0) as num).toInt();

  Future<void> _fetchProducts_get_onhand_products() async {
    setState(() => _isLoading = true);
    final products = await ProductService.fetchProducts_get_onhand_products(
      warehouseId: GlobalUser.warehouse_id,
      context: context,
    );
    products.sort((a, b) => _pname(a).compareTo(_pname(b)));
    setState(() {
      _products = products;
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

  double _calculateTotalValue() {
    double total = 0;
    for (var line in _selectedLines) {
      final product = _products.firstWhere((p) => _pid(p) == line['product_id'], orElse: () => {});
      final unitPrice = _price(product);
      total += unitPrice * (line['quantity'] as int);
    }
    return total;
  }

  void _addOrEditProductLine(Map<String, dynamic> product, {int? indexToEdit}) {
    final pid = _pid(product);
    int quantity = indexToEdit != null
        ? _selectedLines[indexToEdit]['quantity'] as int
        : (_selectedQty(pid) == 0 ? 1 : _selectedQty(pid));
    final TextEditingController qtyController = TextEditingController(text: quantity.toString());
    Uint8List? cachedImage;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            if (cachedImage == null) {
              _getCachedImage(pid).then((bytes) {
                if (mounted) setDialogState(() => cachedImage = bytes);
              });
            }
            final unitPrice = _price(product);
            final totalPrice = unitPrice * quantity;
            final onHand = _onHand(product);

            return AlertDialog(
              title: Text('${indexToEdit != null ? tr("edit") : tr("add")} ${_pname(product)}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (cachedImage == null)
                      const SizedBox(height: 120, width: 120, child: Center(child: CircularProgressIndicator()))
                    else
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(cachedImage!, height: 160, width: 160, fit: BoxFit.cover),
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
                            decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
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
                    Text('${tr("unit_price")}: ${unitPrice.toStringAsFixed(2)} SAR'),
                    Text('${tr("subtotal")}: ${totalPrice.toStringAsFixed(2)} SAR'),
                    Text('${tr("on_hand")}: $onHand'),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('cancel'))),
                ElevatedButton(
                  onPressed: () {
                    final line = {"product_id": pid, "product_uom_id": 1, "quantity": quantity};
                    setState(() {
                      if (indexToEdit != null) {
                        _selectedLines[indexToEdit] = line;
                      } else {
                        final existing = _selectedLines.indexWhere((e) => e['product_id'] == pid);
                        if (existing != -1) {
                          _selectedLines[existing] = line; // overwrite for clarity
                        } else {
                          _selectedLines.add(line);
                        }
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

  void _removeProductLine(int index) => setState(() => _selectedLines.removeAt(index));

  int get totalItems => _selectedLines.length;
  int get totalQuantity => _selectedLines.fold(0, (sum, item) => sum + (item['quantity'] as int));

  Future<void> _submitRequest() async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "sudo": 1,
        "model": "van.unload.request",
        "method": "create",
        "dict": {
          "employee_id": GlobalUser.employeeId,

          "destination_warehouse_id": GlobalUser.default_source_warehouse_id,
          "source_warehouse_id": GlobalUser.warehouse_id,
          "line_ids": _selectedLines.map((line) => [0, 0, line]).toList(),
        },
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {"Content-Type": "application/json",
        //"api_key": AppGlobals.apiKey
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

  @override
  Widget build(BuildContext context) {
    final filteredProducts = _products.where((p) {
      final matchesSearch = _searchController.text.isEmpty ||
          _pname(p).toLowerCase().contains(_searchController.text.toLowerCase());
      final hasStock = !_showOnlyAvailable || _onHand(p) > 0;
      return matchesSearch && hasStock;
    }).toList();

    final totalQty = totalQuantity;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr("unload_stock")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          // Title + Search
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr("select_products"), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(labelText: tr("search"), prefixIcon: const Icon(Icons.search)),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 6),
                Row(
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
              ],
            ),
          ),

          // Products
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              itemCount: filteredProducts.length,
              itemBuilder: (context, i) {
                final product = filteredProducts[i];
                final pid = _pid(product);
                final name = _pname(product);
                final price = _price(product);
                final onHand = _onHand(product);
                final selQty = _selectedQty(pid);

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  elevation: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _addOrEditProductLine(product),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FutureBuilder<Uint8List>(
                            future: _getCachedImage(pid),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState == ConnectionState.waiting) {
                                return const SizedBox(width: 90, height: 90, child: Center(child: CircularProgressIndicator()));
                              } else if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(snapshot.data!, width: 90, height: 90, fit: BoxFit.cover),
                                );
                              } else {
                                return const Icon(Icons.image, size: 90);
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
                                      child: Text(name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600)),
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
                                        child: Text("x$selQty",
                                            style: TextStyle(
                                              color: AppGlobals.primaryColor,
                                              fontWeight: FontWeight.bold,
                                            )),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text('${tr("unit_price")}: ${price.toStringAsFixed(2)} SAR'),
                                Text('${tr("stock")}: $onHand'),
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

          // Selected Panel
          if (_selectedLines.isNotEmpty)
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
                      "items": totalItems.toString(),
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
                        final product = _products.firstWhere((p) => _pid(p) == pid, orElse: () => {});
                        final name = _pname(product);
                        final price = _price(product);
                        final lineTotal = price * qty;

                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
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
                    '${tr("total_value")}: ${_calculateTotalValue().toStringAsFixed(2)} SAR',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppGlobals.primaryColor),
                  ),
                ],
              ),
            ),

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
}
