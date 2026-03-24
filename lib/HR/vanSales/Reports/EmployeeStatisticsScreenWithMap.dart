import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:fl_chart/fl_chart.dart';

class EmployeeStatisticsScreen2 extends StatefulWidget {
  const EmployeeStatisticsScreen2({super.key});

  @override
  _EmployeeStatisticsScreenState2 createState() => _EmployeeStatisticsScreenState2();
}

class _EmployeeStatisticsScreenState2 extends State<EmployeeStatisticsScreen2> with SingleTickerProviderStateMixin {
  List<dynamic> employees = [];
  List<dynamic> filteredEmployees = [];
  bool isLoading = true;
  String searchQuery = "";
  String selectedFilter = "this_year";
  bool hideZeroVisits = true;
  late AnimationController _animationController;

  late MapController _mapController;
  List<Marker> _markers = [];




  int? selectedEmployeeId;
  final ScrollController _scrollController = ScrollController();



  @override
  void initState() {
    super.initState();
    fetchEmployeeStats();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 500),
    );
    _mapController = MapController();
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
          "fields": [
            "name", "visit_count", "successful_visit_count", "total_sales_amount",
            "total_payment_amount", "stock_current_value", "journal_balance", "total_customer_debit", "max_customer_credit_limit",
            "yesterday_visit_count", "this_week_visit_count", "this_month_visit_count", "last_month_visit_count",
            "last_30_days_visit_count", "last_90_days_visit_count", "this_year_visit_count", "last_year_visit_count",
            "today_visit_count", "today_successful_visit_count", "today_total_sales_amount", "today_total_payment_amount",
            "this_month_successful_visit_count", "this_month_total_sales_amount", "this_month_total_payment_amount",
            "last_month_successful_visit_count", "last_month_total_sales_amount", "last_month_total_payment_amount",
            "yesterday_successful_visit_count", "yesterday_total_sales_amount", "yesterday_total_payment_amount",
            "this_year_successful_visit_count", "this_year_total_sales_amount", "this_year_total_payment_amount",
            "last_year_successful_visit_count", "last_year_total_sales_amount", "last_year_total_payment_amount",
            "latest_latitude", "latest_longitude", "latest_gps_time", "is_moving"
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
        _populateMarkers();
        isLoading = false;
      });
    }
  }

  void applyFilter() {
    List<dynamic> temp = employees .where((emp) {
      final matchesSearch = emp["name"].toLowerCase().contains(searchQuery.toLowerCase());
      final hasVisits = getVisitCount(emp) > 0 || !hideZeroVisits;
      return matchesSearch && hasVisits;
    })
      .toList();

    temp.sort((a, b) => getVisitCount(b).compareTo(getVisitCount(a)));

    setState(() {
      filteredEmployees = temp;
      _animationController.forward(from: 0);
    });
  }

  Future<void> _populateMarkers() async {
    List<Marker> newMarkers = [];

    for (var emp in employees) {
      if (emp["latest_latitude"] != null && emp["latest_longitude"] != null) {
        final lat = double.tryParse(emp["latest_latitude"].toString());
        final lng = double.tryParse(emp["latest_longitude"].toString());

        if (lat != null && lng != null) {
          final isMoving = emp["is_moving"] == true;
          newMarkers.add(
            Marker(
              width: 80,
              height: 80,
              point: LatLng(lat, lng),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    selectedEmployeeId = emp["id"];
                  });
                  _mapController.move(LatLng(lat, lng), 12);
                  _scrollToEmployee(emp["id"]);
                },
                child: Icon(
                  Icons.location_pin,
                  size: 40,
                  color: isMoving ? Colors.green : Colors.red,
                ),
              ),
            ),
          );
        }
      }
    }

    setState(() {
      _markers = newMarkers;
    });

    await Future.delayed(Duration(seconds: 2));
    _fitMapToMarkers();
  }



  void _showEmployeeDetails(Map<String, dynamic> emp) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(emp["name"] ?? "Employee"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("${tr("visits")}: ${getVisitCount(emp)}"),
              Text("${tr("stock")}: ${emp["stock_current_value"] ?? "-"}"),
              Text( "${tr("sales")}: ${emp["total_sales_amount"] ?? "-"}"),
              Text("${tr("payments")}: ${emp["total_payment_amount"] ?? "-"}"),
              Text("${tr("journal_balance")}: ${emp["journal_balance"] ?? "-"}"),
            ],
          ),
          actions: [
            TextButton(
              child: Text(tr("close")),
              onPressed: () => Navigator.of(context).pop(),
            )
          ],
        );
      },
    );
  }


  void _fitMapToMarkers() {
    if (_markers.isEmpty) return;
    // if (!_mapController.ready) return; // <-- IMPORTANT: Wait until the map is ready
    var validMarkers = _markers.where((m) => m.point.latitude != 0.0 && m.point.longitude != 0.0).toList();

    if (validMarkers.isEmpty) return; // No valid markers to fit!


    var latitudes = validMarkers.map((m) => m.point.latitude).toList();
    var longitudes = validMarkers.map((m) => m.point.longitude).toList();

    var latMin = latitudes.reduce((a, b) => a < b ? a : b);
    var latMax = latitudes.reduce((a, b) => a > b ? a : b);
    var lngMin = longitudes.reduce((a, b) => a < b ? a : b);
    var lngMax = longitudes.reduce((a, b) => a > b ? a : b);

    var bounds = LatLngBounds(LatLng(latMin, lngMin), LatLng(latMax, lngMax));
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(50),
      ),
    );

    // _mapController.fitBounds(
    //   bounds,
    //   options: FitBoundsOptions(padding: EdgeInsets.all(50)),
    // );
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
              child: SizedBox(
                height: 300,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child:
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      // center: LatLng(24.7136, 46.6753),
                      // zoom: 6,
                      onMapReady: () {
                        _fitMapToMarkers(); // <-- Now map is surely ready
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                        subdomains: ['a', 'b', 'c'],
                        userAgentPackageName: 'com.example.cashvan0',
                      ),
                      MarkerLayer(
                        markers: _markers,
                      ),
                    ],
                  )
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: buildFilterChips(),
            ),
            AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return ListView.builder(
                  controller: _scrollController,
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  itemCount: filteredEmployees.length,
                  itemBuilder: (context, index) {
                    final emp = filteredEmployees[index];
                    final animationValue = Curves.easeOut.transform(_animationController.value.clamp(0.0, 1.0));
                    return Opacity(
                      opacity: animationValue,
                      child: Transform.translate(
                        offset: Offset(0, (1 - animationValue) * 20),
                        child: buildEmployeeCard(emp),
                      ),
                    );
                  },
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

  Widget buildEmployeeCard(Map<String, dynamic> emp) {
    bool isSelected = emp["id"] == selectedEmployeeId;
    List<Widget> stats = [buildStatTile(tr("visits"), getVisitCount(emp))];

    switch (selectedFilter) {
      case "today":
      case "yesterday":
      case "this_month":
      case "last_month":
      case "this_year":
      case "last_year":
        stats.addAll([
          buildStatTile(tr("successful"), emp["${selectedFilter}_successful_visit_count"] ?? 0),
          buildStatTile(tr("sales"), emp["${selectedFilter}_total_sales_amount"] ?? 0),
          buildStatTile(tr("payments"), emp["${selectedFilter}_total_payment_amount"] ?? 0),
        ]);
        break;
    }

    stats.addAll([
      buildStatTile(tr("stock"), emp["stock_current_value"]),
      buildStatTile(tr("journal"), emp["journal_balance"]),
      buildStatTile(tr("debit"), emp["total_customer_debit"]),
      buildStatTile(tr("credit_limit"), emp["max_customer_credit_limit"]),
    ]);

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedEmployeeId = emp["id"];
        });

        if (emp["latest_latitude"] != null && emp["latest_longitude"] != null) {
          double? lat = double.tryParse(emp["latest_latitude"].toString());
          double? lng = double.tryParse(emp["latest_longitude"].toString());
          if (lat != null && lng != null) {
            _mapController.move(LatLng(lat, lng), 12);
          }
        }
      },
      child: Card(
        color: isSelected ? AppGlobals.primaryColor[50] : null,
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




  void _scrollToEmployee(int id) {
    int index = filteredEmployees.indexWhere((e) => e["id"] == id);
    if (index != -1) {
      _scrollController.animateTo(
        index * 220.0, // Adjust to your card height
        duration: Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }
  Widget buildEmployeeCardx(Map<String, dynamic> emp) {
    bool isSelected = emp["id"] == selectedEmployeeId;

    List<Widget> stats = [buildStatTile(tr("visits"), getVisitCount(emp))];
    // ... (same logic for stats)

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedEmployeeId = emp["id"];
        });

        if (emp["latest_latitude"] != null && emp["latest_longitude"] != null) {
          double? lat = double.tryParse(emp["latest_latitude"].toString());
          double? lng = double.tryParse(emp["latest_longitude"].toString());
          if (lat != null && lng != null) {
            _mapController.move(LatLng(lat, lng), 12);
          }
        }
      },
      child: Card(
        color: isSelected ? AppGlobals.primaryColor[50] : null,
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
      ),
    );
  }

}
