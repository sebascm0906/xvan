import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/Petrol/theme.dart';
import 'package:geolocator/geolocator.dart';

class MaintenanceCreateScreen extends StatefulWidget {
  final int? equipmentId; // optional
  const MaintenanceCreateScreen({super.key, this.equipmentId});

  @override
  _MaintenanceCreateScreenState createState() =>
      _MaintenanceCreateScreenState();
}

class _MaintenanceCreateScreenState extends State<MaintenanceCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  List<dynamic> equipmentList = [];
  dynamic selectedEquipment;
  bool loading = false;
  double? gpsLat;
  double? gpsLong;

  @override
  void initState() {
    super.initState();
    fetchEquipmentList();
  }

  Future<void> fetchEquipmentList() async {
    final uri = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {"model": "maintenance.equipment", "sudo": 1, "limit": 100}
    });

    try {
      final response = await http.post(
        uri,
        headers: {
          "Content-Type": "application/json",
          "apikey": AppGlobals.apiKey,
        },
        body: body,
      );

      final data = json.decode(response.body);
      final result = data['result'];
      if (result['status'] == 200) {
        setState(() {
          equipmentList = result['response'];
          if (widget.equipmentId != null) {
            selectedEquipment = equipmentList.firstWhere(
                  (e) => e['id'] == widget.equipmentId,
              orElse: () => null,
            );
          }
        });
      }
    } catch (e) {
      print("Equipment fetch error: $e");
    }
  }

  Future<void> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Location services are disabled.")));
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Location permissions are denied.")));
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Location permissions are permanently denied.")));
      return;
    }

    final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    setState(() {
      gpsLat = position.latitude;
      gpsLong = position.longitude;
    });
  }

  Future<void> submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => loading = true);

    final uri = Uri.parse(AppGlobals.apiUrlCreateUpdate);
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "maintenance.request",
        "method": "create",
        "sudo": 1,
        "dict": {
          "name": nameController.text.trim(),
          "description": descriptionController.text.trim(),
          "equipment_id": selectedEquipment['id'],
          "gps_lat": gpsLat ?? 0,
          "gps_long": gpsLong ?? 0
        }
      }
    });

    try {
      final response = await http.post(
        uri,
        headers: {
          "Content-Type": "application/json",
          "apikey": AppGlobals.apiKey,
        },
        body: body,
      );

      final data = json.decode(response.body);
      final result = data['result'];
      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  "Created successfully with ID: ${result['id']}")),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to create request")),
        );
      }
    } catch (e) {
      print("Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error occurred while creating request")),
      );
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text('New Maintenance Request'),
          backgroundColor: petrol_primary,
          foregroundColor: Colors.white),
      backgroundColor: petrol_bg,
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              DropdownButtonFormField<dynamic>(
                value: selectedEquipment,
                decoration: InputDecoration(
                  labelText: 'Select Equipment',
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: equipmentList.map((item) {
                  return DropdownMenuItem(
                    value: item,
                    child: Text(item['name'] ?? 'Unnamed'),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() => selectedEquipment = val);
                },
                validator: (val) {
                  if (val == null) return 'Please select equipment';
                  return null;
                },
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Request Title',
                  filled: true,
                  fillColor: Colors.white,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Title is required';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: descriptionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Description',
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              SizedBox(height: 12),
              ElevatedButton.icon(
                icon: Icon(Icons.my_location, color: Colors.white),
                label: Text(
                  gpsLat != null && gpsLong != null
                      ? "Location Captured ($gpsLat, $gpsLong)"
                      : "Capture Current Location",
                  style: TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: petrol_accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: getCurrentLocation,
              ),
              SizedBox(height: 20),
              loading
                  ? CircularProgressIndicator(color: petrol_accent)
                  : ElevatedButton.icon(
                icon: Icon(Icons.save, color: Colors.white),
                label: Text("Create Request",
                    style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: petrol_primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
