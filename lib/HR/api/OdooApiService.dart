import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:http/http.dart' as http;

class OdooApiService {

  static Future<Map<String, dynamic>> getRecordsSum({
    required String model,
    List<String> sumFields = const [],
    List<List<dynamic>> domain = const [],
    int limit = 0,
  }) async {
    try {
      final url = Uri.parse('${AppGlobals.baseUrl}/get_records');

      final headers = {
        'Content-Type': 'application/json',
        'Api-Key': AppGlobals.apiKey,
      };

      final body = jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "model": model,
          "sum_fields": sumFields,
          "domain": domain,
          "limit": limit,
          // "dict": dict ?? {},
        },
      });

      final response = await http.post(url, headers: headers, body: body);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('API call failed: $e');
    }
  }

  static Future<double> getAccountMoveLineSumsx() async {
    final odoo = OdooService();
    odoo.initialize(
      odooUrl: AppGlobals.baseUrl, // "https://od18.tasawuq.org",
      db: AppGlobals.odooDatabase,
      login: AppGlobals.userName,
      password: AppGlobals.password,
    );
    //await _odoo.login();

    if (odoo.sessionId == null) await odoo.login_and_get_session();

    final body = {
      "jsonrpc": "2.0",
      "params": {"journal_id": GlobalUser.default_payment_journal_id},
    };
    //final url = Uri.parse('${AppGlobals.baseUrl}/api/journal_balance');

    final response = await http.post(
      Uri.parse('${AppGlobals.baseUrl}api/journal_balance'),
      headers: {
        "Content-Type": "application/json",
        // "Authorization": "Bearer ${AppGlobals.apiKey}", // if required
        'Cookie': 'session_id=${odoo.sessionId}',
      },
      body: json.encode(body),
    );

    final result = json.decode(response.body);
      if (result['result'] != null && result['result']['result'] is List && result['result']['result'].isNotEmpty) {

      final balance = result['result']['result'][0]['balance_residual']; //#
      return balance;
    }
    else {
        return 0 ;
      }
  }


  static Future<double> getAccountMoveLineSums2({
    int? employeeId,
    int? defaultCashAccountId,
  }) async {
    final odoo = OdooService();
    odoo.initialize(
      odooUrl: AppGlobals.baseUrl,
      db: AppGlobals.odooDatabase,
      login: AppGlobals.userName,
      password: AppGlobals.password,
    );
    if (odoo.sessionId == null) await odoo.login_and_get_session();

    final params = {
      "journal_id": GlobalUser.default_payment_journal_id,
      if (employeeId != null) "employee_id": GlobalUser.employeeId,
      // if (defaultCashAccountId != null)
        "default_cash_account_id": GlobalUser.default_cash_account_id,
    };

    final resp = await http.post(
      Uri.parse('${AppGlobals.baseUrl}api/getAccountMoveLineSums2'),
      headers: {
        "Content-Type": "application/json",
        'Cookie': 'session_id=${odoo.sessionId}',
      },
      body: json.encode({"jsonrpc": "2.0", "params": params}),
    );

    if (resp.statusCode != 200) return 0;
    final decoded = json.decode(resp.body);
    // Odoo json route wraps: {"result": {"result": <number>}}
    final value = decoded?['result']?['result'];
    return (value is num) ? value.toDouble() : 0.0;
  }

}
