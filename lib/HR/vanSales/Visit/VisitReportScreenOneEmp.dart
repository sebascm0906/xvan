import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class VisitReportScreen extends StatefulWidget {
  const VisitReportScreen({super.key});

  @override
  _VisitReportScreenState createState() => _VisitReportScreenState();
}

class _VisitReportScreenState extends State<VisitReportScreen> {
  List<dynamic> visits = [];
  Map<String, List<dynamic>> groupedVisits = {};
  bool isLoading = true;
  bool hideZeroSalesPayments = true;
  DateTime? startDate;
  DateTime? endDate;
  bool sortAscending = true;
  String sortBy = 'date';
  String groupBy = 'day';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    startDate = DateTime(now.year, now.month, 1);
    endDate = DateTime(now.year, now.month + 1, 0);
    fetchVisitReports();
  }

  Future<void> fetchVisitReports() async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {
      "Content-Type": "application/json",
      "api_key": AppGlobals.apiKey,
    };
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.plan",
        "domain": [
          "&",
          ["visit_date", ">", DateFormat('yyyy-MM-dd', 'en_US').format(startDate!)],
          "&",
          ["visit_date", "<", DateFormat('yyyy-MM-dd', 'en_US').format(endDate!)],
          ["employee_id", "=", GlobalUser.employeeId]
        ],
        "sudo": 1,
        "limit": 200
      }
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final result = data['result'];
        if (result['status'] == 200) {
          setState(() {
            visits = result['response'];
            applyFilters();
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
    if (hideZeroSalesPayments) {
      visits = visits.where((visit) => _extractSales(visit) > 0 || _extractPayments(visit) > 0).toList();
    }
    groupVisits();
    isLoading = false;
  }

  void groupVisits() {
    groupedVisits.clear();
    for (var visit in visits) {
      String key;
      if (groupBy == 'month') {
        DateTime visitDate = DateTime.parse(visit['visit_date']);
        key = DateFormat('yyyy-MM').format(visitDate);
      } else {
        DateTime visitDate = DateTime.parse(visit['visit_date']);
        key = '${DateFormat('yyyy-MM-dd', 'en_US').format(visitDate)} - ${DateFormat('EEEE').format(visitDate)}';
      }
      if (!groupedVisits.containsKey(key)) {
        groupedVisits[key] = [];
      }
      groupedVisits[key]!.add(visit);
    }
  }

  void toggleHideZeroSalesPayments() async {
    setState(() {
      hideZeroSalesPayments = !hideZeroSalesPayments;
      isLoading = true;
    });
    await fetchVisitReports();
  }

  double _extractSales(Map<String, dynamic> visit) {
    final summary = visit['summary'] ?? '';
    final regex = RegExp(r'Total Sales Amount: (\d+(\.\d+)?)');
    final match = regex.firstMatch(summary);
    return match != null ? double.parse(match.group(1)!) : 0.0;
  }

  double _extractPayments(Map<String, dynamic> visit) {
    final summary = visit['summary'] ?? '';
    final regex = RegExp(r'Total Payments: (\d+(\.\d+)?)');
    final match = regex.firstMatch(summary);
    return match != null ? double.parse(match.group(1)!) : 0.0;
  }

  Color _getStateColor(String state) {
    switch (state) {
      case 'draft':
        return Colors.grey;
      case 'done':
        return Colors.green;
      case 'cancel':
        return Colors.red;
      default:
        return Colors.blueGrey;
    }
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
      await fetchVisitReports();
    }
  }

  @override
  Widget build(BuildContext context) {
    double totalSales = visits.fold(0.0, (sum, visit) => sum + _extractSales(visit));
    double totalPayments = visits.fold(0.0, (sum, visit) => sum + _extractPayments(visit));

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('visit_plan_reports')),
        actions: [
          IconButton(
            icon: Icon(Icons.calendar_month),
            onPressed: selectDateRange,
            tooltip: tr('select_date_range'),
          ),
          IconButton(
            icon: Icon(hideZeroSalesPayments ? Icons.visibility_off : Icons.visibility),
            onPressed: toggleHideZeroSalesPayments,
            tooltip: hideZeroSalesPayments ? tr('show_all_visits') : tr('hide_zero_visits'),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                groupBy = value;
                groupVisits();
              });
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'day', child: Text(tr('group_by_day'))),
              PopupMenuItem(value: 'month', child: Text(tr('group_by_month'))),
            ],
            icon: Icon(Icons.group),
            tooltip: tr('group_by'),
          ),
        ],
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${tr("from")}: ', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(DateFormat('yyyy-MM-dd', 'en_US').format(startDate!)),
                    SizedBox(width: 15),
                    Text('${tr("to")}: ', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(DateFormat('yyyy-MM-dd', 'en_US').format(endDate!)),
                  ],
                ),
                if (hideZeroSalesPayments)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(tr('showing_only_non_zero_visits'),
                        style: TextStyle(color: Colors.blueGrey)),
                  ),
                SizedBox(height: 10),
                Card(
                  color: Colors.blue.shade50,
                  margin: EdgeInsets.symmetric(horizontal: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      '${tr("total_sales")}: ${totalSales.toStringAsFixed(2)} | ${tr("total_payments")}: ${totalPayments.toStringAsFixed(2)}',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: groupedVisits.isEmpty
                ? Center(child: Text(tr('no_visit_reports_found')))
                : ListView(
              children: groupedVisits.entries.map((entry) {
                double groupSales = entry.value.fold(0.0, (sum, visit) => sum + _extractSales(visit));
                double groupPayments = entry.value.fold(0.0, (sum, visit) => sum + _extractPayments(visit));
                return Card(
                  margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ExpansionTile(
                    title: Text(
                      '${entry.key}\n${tr("sales")}: ${groupSales.toStringAsFixed(2)} | ${tr("payments")}: ${groupPayments.toStringAsFixed(2)}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          sortAscending: sortAscending,
                          columns: [
                            DataColumn(label: Text(tr('name'), style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text(tr('date'), style: TextStyle(fontWeight: FontWeight.bold))),
                            if (groupBy == 'month')
                              DataColumn(label: Text(tr('weekday'), style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text(tr('distance_km'), style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text(tr('sales_value'), style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text(tr('payments_value'), style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text(tr('state'), style: TextStyle(fontWeight: FontWeight.bold))),
                          ],
                          rows: List<DataRow>.generate(entry.value.length, (index) {
                            final visit = entry.value[index];
                            return DataRow(
                              color: WidgetStateProperty.resolveWith<Color?>((states) {
                                return index % 2 == 0 ? Colors.white : Colors.grey.shade100;
                              }),
                              cells: [
                                DataCell(Text(visit['name'] ?? '')),
                                DataCell(Text(visit['visit_date'] ?? '')),
                                if (groupBy == 'month')
                                  DataCell(Text(visit['weekday_name'] ?? '')),
                                DataCell(Text((visit['expected_distance_km'] ?? 0).toStringAsFixed(2))),
                                DataCell(Text(_extractSales(visit).toStringAsFixed(2))),
                                DataCell(Text(_extractPayments(visit).toStringAsFixed(2))),
                                DataCell(Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getStateColor(visit['state'] ?? '').withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    visit['state'] ?? '',
                                    style: TextStyle(color: _getStateColor(visit['state'] ?? '')),
                                  ),
                                )),
                              ],
                            );
                          }),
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
