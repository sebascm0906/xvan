import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/Petrol/theme.dart';

class EquipmentListScreen extends StatefulWidget {
  const EquipmentListScreen({super.key});

  @override
  _EquipmentListScreenState createState() => _EquipmentListScreenState();
}

class _EquipmentListScreenState extends State<EquipmentListScreen> {
  List<dynamic> equipmentList = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchEquipment();
  }

  Future<void> fetchEquipment() async {
    setState(() => loading = true);
    final uri = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "maintenance.equipment",
        "sudo": 1,
        "limit": 10,
      }
    });

    try {
      final response = await http.post(
        uri,
        headers: {
          "Content-Type": "application/json",
          "apikey": AppGlobals.apiKey,
        },
        body: body,
      );

      final data = json.decode(response.body);
      final result = data['result'];
      if (result['status'] == 200) {
        setState(() {
          equipmentList = result['response'];
          loading = false;
        });
      }
    } catch (e) {
      print("Error: $e");
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: petrol_bg,
      appBar: AppBar(
        title: Text('Equipment List'),
        backgroundColor: petrol_primary,
        foregroundColor: Colors.white,
      ),
      body: loading
          ? Center(child: CircularProgressIndicator(color: petrol_accent))
          : ListView.builder(
        padding: EdgeInsets.all(12),
        itemCount: equipmentList.length,
        itemBuilder: (context, index) {
          final eq = equipmentList[index];
          return Container(
            margin: EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: petrol_card,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ListTile(
              contentPadding:
              EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              title: Text(
                eq['name'] ?? 'Unnamed Equipment',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: petrol_text_dark,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 6),
                  Text("📍 Location: ${eq['location'] ?? '-'}",
                      style: TextStyle(
                          fontSize: 13, color: petrol_text_light)),
                  Text(
                      "🔧 Maintenances: ${eq['maintenance_count'] ?? 0} | Open: ${eq['maintenance_open_count'] ?? 0}",
                      style: TextStyle(
                          fontSize: 13, color: petrol_text_light)),
                  Text("🏢 Company: ${eq['company_id']?[1] ?? '-'}",
                      style: TextStyle(
                          fontSize: 13, color: petrol_text_light)),
                ],
              ),
              trailing: Icon(Icons.chevron_right,
                  color: petrol_primary, size: 24),
              onTap: () {
                // You can add a detail screen here if needed
              },
            ),
          );
        },
      ),
    );
  }
}
