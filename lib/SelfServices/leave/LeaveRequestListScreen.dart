import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'CreateLeaveRequestScreen.dart';

class LeaveRequestListScreen extends StatefulWidget {
  const LeaveRequestListScreen({super.key});

  @override
  State<LeaveRequestListScreen> createState() => _LeaveRequestListScreenState();
}

class _LeaveRequestListScreenState extends State<LeaveRequestListScreen> {
  List<Map<String, dynamic>> _leaveRequests = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLeaveRequests();
  }

  Future<void> _loadLeaveRequests() async {
    setState(() => _loading = true);

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.leave",
        "sudo": 1,
        "limit": 100,
        "domain": [
          ["employee_id", "=", GlobalUser .employeeId]
        ],
      }
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        'Content-Type': 'application/json',
        'api_key': AppGlobals.apiKey,
      },
      body: jsonEncode(body),
    );

    final data = jsonDecode(response.body);
    setState(() {
      _leaveRequests = List<Map<String, dynamic>>.from(data["result"]?["response"] ?? []);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:   Text(tr("my_leave_requests"), style: TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _leaveRequests.isEmpty
          ?   Center(child: Text(tr("no_leave_requests")))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _leaveRequests.length,
        itemBuilder: (context, index) {
          final leave = _leaveRequests[index];
          final type = leave["holiday_status_id"]?[1] ?? "Leave";
          final state = leave["state"] ?? "";
          final dateFrom = _formatDate(leave["date_from"]);
          final dateTo = _formatDate(leave["date_to"]);
          final duration = leave["duration_display"] ?? "${leave["number_of_days"]} days";

          return Card(
            margin: const EdgeInsets.symmetric(vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 3,
            child: ListTile(
              leading: const Icon(Icons.beach_access, size: 32),
              title: Text(type, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text("$dateFrom → $dateTo\n${tr("duration")}: $duration"),
              trailing: _buildStateChip(state),
              isThreeLine: true,
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const CreateLeaveRequestScreen()),
          );
          _loadLeaveRequests(); // reload after creation
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return "-";
    final date = DateTime.tryParse(dateStr);
    return date != null ? DateFormat.yMMMd().format(date) : dateStr;
  }

  Widget _buildStateChip(String state) {
    Color color;
    String label;

    switch (state) {
      case "draft":
        color = Colors.grey;
        label = tr("draft");
        break;
      case "confirm":
        color = Colors.orange;
        label = tr("waiting_approval");
        break;
      case "validate1":
        color = Colors.blue;
        label = tr("first_approved");
        break;
      case "validate":
        color = Colors.green;
        label = tr("approved");
        break;
      case "refuse":
        color = Colors.red;
        label = tr("refused");
        break;
      default:
        color = Colors.grey;
        label = state;
    }

    return Chip(
      label: Text(label, style: const TextStyle(color: Colors.white)),
      backgroundColor: color,
    );
  }
}
