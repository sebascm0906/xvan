import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/os_api_client.dart';
import 'loginSteps/FancyLoginScreen.dart';

class LogoutScreen extends StatelessWidget {
  const LogoutScreen({super.key});

  Future<void> _clearAllData() async {
    // Clear all saved data from SharedPreferences
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final gfToken =
        AppGlobals.gfEmployeeToken.isNotEmpty
            ? AppGlobals.gfEmployeeToken
            : (prefs.getString('gf_employee_token') ?? '');

    if (gfToken.isNotEmpty && AppGlobals.baseUrl.isNotEmpty) {
      try {
        await http.post(
          Uri.parse("${AppGlobals.baseUrl}gf/logistics/api/employee/sign_out"),
          headers: {
            "Content-Type": "application/json",
            "X-GF-Employee-Token": gfToken,
            "gf_employee_token": gfToken,
          },
          body: jsonEncode({"gf_employee_token": gfToken}),
        );
      } catch (_) {
        // ignore: avoid_catches_without_on_clauses
      }
    }

    await prefs.clear();
    AppGlobals.apiKey = '';
    AppGlobals.gfEmployeeToken = '';

    try {
      await OsApiClient(
        baseUrl:
            AppGlobals.baseUrl.isEmpty
                ? 'https://dummy.local'
                : AppGlobals.baseUrl,
        db: AppGlobals.odooDatabase,
      ).logoutLocal();
    } catch (_) {
      // ignore: avoid_catches_without_on_clauses
    }

    // Optionally: Add logic to clear other forms of local storage here
    // For example, clear cached files or reset any static variables.
  }

  Future<void> _logout(BuildContext context) async {
    await _clearAllData();
    if (!context.mounted) return;

    // Navigate back to the FancyLoginScreen
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const FancyLoginScreen()),
      //MaterialPageRoute(builder: (context) => const HrLoginScreen()),
      (route) => false, // Remove all previous routes
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Logout')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Are you sure you want to log out?',
              style: TextStyle(fontSize: 18.0),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20.0),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
              ),
              onPressed: () async {
                await _logout(context);
              },
              child: const Text('Log Out'),
            ),
            const SizedBox(height: 10.0),
            TextButton(
              onPressed: () {
                // Navigate back to the previous screen
                Navigator.pop(context);
              },
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
          ],
        ),
      ),
    );
  }
}
