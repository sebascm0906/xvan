import 'dart:typed_data';
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_serviceStatic.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  _InventoryScreenState createState() => _InventoryScreenState();
}

enum SortBy { product, quantity, price, subtotal, expirySoonest, expiryLatest }

class _InventoryScreenState extends State<InventoryScreen> {
  final String apiUrl = "${AppGlobals.baseUrl}api/stock_quant";
  List<dynamic> inventory = [];

  // Sorting state
  SortBy _sortBy = SortBy.product;
  bool _ascending = true;

  @override
  void initState() {
    super.initState();
    fetchInventory(warehouseId: GlobalUser.warehouse_id);
  }

  Future<void> fetchInventoryALL() async {
    final requestBody = jsonEncode({
      "jsonrpc": "2.0",
      "method": "call",
      "params": {},
      "id": null
    });

    try {
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {"Content-Type": "application/json", "Accept": "application/json"},
        body: utf8.encode(requestBody),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final payload = (data["result"]?["result"]) ?? data["result"];
        if (payload != null && payload["status"] == "success") {
          setState(() {
            inventory = payload["data"];
            _applySort();
          });
        } else {
          throw Exception("API Error");
        }
      } else {
        throw Exception("Failed to fetch inventory");
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("Error: ${e.toString()}"),
        backgroundColor: Colors.red,
      ));
    }
  }

  Future<void> fetchInventory({int? warehouseId}) async {
    final url = Uri.parse(apiUrl);
    final requestBody = jsonEncode({
      "jsonrpc": "2.0",
      "method": "call",
      "params": warehouseId != null ? {"warehouse_id": warehouseId} : {},
      "id": null
    });

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json", "Accept": "application/json"},
        body: requestBody,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final payload = (data["result"]?["result"]) ?? data["result"];
        if (payload != null && payload["status"] == "success") {
          setState(() {
            inventory = payload["data"];
            _applySort();
          });
        } else {
          throw Exception("API Error");
        }
      } else {
        throw Exception(tr("error_fetching_inventory"));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("${tr("error")}: ${e.toString()}"),
        backgroundColor: Colors.red,
      ));
    }
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  int? _daysLeft(DateTime? d) {
    if (d == null) return null;
    final today = DateTime.now();
    return d.difference(DateTime(today.year, today.month, today.day)).inDays;
  }

  Widget _expiryBadge(dynamic expiryRaw) {
    final expiry = _parseDate(expiryRaw);
    final days = _daysLeft(expiry);

    String label;
    Color bg;
    Color fg = Colors.white;

    if (expiry == null) {
      label = tr("no_expiry");
      bg = Colors.grey;
      fg = Colors.white;
    } else if (days! < 0) {
      label = tr("expired");
      bg = Colors.red;
    } else if (days <= 30) {
      label = "${tr("expiry")}: ${DateFormat('yyyy-MM-dd', 'en_US').format(expiry)} (${days}d)";
      bg = Colors.orange;
    } else {
      label = "${tr("expiry")}: ${DateFormat('yyyy-MM-dd', 'en_US').format(expiry)} (${days}d)";
      bg = Colors.green;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 12)),
    );
  }

  // ---- Sorting ----
  void _applySort() {
    int cmpNum(num a, num b) => a.compareTo(b);
    int cmpStr(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

    int compare(Map a, Map b) {
      final nameA = (a["product_name"] is Map)
          ? (a["product_name"]["en_US"] ?? a["product_name"].toString())
          : a["product_name"]?.toString() ?? "";
      final nameB = (b["product_name"] is Map)
          ? (b["product_name"]["en_US"] ?? b["product_name"].toString())
          : b["product_name"]?.toString() ?? "";

      final qtyA = (a["on_hand_quantity"] ?? 0) * 1.0;
      final qtyB = (b["on_hand_quantity"] ?? 0) * 1.0;

      final priceA = (a["sales_price"] ?? 0) * 1.0;
      final priceB = (b["sales_price"] ?? 0) * 1.0;

      final subA = qtyA * priceA;
      final subB = qtyB * priceB;

      final expA = _parseDate(a["expiry_date"]);
      final expB = _parseDate(b["expiry_date"]);

      int r = 0;
      switch (_sortBy) {
        case SortBy.product:
          r = cmpStr(nameA, nameB);
          break;
        case SortBy.quantity:
          r = cmpNum(qtyA, qtyB);
          break;
        case SortBy.price:
          r = cmpNum(priceA, priceB);
          break;
        case SortBy.subtotal:
          r = cmpNum(subA, subB);
          break;
        case SortBy.expirySoonest:
        // nulls last
          if (expA == null && expB == null) {
            r = 0;
          } else if (expA == null) r = 1;
          else if (expB == null) r = -1;
          else r = expA.compareTo(expB);
          break;
        case SortBy.expiryLatest:
          if (expA == null && expB == null) {
            r = 0;
          } else if (expA == null) r = 1;
          else if (expB == null) r = -1;
          else r = expB.compareTo(expA);
          break;
      }
      return _ascending ? r : -r;
    }

    inventory.sort((a, b) => compare(a as Map, b as Map));
  }

  @override
  Widget build(BuildContext context) {
    final NumberFormat currencyFormatter =
    NumberFormat.currency(locale: 'en_US', symbol: '', decimalDigits: 2);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        foregroundColor: Colors.white,
        title: Text(tr("on_hand_inventory")),
        backgroundColor: AppGlobals.primaryColor,
        actions: [
          // Sort controls
          DropdownButtonHideUnderline(
            child: DropdownButton<SortBy>(
              value: _sortBy,
              icon: const Icon(Icons.sort, color: Colors.white),
              dropdownColor: Colors.white,
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _sortBy = v;
                  _applySort();
                });
              },
              items: [
                DropdownMenuItem(value: SortBy.product, child: Text(tr("sort_product"))),
                DropdownMenuItem(value: SortBy.quantity, child: Text(tr("sort_quantity"))),
                DropdownMenuItem(value: SortBy.price, child: Text(tr("sort_price"))),
                DropdownMenuItem(value: SortBy.subtotal, child: Text(tr("sort_subtotal"))),
                DropdownMenuItem(value: SortBy.expirySoonest, child: Text(tr("sort_expiry_soonest"))),
                DropdownMenuItem(value: SortBy.expiryLatest, child: Text(tr("sort_expiry_latest"))),
              ],
            ),
          ),
          IconButton(
            tooltip: _ascending ? tr("ascending") : tr("descending"),
            icon: Icon(_ascending ? Icons.arrow_upward : Icons.arrow_downward, color: Colors.white),
            onPressed: () {
              setState(() {
                _ascending = !_ascending;
                _applySort();
              });
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => fetchInventory(warehouseId: GlobalUser.warehouse_id),
        child: inventory.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            Center(
              child: Text(
                tr("no_inventory_data"),
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ),
          ],
        )
            : Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                itemCount: inventory.length,
                itemBuilder: (context, index) {
                  final item = inventory[index];
                  final productName = item["product_name"] is Map
                      ? item["product_name"]["en_US"] ?? item["product_name"].toString()
                      : item["product_name"].toString();
                  final warehouse = item["warehouse_name"];
                  final quantity = (item["on_hand_quantity"] ?? 0) * 1.0;
                  final salesPrice = (item["sales_price"] ?? 0) * 1.0;
                  final subtotal = quantity * salesPrice;
                  final expiryRaw = item["expiry_date"];

                  return Card(
                    elevation: 3,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: FutureBuilder<Uint8List>(
                                  future: OdooServiceStatic().fetchImageBytes(
                                    '${AppGlobals.baseUrl}web/image/product.product/${item["product_id"]}/image_1920',
                                  ),
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState == ConnectionState.waiting) {
                                      return const SizedBox(
                                        width: 50,
                                        height: 50,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      );
                                    } else if (snapshot.hasData) {
                                      return Image.memory(
                                        snapshot.data!,
                                        width: 50,
                                        height: 50,
                                        fit: BoxFit.cover,
                                      );
                                    } else {
                                      return const Icon(Icons.image_not_supported, size: 50);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      productName,
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "${tr("warehouse")}: $warehouse",
                                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "$quantity",
                                    style: const TextStyle(
                                      fontSize: 18,
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    tr("on_hand"),
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _expiryBadge(expiryRaw),
                            ],
                          ),
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("${tr("sales_price")}: ${currencyFormatter.format(salesPrice)}"),
                              Text("${tr("subtotal")}: ${currencyFormatter.format(subtotal)}"),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                "${tr("total_inventory_value")}: ${currencyFormatter.format(_calculateTotalInventoryValue())}",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppGlobals.primaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _calculateTotalInventoryValue() {
    double total = 0;
    for (var item in inventory) {
      final quantity = (item["on_hand_quantity"] ?? 0) * 1.0;
      final salesPrice = (item["sales_price"] ?? 0) * 1.0;
      total += quantity * salesPrice;
    }
    return total;
  }
}
