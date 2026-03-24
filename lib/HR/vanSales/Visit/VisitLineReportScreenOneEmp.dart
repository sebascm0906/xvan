import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class VisitLineReportScreen extends StatefulWidget {
  const VisitLineReportScreen({super.key});

  @override
  _VisitLineReportScreenState createState() => _VisitLineReportScreenState();
}

class _VisitLineReportScreenState extends State<VisitLineReportScreen> {
  List<dynamic> visitLines = [];
  Map<String, List<dynamic>> groupedVisitLines = {};
  bool isLoading = true;
  DateTime? startDate;
  DateTime? endDate;
  String groupBy = 'day';
  bool sortAscending = true;
  String sortBy = 'visit_date';
  String searchText = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    startDate = DateTime(now.year, now.month, 1);
    endDate = DateTime(now.year, now.month + 1, 0);
    fetchVisitLineReports();
  }

  Future<void> fetchVisitLineReports() async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {
      "Content-Type": "application/json",
      "api_key": AppGlobals.apiKey,
    };
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.line",
        "domain": [
          "&",
          ["visit_date", ">", DateFormat('yyyy-MM-dd', 'en_US').format(startDate!)],
          ["visit_date", "<", DateFormat('yyyy-MM-dd', 'en_US').format(endDate!)],
          ["employee_id", "=", GlobalUser.employeeId]
        ],
        "sudo": 1,
        "limit": 300
      }
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final result = data['result'];
        if (result['status'] == 200) {
          setState(() {
            visitLines = result['response'];
            applyFilters();
            isLoading = false;
          });
        } else {
          throw Exception("API Error: ${result['message']}");
        }
      } else {
        throw Exception("HTTP Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching reports: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  void applyFilters() {
    List<dynamic> filtered = visitLines;
    if (searchText.isNotEmpty) {
      filtered = filtered.where((visit) =>
      (visit['customer_name'] ?? '').toString().toLowerCase().contains(searchText.toLowerCase()) ||
          (visit['state'] ?? '').toString().toLowerCase().contains(searchText.toLowerCase())
      ).toList();
    }
    filtered.sort((a, b) => sortAscending
        ? (a[sortBy] ?? '').toString().compareTo((b[sortBy] ?? '').toString())
        : (b[sortBy] ?? '').toString().compareTo((a[sortBy] ?? '').toString()));
    groupVisits(filtered);
  }

  void groupVisits(List<dynamic> visits) {
    groupedVisitLines.clear();
    for (var visit in visits) {
      String key;
      if (groupBy == 'month') {
        DateTime visitDate = DateTime.parse(visit['visit_date']);
        key = DateFormat('yyyy-MM').format(visitDate);
      } else if (groupBy == 'day') {
        DateTime visitDate = DateTime.parse(visit['visit_date']);
        key = DateFormat('yyyy-MM-dd', 'en_US').format(visitDate);
      } else if (groupBy == 'customer_name') {
        key = visit['customer_name'] ?? 'Unknown';
      } else {
        key = (visit['customer_group_name'] is String && visit['customer_group_name'].isNotEmpty)
            ? visit['customer_group_name']
            : 'Unknown';
      }
      if (!groupedVisitLines.containsKey(key)) {
        groupedVisitLines[key] = [];
      }
      groupedVisitLines[key]!.add(visit);
    }
  }

  int calculateDurationMinutes(Map<String, dynamic> visit) {
    final startRaw = visit['actual_start_time'];
    final endRaw = visit['actual_end_time'];
    if (startRaw is String && startRaw.isNotEmpty && endRaw is String && endRaw.isNotEmpty) {
      final start = DateTime.tryParse(startRaw);
      final end = DateTime.tryParse(endRaw);
      if (start != null && end != null) {
        return end.difference(start).inMinutes;
      }
    }
    return 0;
  }


  Future<void> selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime(2026),
    );
    if (picked != null) {
      setState(() {
        startDate = picked.start;
        endDate = picked.end;
        isLoading = true;
      });
      await fetchVisitLineReports();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Visit Line Report'),
        actions: [
          IconButton(
            icon: Icon(Icons.calendar_today),
            onPressed: selectDateRange,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                groupBy = value;
                applyFilters();
              });
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'day', child: Text('Group by Day')),
              PopupMenuItem(value: 'month', child: Text('Group by Month')),
              PopupMenuItem(value: 'customer_name', child: Text('Group by Customer Name')),
              PopupMenuItem(value: 'customer_group_name', child: Text('Group by Customer Group')),
            ],
            icon: Icon(Icons.group),
            tooltip: 'Group By',
          ),
        ],
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                labelText: 'Search...',
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.search),
              ),
              onChanged: (value) {
                setState(() {
                  searchText = value;
                  applyFilters();
                });
              },
            ),
          ),
          Expanded(
            child: ListView(
              children: groupedVisitLines.entries.map((entry) {
                int totalMinutes = entry.value.fold(0, (sum, visit) => sum + calculateDurationMinutes(visit));
                return Card(
                  margin: EdgeInsets.all(8),
                  child: ExpansionTile(
                    title: Text('${entry.key} (Total Minutes: $totalMinutes)', style: TextStyle(fontWeight: FontWeight.bold)),
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          sortAscending: sortAscending,
                          sortColumnIndex: 1,
                          columns: [
                            DataColumn(
                              label: Text('Customer'),
                              onSort: (columnIndex, ascending) {
                                setState(() {
                                  sortBy = 'customer_name';
                                  sortAscending = ascending;
                                  applyFilters();
                                });
                              },
                            ),
                            DataColumn(
                              label: Text('Visit Date'),
                              onSort: (columnIndex, ascending) {
                                setState(() {
                                  sortBy = 'visit_date';
                                  sortAscending = ascending;
                                  applyFilters();
                                });
                              },
                            ),
                            DataColumn(label: Text('State')),
                            DataColumn(label: Text('Sales Orders')),
                            DataColumn(label: Text('Payments')),
                            DataColumn(label: Text('Minutes')),
                            DataColumn(label: Text('Map')),
                          ],
                          rows: entry.value.map<DataRow>((visit) {
                            return DataRow(
                              cells: [
                                DataCell(Text(visit['customer_name'] ?? '')),
                                DataCell(Text(visit['visit_date'] ?? '')),
                                DataCell(Text(visit['state'] ?? '')),
                                DataCell(Text('${visit['sale_order_count'] ?? 0}')),
                                DataCell(Text('${visit['payment_count'] ?? 0}')),
                                DataCell(Text('${calculateDurationMinutes(visit)}')),
                                DataCell(
                                  visit['google_maps_url'] != null
                                      ? IconButton(
                                    icon: Icon(Icons.map),
                                    onPressed: () {
                                      launchUrl(Uri.parse(visit['google_maps_url']));
                                    },
                                  )
                                      : Text('N/A'),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
