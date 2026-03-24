import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

// TODO: replace with your real global user source
// class GlobalUser { static int employeeId = 123; }

// --- Model ---
class CustomerInventory {
  final int id;
  final String customerName;
  final String productName;
  double qty1;
  double qty2;
  String? exp1;
  String? exp2;
  String? branch;
  String? notes1;
  String? notes2;

  CustomerInventory({
    required this.id,
    required this.customerName,
    required this.productName,
    required this.qty1,
    required this.qty2,
    this.exp1,
    this.exp2,
    this.branch,
    this.notes1,
    this.notes2,
  });

  factory CustomerInventory.fromJson(Map<String, dynamic> j) {
    dynamic nullIfFalse(v) => v == false ? null : v;

    return CustomerInventory(
      id: j['id'],
      customerName: nullIfFalse(j['customer_name']) ??
          (nullIfFalse(j['customer_id']) is List ? j['customer_id'][1] : '') ??
          '',
      productName: nullIfFalse(j['product_name']) ??
          (nullIfFalse(j['product_id']) is List ? j['product_id'][1] : '') ??
          '',
      qty1: ((nullIfFalse(j['quantity_1']) ?? 0) as num).toDouble(),
      qty2: ((nullIfFalse(j['quantity_2']) ?? 0) as num).toDouble(),
      exp1: nullIfFalse(j['latest_expiration_date_1']),
      exp2: nullIfFalse(j['latest_expiration_date_2']),
      branch: nullIfFalse(j['branch_name']),
      notes1: nullIfFalse(j['notes_1']),
      notes2: nullIfFalse(j['notes_2']),
    );
  }

  Map<String, dynamic> toUpdatePayload() => {
    'quantity_1': qty1,
    'quantity_2': qty2,
    'latest_expiration_date_1': exp1,
    'latest_expiration_date_2': exp2,
    'branch_name': branch,
    'notes_1': notes1,
    'notes_2': notes2,
  };
}

// --- API (adapt endpoints to your Odoo controller) ---
class InventoryApi {
  // Example for a custom Odoo controller you might have like /get_records and /update_record
  // static const baseUrl = 'https://your-odoo.example.com';

  // static   baseUrl = AppGlobals.baseUrl;
  static final headers = {
    'Content-Type': 'application/json',
    //'Api-Key': AppGlobals.apiKey,
  };
  static Future<List<CustomerInventory>> fetchMine({int? customerId}) async {
    final List<dynamic> domain = [];

    if (customerId != null) {
      domain.add(["customer_id", "=", customerId]);
    } else if (GlobalUser.employeeId != null) {
      domain.add(["employee_id", "=", GlobalUser.employeeId]);
    }



    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "os.customer.inventory",
        "fields": [
          "id",
          "customer_id",
          "product_id",
          "quantity_1",
          "quantity_2",
          "latest_expiration_date_1",
          "latest_expiration_date_2",
          "branch_name",
          "notes_1",
          "notes_2"
        ],
        "domain": domain,
        "limit": 200,
        "sudo": 1
      }
    };

    final res = await http.post(
      Uri.parse('${AppGlobals.baseUrl}get_records'),
      headers: headers,
      body: jsonEncode(body),
    );

    if (res.statusCode != 200) throw Exception('Fetch failed');
    final data = jsonDecode(res.body);
    final List records = data['result']?['response'] ?? [];
    return records.map((e) => CustomerInventory.fromJson(e)).toList();
  }

  static Future<void> updateRow(int id, Map<String, dynamic> vals) async {
    final body = {
      "jsonrpc": "2.0",
      "lang": "en",
      "params": {
        "model": "os.customer.inventory",
        "method": "update",
        "ids": [id],
        "dict": vals,
        "app": "flutterApp",
        "app_ver": "1.0.0"
      }
    };

    final res = await http.post(
      Uri.parse('${AppGlobals.baseUrl}api/create_update'),
      headers: headers,
      body: jsonEncode(body),
    );

    if (res.statusCode != 200) {
      throw Exception('Update failed with status ${res.statusCode}');
    }
  }

  static Future<int> fetchNearExpiryCount({int nearDays = 30, int? customerId}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final until = today.add(Duration(days: nearDays));
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';

    // employee filter is mandatory
    final domain = [
      ["employee_id", "=", GlobalUser.employeeId],
      // (date1 between today..until) OR (date2 between today..until)
      "|",
      "&", ["latest_expiration_date_1", ">=", fmt(today)], ["latest_expiration_date_1", "<=", fmt(until)],
      "&", ["latest_expiration_date_2", ">=", fmt(today)], ["latest_expiration_date_2", "<=", fmt(until)],
    ];
    if (customerId != null) {
      domain.insertAll(1, [["customer_id", "=", customerId]]);
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "os.customer.inventory",
        "fields": ["id"],
        "domain": domain,
        "limit": 0,  // controller may ignore; we'll still read length
        "sudo": 0
      }
    };

    final res = await http.post(
      Uri.parse('${AppGlobals.baseUrl}get_records'),
      headers: {
        'Content-Type': 'application/json',
        'Api-Key': AppGlobals.apiKey,
      },
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) throw Exception('near-expiry fetch failed');
    final data = jsonDecode(res.body);
   // final List records =data['result']['count'] ;// data['result']?['records'] ?? [];
    return data['result']['count'] ;//records.length;
  }


}
