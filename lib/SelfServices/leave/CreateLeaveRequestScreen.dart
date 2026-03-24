import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class CreateLeaveRequestScreen extends StatefulWidget {
  const CreateLeaveRequestScreen({super.key});

  @override
  State<CreateLeaveRequestScreen> createState() => _CreateLeaveRequestScreenState();
}

class _CreateLeaveRequestScreenState extends State<CreateLeaveRequestScreen> {
  final TextEditingController _notesController = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;

  List<Map<String, dynamic>> _leaveTypes = [];
  int? _selectedLeaveTypeId;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadLeaveTypes();
  }

  Future<void> _loadLeaveTypes() async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.leave.type",
        "sudo": 1,
        "limit": 50,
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
    final List<dynamic> records = data["result"]?["response"] ?? [];

    setState(() {
      _leaveTypes = records.cast<Map<String, dynamic>>();
      if (_leaveTypes.isNotEmpty) {
        _selectedLeaveTypeId = _leaveTypes.first["id"];
      }
    });
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023),
      lastDate: DateTime(2030),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  Future<void> _submit() async {
    if (_startDate == null || _endDate == null || _selectedLeaveTypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr("fill_all_fields"))),
      );
      return;
    }

    setState(() => _loading = true);

    final formattedStart = DateFormat('yyyy-MM-dd HH:mm:ss').format(_startDate!);
    final formattedEnd = DateFormat('yyyy-MM-dd HH:mm:ss').format(_endDate!);

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.leave",
        "method": "create",
        "sudo": 1,
        "dict": {
          "employee_id": GlobalUser.employeeId,
          "manager_id":  GlobalUser.parent_id,
          "holiday_status_id": _selectedLeaveTypeId,
          "date_from": formattedStart,
          "date_to": formattedEnd,
          "notes": _notesController.text,
        }
      }
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {
        'Content-Type': 'application/json',
        'api_key': AppGlobals.apiKey,
      },
      body: jsonEncode(body),
    );

    setState(() => _loading = false);

    final data = jsonDecode(response.body);
    final result = data["result"];

    if (result != null && result["id"] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(

            tr("leave_created", namedArgs: {"id": result["id"].toString()})
            // "Leave Created. ID: ${result["id"]}")

        ),
      ));
      Navigator.pop(context);
    } else if (result != null && result["error"] != null) {
      _showErrorDialog(result["error"].toString());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr("leave_failed"))),
      );
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title:   Text(tr("leave_error_title")),
        content: Text(message),
        actions: [
          TextButton(
            child:   Text(tr("ok")),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title:   Text(tr("new_leave_request"), style: TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            children: [
              DropdownButtonFormField<int>(
                value: _selectedLeaveTypeId,
                decoration: const InputDecoration(
                  labelText: "Leave Type",
                  border: OutlineInputBorder(),
                ),
                items: _leaveTypes.map((leave) {
                  return DropdownMenuItem<int>(
                    value: leave["id"],
                    child: Text(leave["display_name"] ?? leave["name"] ?? "Unnamed"),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedLeaveTypeId = val;
                  });
                },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration:   InputDecoration(
                  labelText: tr("notes"),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _startDate != null && _endDate != null
                            ? "${tr("from")}: ${DateFormat.yMMMd().format(_startDate!)}\nTo: ${DateFormat.yMMMd().format(_endDate!)}"
                            : tr("no_date_selected"),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label:   Text(tr("pick_dates")),
                    onPressed: _pickDateRange,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppGlobals.primaryColor,
                      foregroundColor: AppGlobals.whiteColor,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.send),
                  label: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      :   Text(tr("submit_request")),
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppGlobals.primaryColor,
                    foregroundColor: AppGlobals.whiteColor,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
