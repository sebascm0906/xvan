import 'dart:convert';
import 'package:http/http.dart' as http;
class OdooService_log {
  static Future<bool> logUserLogin({
    required int companyCredentialId,
    required String loggedInBy,
  }) async {
    final url = Uri.parse('https://odoostationcredentialapivs-b5d7d2evcnehfyga.uaenorth-01.azurewebsites.net/api/LoginHistory');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'companyCredentialId': companyCredentialId,
        'loggedInBy': loggedInBy,
        'version': "1.5 discounts fix",
      }),
    );

    if (response.statusCode == 200) {
      print('Login logged successfully');
      return true;
    } else {
      print('Failed to log login: ${response.body}');
      return false;
    }
  }

}
