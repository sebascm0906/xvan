import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:fl_chart/fl_chart.dart';

class EmployeeStatisticsScreen extends StatefulWidget {
  const EmployeeStatisticsScreen({super.key});

  @override
  _EmployeeStatisticsScreenState createState() => _EmployeeStatisticsScreenState();
}

class _EmployeeStatisticsScreenState extends State<EmployeeStatisticsScreen> with SingleTickerProviderStateMixin {
  List<dynamic> employees = [];
  List<dynamic> filteredEmployees = [];
  bool isLoading = true;
  String searchQuery = "";
  String selectedFilter = "this_year";
  bool hideZeroVisits = true;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    fetchEmployeeStats();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 500),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> fetchEmployeeStats() async {
    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        'Content-Type': 'application/json',
        'api_key': AppGlobals.apiKey,
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "model": "hr.employee",
          "fields": ["name", "visit_count", "successful_visit_count", "total_sales_amount",
            "total_payment_amount", "stock_current_value", "journal_balance", "total_customer_debit", "max_customer_credit_limit",
            "yesterday_visit_count", "this_week_visit_count", "this_month_visit_count", "last_month_visit_count", "last_30_days_visit_count", "last_90_days_visit_count",
            "this_year_visit_count", "last_year_visit_count", "today_visit_count", "today_successful_visit_count", "today_total_sales_amount", "today_total_payment_amount",
            "this_month_successful_visit_count", "this_month_total_sales_amount", "this_month_total_payment_amount",
            "last_month_successful_visit_count", "last_month_total_sales_amount", "last_month_total_payment_amount",
            "yesterday_successful_visit_count", "yesterday_total_sales_amount", "yesterday_total_payment_amount",
            "this_year_successful_visit_count", "this_year_total_sales_amount", "this_year_total_payment_amount",
            "last_year_successful_visit_count", "last_year_total_sales_amount", "last_year_total_payment_amount"
            ,
            "latest_latitude",
            "latest_longitude",
            "latest_gps_time",
            "is_moving"
          ],
          // "domain": [["parent_id", "=", 1]],
          "sudo": 1,
          "limit": 199
        }
      }),
    );

    final decoded = jsonDecode(response.body);
    if (decoded["result"] != null && decoded["result"]["status"] == 200) {
      setState(() {
        employees = decoded["result"]["response"];
        applyFilter();
        isLoading = false;
      });
    }
  }

  void applyFilter() {
    List<dynamic> temp = employees.where((emp) {
      final matchesSearch = emp["name"].toLowerCase().contains(searchQuery.toLowerCase());
      final hasVisits = getVisitCount(emp) > 0 || !hideZeroVisits;
      return matchesSearch && hasVisits;
    }).toList();
    // temp = employees;///temp tarek
    temp.sort((a, b) => getVisitCount(b).compareTo(getVisitCount(a)));

    setState(() {
      filteredEmployees = temp;
      _animationController.forward(from: 0); // Restart animation
    });
  }

  int getVisitCount(Map<String, dynamic> emp) {
    switch (selectedFilter) {
      case "this_year": return emp["this_year_visit_count"] ?? 0;
      case "last_year": return emp["last_year_visit_count"] ?? 0;
      case "yesterday": return emp["yesterday_visit_count"] ?? 0;
      case "today": return emp["today_visit_count"] ?? 0;
      case "this_month": return emp["this_month_visit_count"] ?? 0;
      case "last_month": return emp["last_month_visit_count"] ?? 0;
      default: return emp["visit_count"] ?? 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 2,
        title: Row(
          children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(
                  hintText: tr("search_employee"),
                  prefixIcon: Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.grey[200],
                  contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) {
                  searchQuery = value;
                  applyFilter();
                },
              ),
            ),
            SizedBox(width: 8),
            Switch(
              value: hideZeroVisits,
              onChanged: (val) {
                setState(() {
                  hideZeroVisits = val;
                  applyFilter();
                });
              },
            )
          ],
        ),
        iconTheme: IconThemeData(color: Colors.black),
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: buildFilterChips(),
            ),
            AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return Column(
                  children: filteredEmployees.asMap().entries.map((entry) {
                    final index = entry.key;
                    final emp = entry.value;
                    final animationValue = Curves.easeOut.transform(
                      _animationController.value.clamp(0.0, 1.0),
                    );
                    return Opacity(
                      opacity: animationValue,
                      child: Transform.translate(
                        offset: Offset(0, (1 - animationValue) * 20),
                        child: buildEmployeeCard(emp),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            SizedBox(height: 12),
            buildChartsSection(),
          ],
        ),
      ),
    );
  }

  Widget buildChartsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle(tr("visits_bar_chart")),
        Container(height: 250, padding: EdgeInsets.all(8), child: buildBarChart()),
        sectionTitle(tr("visits_pie_chart")),
        Container(height: 250, padding: EdgeInsets.all(8), child: buildPieChart()),
        sectionTitle(tr("visits_line_chart")),
        Container(height: 250, padding: EdgeInsets.all(8), child: buildLineChart()),
      ],
    );
  }

  Widget sectionTitle(String text) => Padding(
    padding: const EdgeInsets.all(12.0),
    child: Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
  );

  Widget buildFilterChips() {
    final filters = {
      "today": tr("today"),
      "yesterday": tr("yesterday"),
      // "this_week": "This Week",
      "this_month": tr("this_month"),
      "last_month": tr("last_month"),
      "this_year": tr("this_year"),
      "last_year": tr("last_year"),
    };

    return Wrap(
      spacing: 8,
      children: filters.entries.map((entry) {
        return FilterChip(
          label: Text(entry.value),
          selected: selectedFilter == entry.key,
          onSelected: (_) {
            setState(() {
              selectedFilter = entry.key;
              applyFilter();
            });
          },
        );
      }).toList(),
    );
  }

// Keep your existing buildPieChart, buildLineChart, buildBarChart, buildEmployeeCard, buildStatTile

  Widget buildEmployeeCard(Map<String, dynamic> emp) {
    List<Widget> stats = [buildStatTile(tr("visits"), getVisitCount(emp))];

    switch (selectedFilter) {
      case "today":
        stats.addAll([
          buildStatTile(tr("successful"), emp["today_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["today_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["today_total_payment_amount"] ?? 0),
        ]);
        break;
      case "yesterday":
        stats.addAll([
          buildStatTile(tr("successful"), emp["yesterday_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["yesterday_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["yesterday_total_payment_amount"] ?? 0),
        ]);
        break;
      case "this_month":
        stats.addAll([
          buildStatTile(tr("successful"), emp["this_month_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["this_month_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["this_month_total_payment_amount"] ?? 0),
        ]);
        break;
      case "last_month":
        stats.addAll([
          buildStatTile(tr("successful"), emp["last_month_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["last_month_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["last_month_total_payment_amount"] ?? 0),
        ]);
        break;
      case "this_year":
        stats.addAll([
          buildStatTile(tr("successful"), emp["this_year_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["this_year_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["this_year_total_payment_amount"] ?? 0),
        ]);
        break;
      case "last_year":
        stats.addAll([
          buildStatTile(tr("successful"), emp["last_year_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["last_year_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["last_year_total_payment_amount"] ?? 0),
        ]);
        break;
    }

    stats.addAll([
      buildStatTile(tr("stock"), emp["stock_current_value"]),
      buildStatTile(tr("journal"), emp["journal_balance"]),
      buildStatTile(tr("debit"), emp["total_customer_debit"]),
      buildStatTile(tr("credit_limit"), emp["max_customer_credit_limit"]),
    ]);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: EdgeInsets.all(12),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emp["name"], style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Wrap(spacing: 16, runSpacing: 12, children: stats),
          ],
        ),
      ),
    );
  }
  Widget buildStatTile(String label, dynamic value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontWeight: FontWeight.bold)),
        Text(value != null ? value.toString() : "-"),
        SizedBox(height: 8),
      ],
    );
  }

  Widget buildPieChart() {
    return PieChart(
      PieChartData(
        sections: filteredEmployees.map((emp) {
          return PieChartSectionData(
            value: getVisitCount(emp).toDouble(),
            title: emp["name"],
            radius: 50,
          );
        }).toList(),
        sectionsSpace: 2,
        centerSpaceRadius: 30,
      ),
    );
  }
  Widget buildLineChart() {
    return LineChart(
      LineChartData(
        titlesData: FlTitlesData(show: true),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: filteredEmployees.asMap().entries.map((entry) {
              int x = entry.key;
              var emp = entry.value;
              return FlSpot(x.toDouble(), getVisitCount(emp).toDouble());
            }).toList(),
            isCurved: true,
            // colors: [Colors.blue],
            barWidth: 3,
            belowBarData: BarAreaData(show: false),
          )
        ],
      ),
    );
  }
  Widget buildBarChart() {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        // titlesData: FlTitlesData(show: true, leftTitles: SideTitles(showTitles: true), bottomTitles: SideTitles(showTitles: true)),
        borderData: FlBorderData(show: false),
        barGroups: filteredEmployees.asMap().entries.map((entry) {
          int i = entry.key;
          var emp = entry.value;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(toY: getVisitCount(emp).toDouble(), width: 16),
            ],
          );
        }).toList(),
      ),
    );
  }
}

