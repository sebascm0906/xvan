import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/Petrol/theme.dart';

class MaintenanceRequestDetailScreen extends StatefulWidget {
  final Map<String, dynamic> request;
  const MaintenanceRequestDetailScreen({super.key, required this.request});

  @override
  _MaintenanceRequestDetailScreenState createState() =>
      _MaintenanceRequestDetailScreenState();
}

class _MaintenanceRequestDetailScreenState
    extends State<MaintenanceRequestDetailScreen> {
  List<dynamic> stageList = [];
  dynamic selectedStage;
  final TextEditingController descriptionController = TextEditingController();
  bool updating = false;

  @override
  void initState() {
    super.initState();
    descriptionController.text =
    (widget.request['description'] is String && widget.request['description'].isNotEmpty)
        ? widget.request['description']
        : '';


    fetchStageList();
  }

  Future<void> fetchStageList() async {
    final uri = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "maintenance.stage",
        "sudo": 1,
        "limit": 10
      }
    });

    try {
      final response = await http.post(uri,
          headers: {
            "Content-Type": "application/json",
            "apikey": AppGlobals.apiKey,
          },
          body: body);

      final data = json.decode(response.body);
      final result = data['result'];
      if (result['status'] == 200) {
        setState(() {
          stageList = result['response'];
          if (widget.request['stage_id'] != null) {
            selectedStage = stageList.firstWhere(
                  (s) => s['id'] == widget.request['stage_id'][0],
              orElse: () => null,
            );
          }
        });
      }
    } catch (e) {
      print("Stage fetch error: $e");
    }
  }

  Future<void> updateRequest() async {
    if (selectedStage == null) return;
    setState(() => updating = true);

    final now = DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now());
    final uri = Uri.parse(AppGlobals.apiUrlCreateUpdate);
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "maintenance.request",
        "method": "update",
        "ids": [widget.request['id']],
        "app": "vsales",
        "app_ver": "1.0.0",
        "sudo": 1,
        "dict": {
          "stage_id": selectedStage['id'],
          "description": descriptionController.text.trim(),
          "close_date": now,
          "last_modified_by_employee_id": GlobalUser.employeeId
        }
      }
    });

    try {
      final response = await http.post(uri,
          headers: {
            "Content-Type": "application/json",
            "apikey": AppGlobals.apiKey,
          },
          body: body);
      final data = json.decode(response.body);
      final result = data['result'];
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Request updated successfully")));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Failed to update request")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error while updating request")));
    } finally {
      setState(() => updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double? lat = widget.request['gps_lat'] is num
        ? widget.request['gps_lat']?.toDouble()
        : null;
    final double? lng = widget.request['gps_long'] is num
        ? widget.request['gps_long']?.toDouble()
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.request['name'] ?? 'Request Detail'),
        backgroundColor: petrol_primary,
        foregroundColor: Colors.white,
      ),
      backgroundColor: petrol_bg,
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Card(
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: ListView(
              children: [
                Text("Request Name",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(widget.request['name'] ?? '-'),
                SizedBox(height: 10),
                Text("Request Date",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(widget.request['request_date'] ?? '-'),
                SizedBox(height: 10),
                Text("Equipment",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(widget.request['equipment_id']?[1] ?? '-'),
                SizedBox(height: 10),
                Text("Maintenance Team",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(widget.request['maintenance_team_id']?[1] ?? '-'),
                SizedBox(height: 10),
                Text("Stage", style: TextStyle(fontWeight: FontWeight.bold)),
                DropdownButton<dynamic>(
                  isExpanded: true,
                  value: selectedStage,
                  hint: Text('Select Stage'),
                  items: stageList.map((stage) {
                    return DropdownMenuItem(
                      value: stage,
                      child: Text(stage['name'] ?? ''),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() => selectedStage = val);
                  },
                ),
                SizedBox(height: 10),
                Text("Description",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Enter description',
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                SizedBox(height: 10),
                updating
                    ? Center(
                    child:
                    CircularProgressIndicator(color: petrol_accent))
                    : ElevatedButton.icon(
                  icon: Icon(Icons.save, color: Colors.white),
                  label: Text(
                    "Update Request",
                    style: TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: petrol_primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: updateRequest,
                ),
                SizedBox(height: 10),
                Text("Latitude / Longitude",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text('${lat ?? '-'} / ${lng ?? '-'}'),
                SizedBox(height: 10),
                if (lat != null && lng != null && (lat != 0 || lng != 0))
                  InkWell(
                    onTap: () {
                      final url = "https://maps.google.com/?q=$lat,$lng";
                      launchUrl(Uri.parse(url));
                    },
                    child: Text(
                      "📍 Open Location in Google Maps",
                      style: TextStyle(
                        color: petrol_accent,
                        decoration: TextDecoration.underline,
                        fontSize: 14,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
