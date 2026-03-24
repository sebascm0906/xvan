
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';


class OdooService {
  static final OdooService _instance = OdooService._internal();
  factory OdooService() => _instance;
  String? get odooUrl => private_odooUrl;

  OdooService._internal();

  final http.Client _client = http.Client();
  final http.Client client = http.Client();
  String? _sessionId;
  String? get sessionId => _sessionId;


  // Store login credentials and config
  String? private_odooUrl;
  String? db1;
  String? _login;
  String? _password;

  /// Initialize service with required values
  void initialize({
    required String odooUrl,
    required String db,
    required String login,
    required String password,
  }) {
    private_odooUrl = odooUrl;
    db1 = db;
    _login = login;
    _password = password;
  }



  final Dio _dio = Dio();
  final CookieJar _cookieJar = CookieJar();
  bool _isDioInitialized = false;

  Future<String?> login_and_get_session() async {
    if (_sessionId != null && _sessionId != "__session_set__") return _sessionId;

    if (private_odooUrl == null || db1 == null || _login == null || _password == null) {
      throw Exception("OdooService is not initialized. Call initialize() first.");
    }

    // Attach cookie manager once
    if (!_isDioInitialized) {
      _dio.interceptors.add(CookieManager(_cookieJar));
      _isDioInitialized = true;
    }

    final loginUrl = "${private_odooUrl}web/session/authenticate";

    final response = await _dio.post(
      loginUrl,
      data: {
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "db": db1,
          "login": _login,
          "password": _password,
        }
      },
      options: Options(
        headers: {"Content-Type": "application/json"},
      ),
    );

    if (response.statusCode == 200) {
      // Session cookie is now stored in _cookieJar
      // You can reuse _dio for all future requests, and it will include session cookie

      final setCookieHeader = response.headers['set-cookie'];
      if (setCookieHeader != null) {
        final regex = RegExp(r'session_id=([^;]+)');
        final match = regex.firstMatch(setCookieHeader[0] );
        if (match != null) {
          final sessionId = match.group(1);
          return sessionId;
        }
      }

      _sessionId = "__session_set__"; // You can assign any placeholder or null
      return _sessionId;
    } else {
      throw Exception("Failed to authenticate with Odoo. Status code: ${response.statusCode}");
    }
  }

  Future<String?> login_and_get_sessionx() async {
    if (_sessionId != null) return _sessionId;

    if (private_odooUrl == null || db1 == null || _login == null || _password == null) {
      throw Exception("OdooService is not initialized. Call initialize() first.");
    }

    final loginUrl = Uri.parse("${private_odooUrl}web/session/authenticate");

    final response = await _client.post(
      loginUrl,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "db": db1,
          "login": _login,
          "password": _password,
        }
      }),
    );

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final sessionId = json['result']?['session_id'];

      if (sessionId != null && sessionId is String) {
        _sessionId = sessionId;
        return _sessionId;
      } else {
        throw Exception("Login succeeded but no session_id found in response body.");
      }
    } else {
      throw Exception("Failed to authenticate with Odoo. Status code: ${response.statusCode}");
    }
  }

  /// Returns true if session is available
  bool get isLoggedIn => _sessionId != null;

  /// Clears current session
  void logout() {
    _sessionId = null;
  }

  /// Example of authenticated request: fetch image bytes
  Future<Uint8List> fetchImageBytes(String imageUrl) async {
    _sessionId = await login_and_get_session();

    final response = await _client.get(
      Uri.parse(imageUrl),
      headers: {
        'Cookie': 'session_id=$_sessionId',
      },
    );

    if (response.statusCode == 200) {
      return response.bodyBytes;
    } else {
      throw Exception("Failed to fetch image with session.");
    }
  }


  Future<void> uploadImageAnyModelAttachment(int Id, String fileName, Uint8List bytes , String model) async {
    //await login();

    final encoded = base64Encode(bytes);
    final url = Uri.parse("${private_odooUrl}web/dataset/call_kw/ir.attachment/create");

    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$_sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "model": "ir.attachment",
          "method": "create",
          "args": [
            {
              "name": fileName,
              "res_model": model ,//"res.partner",
              "res_id": Id,
              "type": "binary",
              "mimetype": "image/jpeg",
              "datas": encoded,
            }
          ],
          "kwargs": {},
        }
      }),
    );

    if (response.statusCode != 200 || !response.body.contains('"result"')) {
      throw Exception("Failed to upload image");
    }
  }








  Future<List<Map<String, dynamic>>> getCustomerAttachments(int partnerId) async {
    await login_and_get_session(); // Ensure session

    final url = Uri.parse("${private_odooUrl}api/customer/attachments");
    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$_sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "partner_id": partnerId,
        },
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data["result"]['attachments']);
    } else {
      throw Exception("Failed to load customer attachments");
    }
  }
  Future<List<Map<String, dynamic>>> getPickingAttachments(int pickingId) async {
    await login_and_get_session(); // Ensure session

    final url = Uri.parse("${private_odooUrl}api/picking/attachments");
    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$_sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "picking_id": pickingId,
        },
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data["result"]['attachments']);
    } else {
      throw Exception("Failed to load picking attachments");
    }
  }

  Future<void> uploadPickingAttachment({
    required int pickingId,
    required String filePath,
    required String fileName,
    required String sessionId,
  }) async {
    final url = Uri.parse('${private_odooUrl}web/binary/upload_attachment');

    final request = http.MultipartRequest('POST', url);
    request.headers['Cookie'] = 'session_id=$sessionId';
    request.fields['res_model'] = 'stock.picking';
    request.fields['res_id'] = pickingId.toString();
    request.fields['ufile'] = fileName;
    request.files.add(await http.MultipartFile.fromPath('ufile', filePath));

    final response = await request.send();
    if (response.statusCode != 200) {
      throw Exception('Failed to upload attachment');
    }
  }


  Future<void> uploadImageAttachment_Customer(int partnerId, String fileName, Uint8List bytes) async {
    if (_sessionId==null) {
      await login_and_get_session();
    }

    final encoded = base64Encode(bytes);
    final url = Uri.parse("${private_odooUrl}web/dataset/call_kw/ir.attachment/create");

    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$_sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "model": "ir.attachment",
          "method": "create",
          "args": [
            {
              "name": fileName,
              "res_model": "res.partner",
              "res_id": partnerId,
              "type": "binary",
              "mimetype": "image/jpeg",
              "datas": encoded,
            }
          ],
          "kwargs": {},
        }
      }),
    );

    if (response.statusCode != 200 || !response.body.contains('"result"')) {
      throw Exception("Failed to upload image");
    }
  }

  Future<void> createCustomer(Map<String, dynamic> customerData) async {
    _sessionId =  await login_and_get_session();

    final url = Uri.parse("${private_odooUrl}web/dataset/call_kw/res.partner/create");

    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$_sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "model": "res.partner",
          "method": "create",
          "args": [customerData],
          "kwargs": {},
        }
      }),
    );

    if (response.statusCode != 200 || !response.body.contains('"result"')) {
      throw Exception("Failed to create customer");
    }
  }




  static Future<int?> login_get_uid() async {
    final response = await http.post(
      Uri.parse('${AppGlobals.baseUrl}jsonrpc'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "method": "call",
        "params": {
          "service": "common",
          "method": "login",
          "args": [
            AppGlobals.odooDatabase,
            AppGlobals.userName,
            AppGlobals.password,
          ],
        },
        "id": 1,
      }),
    );
    return response.statusCode == 200
        ? jsonDecode(response.body)['result']
        : null;
  }

  static Map<String, dynamic> createJsonRequest(String model, String method, List<dynamic> args, {Map<String, dynamic>? kwargs}) {
    return {
      "jsonrpc": "2.0",
      "method": "call",
      "params": {
        "model": model,
        "method": method,
        "args": args,
        "kwargs": kwargs ?? {},
      }
    };
  }










  Map<String, String> _headers() => {
    'Content-Type': 'application/json',
    if (sessionId != null) 'Cookie': 'session_id=$sessionId',
  };

  Future<Map<String, dynamic>> _context() async {
    // adjust if you store lang/tz/company in your app
    return {'lang': 'en_US'};
  }

  /// Update partner fields (including binary fields already base64-encoded).
  /// Example: updateCustomer(42, {'region_sa':'riyadh','vat_attachment': base64Str})
  Future<bool> updateCustomer(int partnerId, Map<String, dynamic> data) async {
    final url = Uri.parse('${odooUrl}web/dataset/call_kw/res.partner/write');

    final payload = {
      'jsonrpc': '2.0',
      'method': 'call',
      'params': {
        'model': 'res.partner',
        'method': 'write',
        'args': [
          [partnerId],
          data, // keys must match your custom fields
        ],
        'kwargs': {
          'context': await _context(),
        },
      },
      'id': DateTime.now().millisecondsSinceEpoch,
    };
    _sessionId = await login_and_get_session();
    final resp = await http.post(url, headers: _headers(), body: jsonEncode(payload));

    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}: ${resp.body}');
    }

    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (body.containsKey('error')) {
      final err = body['error'];
      throw Exception('Odoo error: ${err['message'] ?? err}');
    }

    // Odoo returns true/false
    return (body['result'] == true);
  }
}
