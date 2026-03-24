import 'dart:typed_data';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_serviceStatic.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class ProductSearchPage extends StatefulWidget {
  final List<Map<String, dynamic>> products;
  final int customerId;

  /// NEW: optional flag (default false). If true, do not check stock when adding.
  final bool is_qoutation;

  const ProductSearchPage({
    super.key,
    required this.products,
    required this.customerId,
    this.is_qoutation = false, // ← default false
  });

  @override
  State<ProductSearchPage> createState() => _ProductSearchPageState();
}

class _ProductSearchPageState extends State<ProductSearchPage> {
  final ScrollController _categoryScrollController = ScrollController();

  List<Map<String, dynamic>> filteredProducts = [];
  List<Map<String, dynamic>> allProducts = [];
  List<Map<String, dynamic>> selectedProducts = [];
  TextEditingController searchController = TextEditingController();
  double? minPrice;
  double? maxPrice;
  int? lastEditedProductId;

  int? selectedCategoryId;
  String? selectedCategoryName;
  int? currentParentId;

  List<dynamic> categories = [];
  bool isLoadingCategories = true;
  Map<String, Uint8List> imageCache = {};
  late int customerId;

  // ====== helpers (stock cap & utils) ======
  double _maxAvailable(Map<String, dynamic> p) {
    final a = p['lot_quantity'] ?? p['on_hand_quantity'] ?? p['available_quantity'] ?? 0;
    if (a is num) return a.toDouble();
    return double.tryParse(a.toString()) ?? 0.0;
  }

  bool _hasStock(Map<String, dynamic> p) => _maxAvailable(p) > 0;

  double _clampDouble(double v, double min, double max) =>
      v < min ? min : (v > max ? max : v);

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse((v ?? '').toString()) ?? 0.0;
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // Keep customer_price + price in sync across lists.
  void _setCustomerPriceEverywhere({
    required int productId,
    required double customerPrice,
  }) {
    // 1) Update product maps shown in lists (allProducts/filteredProducts share map refs).
    for (final p in allProducts) {
      if ((p["product_id"] as num).toInt() == productId) {
        p["customer_price"] = customerPrice;
        // If you want tax price to follow too (your backend currently sets same):
        if (p.containsKey("customer_price_with_tax")) {
          p["customer_price_with_tax"] = customerPrice;
        }
      }
    }

    // 2) Update selectedProducts (these are COPIES created with ...product).
    final idx = selectedProducts.indexWhere((p) => p["product_id"] == productId);
    if (idx >= 0) {
      selectedProducts[idx]["customer_price"] = customerPrice;
      selectedProducts[idx]["price"] = customerPrice; // THIS is what totals/subtotals should use.
      if (selectedProducts[idx].containsKey("customer_price_with_tax")) {
        selectedProducts[idx]["customer_price_with_tax"] = customerPrice;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    // If quotation → show all products (don’t hide zero stock).
    allProducts = widget.is_qoutation
        ? List<Map<String, dynamic>>.from(widget.products)
        : widget.products.where(_hasStock).toList();

    filteredProducts = List<Map<String, dynamic>>.from(allProducts);
    customerId = widget.customerId;
    fetchCategories();
  }

  Future<void> fetchCategories() async {
    if (!mounted) return;
    setState(() => isLoadingCategories = true);

    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {'Content-Type': 'application/json'};
    final params = {
      "model": "product.category",
      "sudo": 1,
      "limit": 2000,
      if (GlobalUser.isEmdadCompany)
        "domain": [
          ["complete_name", "ilike", "EDCO"]
        ],
    };
    final body = jsonEncode({"jsonrpc": "2.0", "params": params});

    try {
      final res = await http.post(url, headers: headers, body: body);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        categories = (data["result"] ?? []) as List<dynamic>;
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() => isLoadingCategories = false);
  }

  void filterProducts(String query) {
    query = query.toLowerCase();

    filteredProducts = allProducts.where((product) {
      final name = (product["product_name"] ?? "").toString().toLowerCase();
      final price = _toDouble(product["customer_price"] ?? product["default_sales_price"] ?? product["sales_price"] ?? 0);

      final matchesName = name.contains(query);

      bool matchesCategory = true;
      if (selectedCategoryId != null) {
        final fullPath = (product["full_category_path"] ?? "").toString();
        matchesCategory = fullPath.contains(selectedCategoryName ?? "");
      }

      bool matchesMin = true;
      if (minPrice != null) matchesMin = price >= minPrice!;
      bool matchesMax = true;
      if (maxPrice != null) matchesMax = price <= maxPrice!;

      return matchesName && matchesCategory && matchesMin && matchesMax;
    }).toList();

    if (query.isNotEmpty) {
      categories = categories.map((cat) {
        final name = (cat["name"] ?? "").toString().toLowerCase();
        cat["visible_by_search"] = name.contains(query);
        return cat;
      }).toList();
    }

    setState(() {});
  }

  Future<void> _showProductDetailsDialog(Map<String, dynamic> product, int customerId) async {
    final imageUrl = '${AppGlobals.baseUrl}web/image/product.product/${product["product_id"]}/image_1920';
    final imageBytes = imageCache[imageUrl] ??
        await OdooServiceStatic().fetchImageBytes(imageUrl).then((bytes) {
          imageCache[imageUrl] = bytes;
          return bytes;
        });

    final existingIndex = selectedProducts.indexWhere((p) => p["product_id"] == product["product_id"]);
    final existingQty = existingIndex >= 0
        ? ((selectedProducts[existingIndex]["qty"] ?? 1) as num).toDouble()
        : 1.0;

    final maxQty = _maxAvailable(product);

    final qtyController = TextEditingController(
      text: (widget.is_qoutation
          ? (existingQty < 0 ? 0 : existingQty)
          : _clampDouble(existingQty, 0, maxQty > 0 ? maxQty : 1))
          .toString(),
    );

    final priceController = TextEditingController(text: (product["customer_price"] ?? 0).toString());

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: const EdgeInsets.all(16),
          content: StatefulBuilder(
            builder: (context, setState) {
              return SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (imageBytes != null)
                    Center(
                      child: GestureDetector(
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(imageBytes))),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(imageBytes, height: 150, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(product["product_name"] ?? "Unnamed",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  Text("${tr("price")}: ${priceController.text} MXN"),
                  Text("${tr("stock")}: $maxQty  •  ${tr("maximum")}"),
                  Text("${tr("category")}: ${product["full_category_path"] ?? "-"}"),
                  if (product["barcode"] != null) Text("${tr("barcode")}: ${product["barcode"]}"),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(tr("quantity"), style: const TextStyle(fontWeight: FontWeight.w600)),
                    Row(children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () {
                          final current = double.tryParse(qtyController.text) ?? 0;
                          final step = current > 1 ? 1.0 : _qtyStepSmall(product);
                          final next = widget.is_qoutation
                              ? (current - step).clamp(0, double.infinity)
                              : _clampDouble(current - step, 0, maxQty);
                          setState(() => qtyController.text = next.toString());
                        },
                      ),
                      SizedBox(
                        width: 48,
                        child: TextField(
                          controller: qtyController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(border: InputBorder.none),
                          onChanged: (_) {
                            final v = double.tryParse(qtyController.text) ?? 0;
                            final clamped = widget.is_qoutation
                                ? (v < 0 ? 0 : v)
                                : _clampDouble(v, 0, maxQty > 0 ? maxQty : 1);
                            if (clamped.toString() != qtyController.text) {
                              qtyController.text = clamped.toString();
                              qtyController.selection = TextSelection.fromPosition(
                                TextPosition(offset: qtyController.text.length),
                              );
                            }
                          },
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          final current = double.tryParse(qtyController.text) ?? 1;
                          final next = widget.is_qoutation
                              ? (current + 1)
                              : _clampDouble(current + 1, 1, maxQty);
                          setState(() => qtyController.text = next.toString());
                        },
                      ),
                    ]),
                  ]),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.price_change),
                    label: Text(tr("check_my_price")),
                    onPressed: () async {
                      await fetchAndSetProductPrice(
                        context: context,
                        qtyController: qtyController,
                        priceController: priceController,
                        selectedProduct: product,
                        customerId: customerId,
                        onSubtotalCalculated: (subtotal) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${tr("subtotal")}: ${subtotal.toStringAsFixed(2)} MXN')),
                          );
                        },
                      );
                      setState(() {});
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orangeAccent,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.check),
                      label: Text(tr("add")),
                      onPressed: () {
                        // If not quotation → block zero stock.
                        if (!widget.is_qoutation && maxQty <= 0) {
                          _toast(tr("out_of_stock"));
                          return;
                        }
                        final raw = double.tryParse(qtyController.text) ?? 0;
                        final qty = widget.is_qoutation
                            ? (raw < 0 ? 0 : raw)
                            : _clampDouble(raw, 0, maxQty);

                        final existingIndex = selectedProducts.indexWhere(
                                (p) => p["product_id"] == product["product_id"]);

                        if (existingIndex >= 0) {
                          selectedProducts[existingIndex]["qty"] = qty;

                          // If price was re-fetched, make sure the selected line uses it too.
                          final fallbackPrice = (product["customer_price"] is num)
                              ? (product["customer_price"] as num).toDouble()
                              : double.tryParse((product["customer_price"] ?? 0).toString()) ?? 0.0;
                          final newPrice = double.tryParse(priceController.text) ?? fallbackPrice;

                          selectedProducts[existingIndex]["customer_price"] = newPrice;
                          selectedProducts[existingIndex]["price"] = newPrice;
                        } else {
                          selectedProducts.add({
                            ...product,
                            "qty": qty,
                            "price": _toDouble(product["customer_price"] ?? product["default_sales_price"] ?? product["sales_price"] ?? 0),
                            "image_bytes": imageBytes,
                          });
                        }
                        Navigator.of(context).pop();
                        setState(() {
                          lastEditedProductId = product["product_id"];
                          filteredProducts = List<Map<String, dynamic>>.from(filteredProducts);
                        });
                        Future.delayed(const Duration(seconds: 2), () {
                          if (mounted) setState(() => lastEditedProductId = null);
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppGlobals.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
        );
      },
    );
  }

  Future<double> fetchAndSetProductPrice({
    required BuildContext context,
    required TextEditingController qtyController,
    required TextEditingController priceController,
    required Map selectedProduct,
    required int customerId,
    required void Function(double subtotal) onSubtotalCalculated,
  }) async {
    final qty = double.tryParse(qtyController.text) ?? 0;

    final response = await http.post(
      Uri.parse('${AppGlobals.baseUrl}get_product_price'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "product_id": selectedProduct["product_id"],
          "qty": qty,
          "partner_id": customerId,
        },
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['result']?['price'] != null) {
        final price = (data['result']['price'] as num).toDouble();
        priceController.text = price.toString();

        // IMPORTANT:
        // - product list uses `customer_price`
        // - totals/subtotals use `price`
        // If you only change the controller text, your UI will *look* updated,
        // but calculations will keep using the old `price`.
        final productId = (selectedProduct["product_id"] as num).toInt();
        selectedProduct["customer_price"] = price;
        selectedProduct["price"] = price;
        _setCustomerPriceEverywhere(productId: productId, customerPrice: price);

        final subtotal = qty * price;
        onSubtotalCalculated(subtotal);
        return subtotal;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['error']?.toString() ?? 'Unknown error')),
        );
      }
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr("failed_to_fetch_price"))));
    }
    return -1;
  }

  void updateQty(Map<String, dynamic> product, int change) {
    double maxQty = _maxAvailable(product);

    if (widget.is_qoutation) {
      maxQty = 100000;
    }

    // If not quotation → enforce stock checks.
    if (!widget.is_qoutation && change > 0 && maxQty <= 0) {
      _toast(tr("out_of_stock"));
      return;
    }

    final i = selectedProducts.indexWhere((p) => p["product_id"] == product["product_id"]);
    final stepSmall = _qtyStepSmall(product);

    if (i >= 0) {
      final current = ((selectedProducts[i]["qty"] ?? 1) as num).toDouble();
      final delta = (change < 0)
          ? (current > 1 ? -1.0 : -stepSmall)
          : 1.0;

      final newQty = widget.is_qoutation
          ? (current + delta).clamp(0, 1e9) // no stock cap
          : _clampDouble(current + delta, 0, maxQty);

      if (newQty == 0) {
        selectedProducts.removeAt(i);
      } else {
        selectedProducts[i]["qty"] = newQty;
      }
    } else if (change > 0) {
      selectedProducts.add({
        ...product,
        "qty": widget.is_qoutation ? 1.0 : _clampDouble(1.0, 1, maxQty),
        "price": _toDouble(product["customer_price"] ?? product["default_sales_price"] ?? product["sales_price"] ?? 0),
        "image_bytes": imageCache['${AppGlobals.baseUrl}web/image/product.product/${product["product_id"]}/image_1920'],
      });
    }

    setState(() {
      lastEditedProductId = product["product_id"];
      filteredProducts = List<Map<String, dynamic>>.from(filteredProducts);
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => lastEditedProductId = null);
    });
  }

  void toggleProductSelection(Map<String, dynamic> product) async {
    final index = selectedProducts.indexWhere((p) => p["product_id"] == product["product_id"]);
    final maxQty = _maxAvailable(product);

    if (index >= 0) {
      selectedProducts.removeAt(index);
    } else {
      // If not quotation → block zero stock.
      if (!widget.is_qoutation && maxQty <= 0) {
        _toast(tr("out_of_stock"));
        return;
      }
      final imageUrl = '${AppGlobals.baseUrl}web/image/product.product/${product["product_id"]}/image_1920';
      Uint8List imageBytes =
          imageCache[imageUrl] ?? await OdooServiceStatic().fetchImageBytes(imageUrl);
      imageCache[imageUrl] = imageBytes;

      // Initial qty:
      final initQty = widget.is_qoutation
          ? _qtyStepSmall(product) // allow starting below 1 if needed
          : _clampDouble(_qtyStepSmall(product), 0, maxQty);

      selectedProducts.add({
        ...product,
        "qty": initQty,
        "price": _toDouble(product["customer_price"] ?? product["default_sales_price"] ?? product["sales_price"] ?? 0),
        "image_bytes": imageBytes,
      });
    }
    setState(() {});
  }

  List<dynamic> get displayedCategories {
    if (searchController.text.isNotEmpty) {
      return categories.where((cat) => cat["visible_by_search"] == true).toList();
    }
    if (currentParentId == null) {
      return categories.where((cat) => cat['parent_id'] == false).toList();
    } else {
      return categories.where((cat) => cat['parent_id'] != false && cat['parent_id'][0] == currentParentId).toList();
    }
  }

  void filterByCategory(int? categoryId, String? categoryName) {
    setState(() {
      currentParentId = categoryId;
      selectedCategoryId = categoryId;
      selectedCategoryName = categoryName;
    });
    filterProducts(searchController.text);
  }

  void goBack() {
    if (currentParentId == null) return;

    final currentCategory = categories.firstWhere((cat) => cat['id'] == currentParentId, orElse: () => {});
    final parent = currentCategory['parent_id'];

    if (parent == false) {
      setState(() {
        currentParentId = null;
        selectedCategoryId = null;
        selectedCategoryName = null;
      });
    } else {
      final parentCategory = categories.firstWhere((cat) => cat['id'] == parent[0], orElse: () => {});
      setState(() {
        currentParentId = parent[0];
        selectedCategoryId = parent[0];
        selectedCategoryName = parentCategory['name'];
      });
    }
    filterProducts(searchController.text);
  }

  List<Widget> buildBreadcrumbWidgets() {
    List<Widget> breadcrumbs = [];
    breadcrumbs.add(
      GestureDetector(
        onTap: () {
          setState(() {
            currentParentId = null;
            selectedCategoryId = null;
            selectedCategoryName = null;
          });
          filterProducts(searchController.text);
        },
        child: const Text('Home', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.w600)),
      ),
    );

    int? currentId = currentParentId;
    List<Map<String, dynamic>> trail = [];

    while (currentId != null) {
      final category = categories.firstWhere((cat) => cat['id'] == currentId, orElse: () => {});
      if (category.isEmpty) break;
      trail.insert(0, category);
      currentId = category['parent_id'] == false ? null : category['parent_id'][0];
    }

    for (var cat in trail) {
      final isCurrent = cat['id'] == currentParentId;
      breadcrumbs.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text('»', style: TextStyle(color: Colors.grey[600])),
      ));
      breadcrumbs.add(
        GestureDetector(
          onTap: () {
            setState(() {
              currentParentId = cat['id'];
              selectedCategoryId = cat['id'];
              selectedCategoryName = cat['name'];
            });
            filterProducts(searchController.text);
          },
          child: Text(
            cat['name'],
            style: TextStyle(
              color: isCurrent ? AppGlobals.primaryColor : Colors.blue,
              fontWeight: FontWeight.w700,
              decoration: isCurrent ? TextDecoration.underline : TextDecoration.none,
            ),
          ),
        ),
      );
    }
    return breadcrumbs;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(tr("search_product"), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            Builder(
              builder: (_) {
                double total = 0;
                for (var p in selectedProducts) {
                  final price = _toDouble(p["price"] ?? p["customer_price"] ?? 0);
                  final qty = _toDouble(p["qty"] ?? 0);
                  total += price * qty;
                }
                return Text(
                  "${total.toStringAsFixed(2)} MXN",
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                );
              },
            ),
          ],
        ),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // search & filters
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: tr("search_by_name"),
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: filterProducts,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        style: const TextStyle(fontSize: 12),
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: tr("min_price")),
                        onChanged: (val) {
                          minPrice = double.tryParse(val);
                          filterProducts(searchController.text);
                        },
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: TextField(
                        style: const TextStyle(fontSize: 12),
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: tr("max_price")),
                        onChanged: (val) {
                          maxPrice = double.tryParse(val);
                          filterProducts(searchController.text);
                        },
                      ),
                    ),
                  ],
                ),
                if (selectedCategoryId != null || minPrice != null || maxPrice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                selectedCategoryId = null;
                                selectedCategoryName = null;
                                currentParentId = null;
                                minPrice = null;
                                maxPrice = null;
                                searchController.clear();
                                categories = categories.map((cat) {
                                  cat["visible_by_search"] = null;
                                  return cat;
                                }).toList();
                              });
                              filterProducts('');
                            },
                            icon: const Icon(Icons.clear),
                            label: Text(tr("clear_filters")),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade100,
                              foregroundColor: Colors.red.shade800,
                            ),
                          ),
                          if (currentParentId != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              child: ElevatedButton.icon(
                                onPressed: goBack,
                                icon: const Icon(Icons.arrow_back),
                                label: Text(tr("back")),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.grey.shade300,
                                  foregroundColor: Colors.black,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          if (categories.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                child: Wrap(key: ValueKey(currentParentId), children: buildBreadcrumbWidgets()),
              ),
            ),

          if (!isLoadingCategories)
            SizedBox(
              height: 50,
              child: ListView.builder(
                controller: _categoryScrollController,
                scrollDirection: Axis.horizontal,
                itemCount: displayedCategories.length,
                itemBuilder: (context, index) {
                  final category = displayedCategories[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: ChoiceChip(
                      avatar: selectedCategoryId == category['id']
                          ? const Icon(Icons.check, size: 18, color: Colors.white)
                          : null,
                      label: Text(
                        category['name'],
                        style: TextStyle(
                          color: selectedCategoryId == category['id'] ? Colors.white : Colors.black,
                        ),
                      ),
                      selected: selectedCategoryId == category['id'],
                      selectedColor: AppGlobals.primaryColor,
                      backgroundColor: Colors.grey.shade300,
                      onSelected: (_) => filterByCategory(category['id'], category['name']),
                    ),
                  );
                },
              ),
            ),
          if (isLoadingCategories)
            const Padding(
              padding: EdgeInsets.all(12.0),
              child: CircularProgressIndicator(),
            ),

          Expanded(
            child: filteredProducts.isEmpty
                ? Center(child: Text(tr("no_products_to_show_in") + (GlobalUser.warehouse_name ?? "")))
                : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: filteredProducts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: itemBuilder_products,
            ),
          ),
        ],
      ),
      bottomNavigationBar: selectedProducts.isNotEmpty
          ? Padding(
        padding: const EdgeInsets.all(12.0),
        child: ElevatedButton.icon(
          icon: const Icon(Icons.check),
          label: Text(tr("confirm_selection")),
          onPressed: () {
            for (final p in selectedProducts) {
              final maxQty = _maxAvailable(p);
              final raw = ((p["qty"] ?? _qtyStepSmall(p)) as num).toDouble();

              // If quotation → no upper cap; else cap to stock.
              p["qty"] = widget.is_qoutation
                  ? (raw < 0 ? 0 : raw)
                  : _clampDouble(raw, 0, maxQty > 0 ? maxQty : 0);
            }
            Navigator.pop(context, selectedProducts);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppGlobals.primaryColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            minimumSize: const Size.fromHeight(77),
          ),
        ),
      )
          : null,
    );
  }

  Future<Uint8List> _loadImage(String imageUrl) async {
    if (imageCache.containsKey(imageUrl)) return imageCache[imageUrl]!;
    Uint8List bytes = await OdooServiceStatic().fetchImageBytes(imageUrl);
    imageCache[imageUrl] = bytes;
    return bytes;
  }

  Widget itemBuilder_products(BuildContext context, int index) {
    final product = filteredProducts[index];
    final productId = product["product_id"];
    final selectedIndex = selectedProducts.indexWhere((p) => p["product_id"] == productId);
    final isSelected = selectedIndex != -1;
    final selectedProduct = isSelected ? selectedProducts[selectedIndex] : {};
    final selectedQty = isSelected ? ((selectedProduct["qty"] ?? 0) as num).toDouble() : 0.0;

    final maxQty = _maxAvailable(product);
    final imageUrl = '${AppGlobals.baseUrl}web/image/product.product/$productId/image_1920';

    return GestureDetector(
      onLongPress: () async {
        await _showProductDetailsDialog(product, customerId);
        setState(() {});
      },
      onTap: () {
        // If quotation → allow adding regardless of stock.
        if (!widget.is_qoutation) {
          if (maxQty <= 0) {
            _toast(tr("out_of_stock"));
            return;
          }

          if (!widget.is_qoutation) {
            if (selectedQty >= maxQty) {
              _toast(tr("maximum"));
              return;
            }
          }
        }
        updateQty(product, 1);
      },
      child: Card(
        key: ValueKey('${productId}_$selectedQty'),
        color: productId == lastEditedProductId ? Colors.yellow.shade100 : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: FutureBuilder<Uint8List>(
                  future: _loadImage(imageUrl),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        width: 80,
                        height: 80,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    } else if (snapshot.hasData) {
                      return Stack(children: [
                        Image.memory(snapshot.data!, width: 80, height: 80, fit: BoxFit.cover),
                        if (selectedQty > 0)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.redAccent,
                              child: Text(
                                '$selectedQty',
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ),
                          ),
                      ]);
                    } else {
                      return const Icon(Icons.broken_image, size: 80);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((product["product_name"] ?? "Unnamed").toString(),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(
                      child: Text(
                        "${tr("price")}: ${((_toDouble(product["customer_price"] ?? 0))).toStringAsFixed(2)} MXN",
                        softWrap: true,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        "${tr("price_with_tax")}: ${((_toDouble(product["customer_price_with_tax"] ?? 0))).toStringAsFixed(2)} MXN",
                        softWrap: true,
                        overflow: TextOverflow.fade,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ]),
                  Text("${tr("stock")}: $maxQty  •  ${tr("maximum")}"),
                  Text("${tr("lot_name")}: ${product["lot_name"] ?? "-"}"),
                  Text("${tr("category")}: ${(product["full_category_path"] ?? "").toString().replaceAll(")(", ">")}"),
                  if (product["barcode"] != null) Text("${tr("barcode")}: ${product["barcode"]}"),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton.icon(
                icon: const Icon(Icons.visibility),
                label: Text(tr("view")),
                onPressed: () async {
                  await _showProductDetailsDialog(product, customerId);
                  setState(() {});
                },
              ),
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: () => updateQty(product, -1),
              ),
              Text("$selectedQty", style: const TextStyle(fontSize: 16)),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: (!widget.is_qoutation && (selectedQty >= maxQty || maxQty <= 0))
                    ? null
                    : () => updateQty(product, 1),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  double _qtyStepSmall(Map<String, dynamic> p) {
    final raw = p['qty_step'] ?? p['decimal_step'] ?? 0.25;
    final v = (raw is num) ? raw.toDouble() : double.tryParse(raw.toString()) ?? 0.25;
    return v.clamp(0.01, 1.0);
  }
}
