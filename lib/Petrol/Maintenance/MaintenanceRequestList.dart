import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/Petrol/Maintenance/MaintenanceCreateScreen.dart';
import 'package:xvanFieldOpt/Petrol/Maintenance/MaintenanceRequestDetailScreen.dart';
import 'package:xvanFieldOpt/Petrol/Maintenance/MaintenanceService/requests_by_employee.dart';
import 'package:xvanFieldOpt/Petrol/theme.dart';

class MaintenanceRequestList extends StatefulWidget {
  const MaintenanceRequestList({super.key});

  @override
  _MaintenanceRequestListState createState() => _MaintenanceRequestListState();
}

class _MaintenanceRequestListState extends State<MaintenanceRequestList> {
  List<dynamic> requests = [];
  List<dynamic> filtered = [];
  List<String> teamNames = ['All'];
  String selectedTeam = 'All';
  String searchQuery = '';
  DateTime? selectedDate;
  String sortOption = 'Latest';
  String groupBy = 'None';
  bool loading = true;

  bool showMyRequests = false; // toggle state
  final service = MaintenanceRequestService(); // service instance

  @override
  void initState() {
    super.initState();
    fetchMaintenanceRequests();
  }

  Future<void> fetchMaintenanceRequests() async {
    setState(() => loading = true);

    try {
      if (showMyRequests) {
        // Fetch only my requests via service
        requests = await service.fetchRequestsByEmployee(GlobalUser.employeeId!, limit: 100);
      } else {
        // Fetch all requests
        final uri = Uri.parse(AppGlobals.baseUrlGetRecords18);
        final body = jsonEncode({
          "jsonrpc": "2.0",
          "params": {"model": "maintenance.request", "sudo": 1, "limit": 100}
        });

        final response = await http.post(uri,
            headers: {"Content-Type": "application/json", "apikey": AppGlobals.apiKey},
            body: body);

        final data = json.decode(response.body);
        final result = data['result'];
        if (result['status'] == 200) {
          requests = result['response'];
        }
      }

      final uniqueTeams = <String>{};
      for (var r in requests) {
        final team = r['maintenance_team_id']?[1];
        if (team != null) uniqueTeams.add(team);
      }
      teamNames = ['All', ...uniqueTeams];

      applyFilter();
    } catch (e) {
      print("Error fetching requests: $e");
    } finally {
      setState(() => loading = false);
    }
  }

  void applyFilter() {
    setState(() {
      filtered = requests.where((req) {
        final nameMatch =
            req['name']?.toLowerCase()?.contains(searchQuery.toLowerCase()) ?? false;
        final dateMatch = selectedDate == null ||
            req['request_date'] == selectedDate!.toIso8601String().substring(0, 10);
        final teamMatch =
            selectedTeam == 'All' || req['maintenance_team_id']?[1] == selectedTeam;
        return nameMatch && dateMatch && teamMatch;
      }).toList();

      if (sortOption == 'Priority') {
        filtered.sort((a, b) => (b['priority'] ?? '').toString()
            .compareTo((a['priority'] ?? '').toString()));
      } else {
        filtered.sort((a, b) => (b['request_date'] ?? '').toString()
            .compareTo((a['request_date'] ?? '').toString()));
      }
    });
  }

  List<Widget> buildGroupedList() {
    if (groupBy == 'None') {
      return filtered.map(buildCard).toList();
    }

    Map<String, List<dynamic>> grouped = {};
    for (var req in filtered) {
      String key = groupBy == 'Team'
          ? (req['maintenance_team_id']?[1] ?? 'No Team')
          : (req['request_date'] ?? 'No Date');
      grouped.putIfAbsent(key, () => []).add(req);
    }

    List<Widget> widgets = [];
    grouped.forEach((groupKey, items) {
      widgets.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          groupKey,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: petrol_primary),
        ),
      ));
      widgets.addAll(items.map(buildCard));
    });

    return widgets;
  }

  Widget buildCard(dynamic req) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: petrol_card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                req['name'] ?? 'No Title',
                style: TextStyle(
                    color: petrol_text_dark, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            Chip(
              label: Text(req['stage_id']?[1] ?? 'Unknown',
                  style: TextStyle(color: Colors.white)),
              backgroundColor: req['done'] == true ? Colors.green : Colors.orange,
            )
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 6),
            Text("📅 ${req['request_date'] ?? '-'}",
                style: TextStyle(color: petrol_text_light, fontSize: 13)),
            Text("🛠️ ${req['equipment_id']?[1] ?? '-'}",
                style: TextStyle(color: petrol_text_light, fontSize: 13)),
            Text("👷 ${req['maintenance_team_id']?[1] ?? '-'}",
                style: TextStyle(color: petrol_text_light, fontSize: 13)),
            if (req['google_maps_url'] != null && req['google_maps_url'] != false)
              Padding(
                padding: const EdgeInsets.only(top: 6.0),
                child: InkWell(
                  onTap: () => _launchMap(req['google_maps_url']),
                  child: Text("📍 View on Map",
                      style: TextStyle(
                          color: petrol_accent,
                          fontSize: 13,
                          decoration: TextDecoration.underline)),
                ),
              ),
          ],
        ),
        trailing: Icon(Icons.chevron_right, color: petrol_primary, size: 24),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MaintenanceRequestDetailScreen(request: req),
            ),
          );
        },
      ),
    );
  }

  Future<void> _launchMap(String url) async {
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Cannot open map')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: petrol_bg,
      appBar: AppBar(
        title: Text(tr('maintenance_requests')),
        backgroundColor: petrol_primary,
        foregroundColor: Colors.white,
        actions: [
          Row(
            children: [
              Text('My Requests', style: TextStyle(color: Colors.white, fontSize: 13)),
              Switch(
                value: showMyRequests,
                onChanged: (val) {
                  setState(() => showMyRequests = val);
                  fetchMaintenanceRequests();
                },
                activeColor: petrol_accent,
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search by name',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onChanged: (val) {
                          searchQuery = val;
                          applyFilter();
                        },
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.calendar_today, color: petrol_primary),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2023),
                          lastDate: DateTime(2026),
                        );
                        if (picked != null) {
                          selectedDate = picked;
                          applyFilter();
                        }
                      },
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<String>(
                        value: selectedTeam,
                        isExpanded: true,
                        items: teamNames
                            .map((team) => DropdownMenuItem(value: team, child: Text(team)))
                            .toList(),
                        onChanged: (value) {
                          selectedTeam = value!;
                          applyFilter();
                        },
                      ),
                    ),
                    SizedBox(width: 12),
                    DropdownButton<String>(
                      value: sortOption,
                      items: ['Latest', 'Priority']
                          .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
                          .toList(),
                      onChanged: (val) {
                        sortOption = val!;
                        applyFilter();
                      },
                    ),
                    SizedBox(width: 12),
                    DropdownButton<String>(
                      value: groupBy,
                      items: ['None', 'Team', 'Date']
                          .map((g) =>
                          DropdownMenuItem(value: g, child: Text('Group by $g')))
                          .toList(),
                      onChanged: (val) {
                        groupBy = val!;
                        applyFilter();
                      },
                    ),
                  ],
                ),
                if (selectedDate != null || selectedTeam != 'All' || searchQuery.isNotEmpty)
                  Row(
                    children: [
                      if (selectedDate != null)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blueGrey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: petrol_accent),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_today, size: 14, color: petrol_accent),
                              SizedBox(width: 4),
                              Text(selectedDate!.toLocal().toString().split(' ')[0],
                                  style: TextStyle(color: petrol_primary)),
                            ],
                          ),
                        ),
                      Spacer(),
                      TextButton.icon(
                        icon: Icon(Icons.clear, color: petrol_accent),
                        label: Text("Clear Filters", style: TextStyle(color: petrol_accent)),
                        onPressed: () {
                          setState(() {
                            selectedDate = null;
                            selectedTeam = 'All';
                            searchQuery = '';
                          });
                          applyFilter();
                        },
                      ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Showing ${filtered.length} of ${requests.length} results',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: petrol_text_light),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: fetchMaintenanceRequests,
              child: loading
                  ? Center(child: CircularProgressIndicator(color: petrol_accent))
                  : ListView(
                padding: EdgeInsets.all(12),
                children: buildGroupedList(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: petrol_accent,
        icon: Icon(Icons.add),
        label: Text("New Request"),
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MaintenanceCreateScreen(equipmentId: 1)),
          );
          if (result == true) {
            fetchMaintenanceRequests();
          }
        },
      ),
    );
  }
}
