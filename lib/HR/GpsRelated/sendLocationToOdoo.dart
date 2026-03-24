import 'dart:convert';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

Future<void> sendLocationToOdoo(Position position) async {

  final url = Uri.parse('${AppGlobals.baseUrl}gps/log');
  final response = await http.post(
    url,
    headers: {
      'Content-Type': 'application/json',
      // 'Authorization': 'Bearer your-odoo-session-token', // or use basic auth if needed
    },
    body: jsonEncode({
      "employee_id": 5, // example employee ID
      "latitude": position.latitude,
      "longitude": position.longitude,
      "accuracy": position.accuracy,
      "altitude": position.altitude,
      "speed": position.speed,
      "bearing": position.heading,
      "device_id": "device-uuid-here",
      "source": "mobile",
      "heading": position.heading,
      "log_time": DateTime.now().toIso8601String(),
      "battery_level": 95.0, // optional, if you can get it
      "network_type": "4G",
    }),
  );

  if (response.statusCode == 200) {
    print("Location sent successfully");
  } else {
    print("Failed to send location: ${response.statusCode}");
  }
}





Future<void> submitRequest_update_employee_location(Position position) async {
// return ;
  final body = {
    "jsonrpc": "2.0",
    "params": {
      "model": "os.employee.gps.history",
      "method": "create",
      "dict": {
        "employee_id": GlobalUser.employeeId ?? 1,
        "latitude": position.latitude,
        "longitude": position.longitude,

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
  //   ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text("Request created: ID ${result['result']}"))
  //   );
  //   setState(() => _selectedLines.clear());
  // } else {
  //   ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(content: Text("Failed to create request"))
  //   );
  }
}


