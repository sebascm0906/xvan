import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class MaintenanceRequestService {
  final String baseUrl = AppGlobals.baseUrlGetRecords18; // Replace if endpoint differs
  final String apiKey = AppGlobals.apiKey;

  /// Fetch maintenance requests for the given employee ID
  Future<List<Map<String, dynamic>>> fetchRequestsByEmployee(int employeeId,
      {int limit = 20}) async {
    final uri = Uri.parse('$baseUrl/api/maintenance/requests/by_employee');

    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "employee_id": employeeId,
        "limit": limit,
      }
    });

    try {
      final response = await http.post(
        uri,
        headers: {
          "Content-Type": "application/json",
          "apikey": apiKey,
        },
        body: body,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final result = data['result'];

        if (result != null && result['status'] == 200) {
          final List<dynamic> responseList = result['response'];
          return List<Map<String, dynamic>>.from(responseList);
        } else {
          throw Exception(result?['message'] ?? "Unexpected API response");
        }
      } else {
        throw Exception(
            "Failed to fetch requests: HTTP ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching maintenance requests: $e");
      rethrow;
    }
  }
}
