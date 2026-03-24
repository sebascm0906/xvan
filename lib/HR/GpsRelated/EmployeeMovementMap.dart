
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:url_launcher/url_launcher.dart';

class EmployeeMovementMap extends StatefulWidget {
  const EmployeeMovementMap({super.key});

  @override
  _EmployeeMovementMapState createState() => _EmployeeMovementMapState();
}

class _EmployeeMovementMapState extends State<EmployeeMovementMap> {
  List<Map<String, dynamic>> gpsPoints = [];
  List<Map<String, dynamic>> allPoints = [];
  List<String> availableDays = [];

  bool showLatestOnly = true;
  bool isLoading = false;

  int selectedDayIndex = 0;
  int selectedHour = DateTime.now().hour;
  int selectedMinute = DateTime.now().minute;

  @override
  void initState() {
    super.initState();
    fetchMovementData();
  }

  Future<void> fetchMovementData() async {
    setState(() => isLoading = true);

    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${AppGlobals.apiKey}',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "model": "os.employee.gps.history",
          "sudo": 1,
          "limit": 1000,
        }
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final records = data['result']['response'];

      allPoints = records
          .map<Map<String, dynamic>>((item) => {
        'point': LatLng(item['latitude'], item['longitude']),
        'timestamp': DateTime.parse(item['timestamp']),
        'employee': item['employee_id'][1],
        'date': item['timestamp'].toString().split(' ').first,
        'time': item['timestamp'].toString().split(' ').last,
        'speed': item['speed']
      })
          .toList();

      final daySet = allPoints.map((p) => p['date'] as String).toSet().toList()
        ..sort();
      availableDays = daySet;
      selectedDayIndex = availableDays.length - 1;

      applyFilters();
    }

    setState(() => isLoading = false);
  }

  void applyFilters() {
    if (availableDays.isEmpty) return;

    String selectedDay = availableDays[selectedDayIndex];
    DateTime selectedDateTime = DateTime.parse(selectedDay).add(
      Duration(hours: selectedHour, minutes: selectedMinute),
    );

    List<Map<String, dynamic>> points = allPoints;

    if (showLatestOnly) {
      final Map<String, Map<String, dynamic>> latestMap = {};
      for (var p in points) {
        final emp = p['employee'];
        if (!latestMap.containsKey(emp) ||
            p['timestamp'].isAfter(latestMap[emp]!['timestamp'])) {
          latestMap[emp] = p;
        }
      }
      points = latestMap.values.toList();
    } else {
      points = points
          .where((p) => p['timestamp'].isBefore(selectedDateTime))
          .toList();
    }

    setState(() {
      gpsPoints = points;
    });
  }

  void openGoogleMaps(LatLng point) async {
    final url = 'https://www.google.com/maps/search/?api=1&query=${point.latitude},${point.longitude}';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  Widget _buildDataTable(Map<String, dynamic> point) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Table(
            border: TableBorder.all(color: Colors.grey.shade300),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            columnWidths: const {
              0: IntrinsicColumnWidth(),
              1: FlexColumnWidth(),
            },
            children: [
              _row(tr("employee"), point['employee']),
              _row(tr("date"), point['date']),
              _row(tr("time"), point['time']),
              _row(tr("speed"), '${point['speed'] ?? 0} km/h'),
              _row(tr("latitude"), point['point'].latitude.toStringAsFixed(6)),
              _row(tr("longitude"), point['point'].longitude.toStringAsFixed(6)),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            icon: Icon(Icons.map),
            label: Text(tr("open_in_google_maps")),
            onPressed: () => openGoogleMaps(point['point']),
          )
        ],
      ),
    );
  }

  TableRow _row(String label, String value) {
    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(value),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<LatLng> path = gpsPoints.map((e) => e['point'] as LatLng).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(tr("employee_movement")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 5,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: showLatestOnly,
                    onChanged: (val) {
                      setState(() {
                        showLatestOnly = val!;
                        applyFilters();
                      });
                    },
                  ),
                    Text(tr("latest_location_only")),
                ],
              ),
              if (availableDays.isNotEmpty) ...[
                Row(
                  children: [
                    Text("${tr("day")}: ${availableDays[selectedDayIndex]}"),
                    Expanded(
                      child: Slider(
                        value: selectedDayIndex.toDouble(),
                        min: 0,
                        max: (availableDays.length - 1).toDouble(),
                        divisions: availableDays.length - 1,
                        label: availableDays[selectedDayIndex],
                        onChanged: (val) {
                          setState(() => selectedDayIndex = val.toInt());
                          applyFilters();
                        },
                      ),
                    ),
                  ],
                ),
              ],
              Row(
                children: [
                  Text("${tr("hour")}: $selectedHour"),
                  Expanded(
                    child: Slider(
                      value: selectedHour.toDouble(),
                      min: 0,
                      max: 23,
                      divisions: 23,
                      label: "$selectedHour",
                      onChanged: (val) {
                        setState(() => selectedHour = val.toInt());
                        applyFilters();
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text("${tr("minute")}: $selectedMinute"),
                  Expanded(
                    child: Slider(
                      value: selectedMinute.toDouble(),
                      min: 0,
                      max: 59,
                      divisions: 59,
                      label: "$selectedMinute",
                      onChanged: (val) {
                        setState(() => selectedMinute = val.toInt());
                        applyFilters();
                      },
                    ),
                  ),
                ],
              ),
              ElevatedButton.icon(
                icon: Icon(Icons.download),
                label: Text(tr("reload_data")),
                onPressed: fetchMovementData,
              ),
            ],
          ),
          Expanded(
            child: isLoading
                ? Center(child: CircularProgressIndicator())
                : FlutterMap(
              options: MapOptions(
                initialCenter: path.isNotEmpty ? path.first : LatLng(0, 0),
                initialZoom: 14.0,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                  'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                  subdomains: ['a', 'b', 'c'],
                  userAgentPackageName: 'com.cashvan0.app',
                ),
                MarkerLayer(
                  markers: gpsPoints.map((pointData) {
                    // Check if it's latest for this employee
                    final employee = pointData['employee'];
                    final employeePoints = gpsPoints
                        .where((p) => p['employee'] == employee)
                        .toList()
                      ..sort((a, b) => b['timestamp'].compareTo(a['timestamp']));
                    final latest = employeePoints.isNotEmpty ? employeePoints.first : null;
                    final isLatest = pointData == latest;

                    final isMoving = (pointData['speed'] ?? 0) > 0;
                    final markerColor = isLatest
                        ? (isMoving ? Colors.blue : Colors.grey)
                        : Colors.red;

                    return Marker(
                      point: pointData['point'],
                      width: 150,
                      height: isLatest ? 120 : 32,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            builder: (_) => _buildDataTable(pointData),
                          );
                        },
                        child: Column(
                          children: [
                            Icon(Icons.location_on,
                                color: markerColor, size: 32),
                            if (isLatest)
                              Container(
                                padding: EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("${pointData['employee']}",
                                        style: TextStyle(fontSize: 10)),
                                    Text("${tr("date")}: ${pointData['date']} ${pointData['time']}",
                                        style: TextStyle(fontSize: 10)),
                                    if ((pointData['speed'] ?? 0) > 0)
                                      Text("${tr("speed")}: ${pointData['speed']} km/h",
                                          style: TextStyle(fontSize: 10)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                )
              ],
            ),
          ),
        ],
      ),
    );
  }
}
