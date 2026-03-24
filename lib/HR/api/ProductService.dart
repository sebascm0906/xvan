import 'dart:convert';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ProductService {
  static Future<List<Map<String, dynamic>>> fetchProducts_get_onhand_products({
    required int? warehouseId,
    required BuildContext context,
  }) async {
    if (warehouseId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Warehouse ID is missing')),
      );
      return [];
    }

    try {
      final response = await http.post(
        Uri.parse('${AppGlobals.baseUrl}get_onhand_products'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "jsonrpc": "2.0",
          "params": {"warehouse_id": warehouseId},
        }),
      );

      final data = jsonDecode(response.body);
      if (data['result'] != null && data['result']['status'] == 200) {
        List<Map<String, dynamic>> products =
        List<Map<String, dynamic>>.from(data['result']['products']);
        products.sort((a, b) =>
            a['product_name'].toString().compareTo(b['product_name'].toString()));
        return products;
      } else {
        return [];
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to fetch products: $e')),
      );
      return [];
    }
  }

  /// NEW: includeZero controls whether zero/negative lots are included. Defaults to false.
  static Future<List<ProductWithLots>?> fetchProductsWithLots({
    required int warehouseId,
    required int customerId,
    bool includeZero = false, // <— added
  }) async {
    final Uri url =
    Uri.parse("${AppGlobals.baseUrl}api/stock_quant_with_customer_price");

    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "method": "call",
      "params": {
        "warehouse_id": warehouseId,
        "customer_id": customerId,
        "include_zero": includeZero, // <— pass through
      },
      "id": null,
    };

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData["result"]["status"] == "success") {
          final rawList = responseData["result"]["data"] as List;
          return rawList.map((item) => ProductWithLots.fromJson(item)).toList();
        }
      }
    } catch (e) {
      // keep minimal logging as per your style
      print("API Error: $e");
    }

    return null;
  }

  static Future<List<Map<String, dynamic>>?> fetchProducts_allx(int customeridNotused) async {
    final Uri url = Uri.parse("${AppGlobals.baseUrl}api/get_all_products_regardless_of_the_qty");
    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "method": "call",
      "params": {},
      "id": null,
    };

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData["result"]["status"] == "success") {
          return List<Map<String, dynamic>>.from(responseData["result"]["data"]);
        }
      }
    } catch (e) {
      print("Exception: $e");
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>?> fetchProductsWithCustomerPricex(int customerId) async {
    final Uri url = Uri.parse("${AppGlobals.baseUrl}api/get_all_products_with_customer_price");
    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "method": "call",
      "params": {"customer_id": customerId},
      "id": null,
    };

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData["result"] != null &&
            responseData["result"]["status"] == "success") {
          return List<Map<String, dynamic>>.from(responseData["result"]["data"]);
        }
      } else {
        print("HTTP Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Exception: $e");
    }
    return null;
  }
}

class ProductWithLots {
  final int productId;
  final int lot_id;
  final String lot_name;
  final String productName; // already localized & "name - CODE" from API
  final int warehouseId;
  final String warehouseName;
  final double defaultSalesPrice;
  final double originalPrice;        // NEW
  final double discountPercent;      // NEW
  final String barcode;
  final String shortCode;
  final String fullCategoryPath;
  final String default_code;         // keep for compatibility, map from short_code
  final double customerPrice;
  final double customer_price_with_tax;
  final double lot_quantity;
  final List<Lot> lots;

  ProductWithLots({
    required this.productId,
    required this.lot_id,
    required this.lot_name,
    required this.productName,
    required this.warehouseId,
    required this.warehouseName,
    required this.defaultSalesPrice,
    required this.originalPrice,
    required this.discountPercent,
    required this.barcode,
    required this.shortCode,
    required this.default_code,
    required this.fullCategoryPath,
    required this.customerPrice,
    required this.customer_price_with_tax,
    required this.lot_quantity,
    required this.lots,
  });

  factory ProductWithLots.fromJson(Map<String, dynamic> json) {
    return ProductWithLots(
      productId: json['product_id'],
      lot_id: json['lot_id'] ?? 0,
      lot_name: json['lot_name'] ?? '',
      lot_quantity: (json['lot_quantity'] ?? 0).toDouble(),
      // Backend now returns a final string (Arabic-or-English) already.
      productName: (json['product_name'] ?? '').toString(),
      warehouseId: json['warehouse_id'],
      warehouseName: json['warehouse_name'],
      defaultSalesPrice: (json['default_sales_price'] ?? 0).toDouble(),
      originalPrice: (json['original_price'] ?? 0).toDouble(),
      discountPercent: (json['discount_percent'] ?? 0).toDouble(),
      barcode: json['barcode'] ?? '',
      shortCode: json['short_code'] ?? '',
      // Map default_code for legacy use; API only returns short_code
      default_code: json['short_code'] ?? '',
      fullCategoryPath: json['full_category_path'] ?? '',
      customerPrice: (json['customer_price'] ?? 0).toDouble(),
      customer_price_with_tax: (json['customer_price_with_tax'] ?? 0).toDouble(),
      lots: (json['lots'] as List)
          .map((lotJson) => Lot.fromJson(lotJson))
          .toList(),
    );
  }
}

class Lot {
  final int lotId;
  final String lotName;
  final double quantity;

  Lot({required this.lotId, required this.lotName, required this.quantity});

  factory Lot.fromJson(Map<String, dynamic> json) {
    return Lot(
      lotId: json['lot_id'],
      lotName: json['lot_name'],
      quantity: (json['quantity'] ?? 0).toDouble(),
    );
  }
}
