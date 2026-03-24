import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';

class EmployeeTargetComparisonScreen extends StatefulWidget {
  const EmployeeTargetComparisonScreen({super.key});

  @override
  State<EmployeeTargetComparisonScreen> createState() => _EmployeeTargetComparisonScreenState();
}

class _EmployeeTargetComparisonScreenState extends State<EmployeeTargetComparisonScreen> {
  List<Map<String, dynamic>> targets = [];
  List<String> availableMonths = [];
  List<String> availableEmployees = [];
  Map<String, List<Map<String, dynamic>>> groupedByMonth = {};
  String? selectedMonth;
  String? selectedEmployee;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchTargets();
  }

  Future<void> fetchTargets() async {
    final domain = GlobalUser.is_supervisor!
        ? []
        : [
      ["employee_id", "=", GlobalUser.employeeId]
    ];

    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.employee.monthly.target",
        "domain": domain,
        "sudo": 1,
        "limit": 200
      }
    });

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        "Content-Type": "application/json",
        "apikey": AppGlobals.apiKey,
      },
      body: body,
    );

    final result = jsonDecode(response.body);
    if (result['result']?['status'] == 200) {
      targets = List<Map<String, dynamic>>.from(result['result']['response']);

      availableMonths = targets
          .map((t) => (t['target_month']?.toString().substring(0, 7)) ?? 'N/A')
          .toSet()
          .toList()
        ..sort((a, b) => b.compareTo(a));

      groupedByMonth = {
        for (var m in availableMonths)
          m: targets.where((t) => (t['target_month']?.toString().startsWith(m)) == true).toList()
      };

      if (GlobalUser.is_supervisor!) {
        availableEmployees = targets
            .map((t) => t['employee_id'][1].toString())
            .toSet()
            .toList()
          ..sort();
      }

      selectedMonth = availableMonths.isNotEmpty ? availableMonths.first : null;

      setState(() {
        isLoading = false;
      });
    } else {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr("employee_target_comparison"))),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(labelText: tr('month')),
                      value: selectedMonth,
                      onChanged: (value) => setState(() => selectedMonth = value),
                      items: availableMonths
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                    ),
                  ),
                  if (GlobalUser.is_supervisor!) SizedBox(width: 16),
                  if (GlobalUser.is_supervisor!)
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: InputDecoration(labelText: tr('employee')),
                        value: selectedEmployee,
                        onChanged: (value) => setState(() => selectedEmployee = value),
                        items: [
                          DropdownMenuItem(value: null, child: Text('All')),
                          ...availableEmployees
                              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        ],
                      ),
                    ),
                ],
              ),
              SizedBox(height: 12),
              ...((groupedByMonth[selectedMonth] ?? [])
                  .where((t) => !GlobalUser.is_supervisor! || selectedEmployee == null || t['employee_id'][1] == selectedEmployee)
                  .map((item) {
                final salesTarget = (item['sales_target'] ?? 0).toDouble();
                final actualSales = (item['actual_sales'] ?? 0).toDouble();
                final collectionTarget = (item['collection_target'] ?? 0).toDouble();
                final actualCollection = (item['actual_collection'] ?? 0).toDouble();
                final employeeName = item['employee_id'][1];
                final month = item['target_month']?.toString().substring(0, 7) ?? 'N/A';

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "$employeeName - $month",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        SizedBox(height: 12),
                        SizedBox(
                          height: 250,
                          child: BarChart(
                            BarChartData(
                              barTouchData: BarTouchData(
                                enabled: true,
                                touchTooltipData: BarTouchTooltipData(
                                  // tooltipBgColor: Colors.black87,
                                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                    final label = rodIndex == 0 ? 'Target' : 'Actual';
                                    return BarTooltipItem(
                                      '$label: ${rod.toY.toStringAsFixed(1)}',
                                      TextStyle(color: Colors.white),
                                    );
                                  },
                                ),
                              ),
                              titlesData: FlTitlesData(
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: true),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (value, _) {
                                      switch (value.toInt()) {
                                        case 0:
                                          return Text(tr('sales'));
                                        case 1:
                                          return Text(tr('collection'));
                                        default:
                                          return Text('');
                                      }
                                    },
                                  ),
                                ),
                              ),
                              borderData: FlBorderData(show: false),
                              barGroups: [
                                BarChartGroupData(
                                  x: 0,
                                  barRods: [
                                    BarChartRodData(
                                      toY: salesTarget,
                                      width: 12,
                                      color: Colors.grey,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    BarChartRodData(
                                      toY: actualSales,
                                      width: 12,
                                      color: AppGlobals.primaryColor,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                                BarChartGroupData(
                                  x: 1,
                                  barRods: [
                                    BarChartRodData(
                                      toY: collectionTarget,
                                      width: 12,
                                      color: Colors.grey,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    BarChartRodData(
                                      toY: actualCollection,
                                      width: 12,
                                      color: Colors.green,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              })
                  .toList())
            ],
          ),
        ),
      ),
    );
  }
}
