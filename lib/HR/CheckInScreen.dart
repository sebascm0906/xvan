// import 'dart:convert';
//
// import 'package:xvanFieldOpt/Constants.dart';
// import 'package:xvanFieldOpt/HR/api/LocationCoordinatesService.dart';
// import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
// import 'package:xvanFieldOpt/HR/util/gps_util.dart';
// import 'package:flutter/material.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:easy_localization/easy_localization.dart';
// import 'package:http/http.dart' as http;
//
//
// class CheckInScreen extends StatefulWidget {
//   const CheckInScreen({super.key});
//
//   @override
//   State<CheckInScreen> createState() => _CheckInScreenState();
// }
//
// class _CheckInScreenState extends State<CheckInScreen> {
//   final TextEditingController _employeeIdController = TextEditingController();
//   double? _latitude;
//   double? _longitude;
//   String? _city = "Fetching...";
//   String? _locationName = "Fetching...";
//   bool _isLoading = false;
//   bool _gpsReady = false;
//   bool _showExtraInfo = false;
//   final LocationCoordinatesService _locationService = LocationCoordinatesService();
//
//   @override
//   void initState() {
//     super.initState();
//     _employeeIdController.text = GlobalUser.employeeId.toString();
//     _getCurrentLocation();
//   }
//
//   Future<void> _getCurrentLocation() async {
//     bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
//     if (!serviceEnabled) {
//       setState(() => _gpsReady = false);
//       return;
//     }
//
//     LocationPermission permission = await Geolocator.checkPermission();
//     if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
//       await Geolocator.requestPermission();
//       permission = await Geolocator.checkPermission();
//       if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
//         setState(() => _gpsReady = false);
//         return;
//       }
//     }
//
//     final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
//     setState(() {
//       _latitude = position.latitude;
//       _longitude = position.longitude;
//       _gpsReady = true;
//     });
//
//     _getCityName(_latitude!, _longitude!);
//     _determineLocationName(_latitude!, _longitude!);
//   }
//
//   Future<void> _getCityName(double latitude, double longitude) async {
//     try {
//       List<Placemark> placemarks = await placemarkFromCoordinates(latitude, longitude);
//       setState(() => _city = placemarks.first.locality ?? tr("unknown_city"));
//     } catch (e) {
//       _showSnackbar("${tr("error_fetching_city")}: $e");
//     }
//   }
//
//   Future<void> _determineLocationName(double latitude, double longitude) async {
//     try {
//       final locations = await _locationService.fetchLocationCoordinates();
//       for (var location in locations) {
//         double distance = calculateDistance(latitude, longitude, location["starting_lat"], location["starting_long"]);
//         if (distance <= location["circle_range"]) {
//           setState(() => _locationName = location["name"]);
//           return;
//         }
//       }
//       setState(() => _locationName = tr("no_location_in_range"));
//     } catch (e) {
//       _showSnackbar("${tr("error_fetching_location")}: $e");
//     }
//   }
//
//   void _showSnackbar(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final orientation = MediaQuery.of(context).orientation;
//     return Scaffold(
//       resizeToAvoidBottomInset: true,
//       backgroundColor: Colors.grey[100],
//       body: _gpsReady
//           ? Padding(
//         padding: const EdgeInsets.all(16.0),
//         child: orientation == Orientation.portrait
//             ? _buildPortraitLayout()
//             : _buildLandscapeLayout(),
//       )
//           : _buildGpsError(),
//     );
//   }
//
//   Widget _buildGpsError() {
//     return Center(
//       child: Column(
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           const Icon(Icons.gps_off, color: Colors.redAccent, size: 48),
//           const SizedBox(height: 16),
//           Text(
//             tr("enable_gps_msg"),
//             style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
//           ),
//           const SizedBox(height: 20),
//           ElevatedButton.icon(
//             icon: const Icon(Icons.refresh),
//             label: Text(tr("retry")),
//             onPressed: _getCurrentLocation,
//             style: ElevatedButton.styleFrom(
//               backgroundColor: AppGlobals.primaryColor,
//               foregroundColor: Colors.white,
//               shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildPortraitLayout() {
//     return Card(
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
//       elevation: 8,
//       shadowColor: AppGlobals.primaryColor.withOpacity(0.2),
//       child: Padding(
//         padding: const EdgeInsets.all(24.0),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: _buildFormFields(),
//         ),
//       ),
//     );
//   }
//
//   Widget _buildLandscapeLayout() {
//     return SingleChildScrollView(
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Expanded(
//             flex: 2,
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: _buildFormFields(),
//             ),
//           ),
//           const SizedBox(width: 20),
//           Expanded(
//             flex: 1,
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [_buildSubmitButton()],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   List<Widget> _buildFormFields() {
//     return [
//       ExpansionTile(
//         title: Text(tr("more_details")),
//         initiallyExpanded: false,
//         onExpansionChanged: (val) => setState(() => _showExtraInfo = val),
//         children: [
//           _buildReadOnlyField("employee_id", _employeeIdController.text),
//           const SizedBox(height: 12),
//           _buildReadOnlyField("latitude", _latitude?.toString() ?? tr("fetching")),
//           const SizedBox(height: 12),
//           _buildReadOnlyField("longitude", _longitude?.toString() ?? tr("fetching")),
//         ],
//       ),
//       const SizedBox(height: 16),
//       _buildReadOnlyField("city", _city ?? tr("fetching")),
//       const SizedBox(height: 16),
//       _buildReadOnlyField("location_name", _locationName ?? tr("fetching")),
//       const SizedBox(height: 24),
//       if (MediaQuery.of(context).orientation == Orientation.portrait)
//         _buildSubmitButton(),
//     ];
//   }
//
//   Widget _buildReadOnlyField(String labelKey, String value) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           tr(labelKey),
//           style: TextStyle(
//             fontWeight: FontWeight.bold,
//             color: Colors.grey[700],
//           ),
//         ),
//         const SizedBox(height: 4),
//         Container(
//           width: double.infinity,
//           padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             borderRadius: BorderRadius.circular(8),
//             border: Border.all(color: Colors.grey.shade300),
//           ),
//           child: Text(value, style: const TextStyle(fontSize: 16)),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildSubmitButton() {
//     return _isLoading
//         ? const CircularProgressIndicator()
//         : SizedBox(
//       width: double.infinity,
//       child: ElevatedButton.icon(
//         onPressed: _createCheckIn,
//         icon: const Icon(Icons.check),
//         label: Text(tr("submit")),
//         style: ElevatedButton.styleFrom(
//           backgroundColor: AppGlobals.primaryColor,
//           foregroundColor: Colors.white,
//           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
//           padding: const EdgeInsets.symmetric(vertical: 14),
//         ),
//       ),
//     );
//   }
//
//
//
//   Future<void> _createCheckIn() async {
//     // if (!_formKey.currentState!.validate()) {
//     //   return;
//     // }
//
//     setState(() {
//       _isLoading = true;
//     });
//
//
//     // Generate current system date and time in the required format
//     final String checkInDate = DateTime.now().toIso8601String();
//
//     Map<String, String> headers = {
//       "Content-Type": "application/json",
//       "api_key": AppGlobals.apiKey,
//     };
//
//     Map<String, dynamic> body = {
//       "jsonrpc": "2.0",
//       "params": {
//         "model": "hr.attendance",
//         "method": "create",
//         "dict": {
//           "employee_id": _employeeIdController.text,
//           "check_in": checkInDate,
//           "in_latitude": _latitude,
//           "in_longitude": _longitude,
//
//           // "in_city": _cityController.text,
//           "in_mode": "manual"
//         }
//       }
//     };
//
//     try {
//       final response = await http.post(
//         Uri.parse(AppGlobals.apiUrlCreateUpdate),
//         headers: headers,
//         body: json.encode(body),
//       );
//
//       if (response.statusCode == 200) {
//         final responseData = json.decode(response.body);
//         if (responseData['result'] != null) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(content: Text("Check-in created successfully!")),
//           );
//         } else {
//           ScaffoldMessenger.of(context).showSnackBar(
//             SnackBar(content: Text("Error: ${responseData['error']['message']}")),
//           );
//         }
//       } else {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text("Failed to create check-in. Status code: ${response.statusCode}")),
//         );
//       }
//     } catch (error) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text("Error: $error")),
//       );
//     } finally {
//       setState(() {
//         _isLoading = false;
//       });
//     }
//   }
//
//
//   // Future<void> _createCheckInx() async {
//   //   if (_locationName == null ||
//   //       _locationName == tr("fetching") ||
//   //       _locationName == tr("no_location_in_range")) {
//   //     _showSnackbar(tr("invalid_location_msg"));
//   //     return;
//   //   }
//   //
//   //   setState(() => _isLoading = true);
//   //   await Future.delayed(const Duration(seconds: 2)); // simulate API
//   //   _showSnackbar(tr("checkin_success_msg"));
//   //   setState(() => _isLoading = false);
//   // }
// }







import 'dart:convert';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/LocationCoordinatesService.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});
  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  final TextEditingController _employeeIdController = TextEditingController();

  double? _lat, _lng;
  String? _city = "Fetching...";
  String? _locationName = "Fetching...";
  bool _gpsReady = false;
  bool _isLoading = false;
  bool _isCheckedIn = false;

  // Restriction (meters)
  bool _inAllowedZone = false;
  double? _distanceToZoneM;
  double? _currentAllowedRadiusM;
  Map<String, dynamic>? _matchedLocation;

  // Status
  int _latestCheckinId = -1;
  String? _lastCheckInTime;

  final LocationCoordinatesService _locationService = LocationCoordinatesService();

  @override
  void initState() {
    super.initState();
    _employeeIdController.text = GlobalUser.employeeId.toString();
    _initGpsThenLoad();
  }

  Future<void> _initGpsThenLoad() async {
    await _getCurrentLocation();
    await _checkIfCheckedIn();
  }

  // ---------------- GPS ----------------
  Future<void> _getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() => _gpsReady = false);
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        setState(() => _gpsReady = false);
        return;
      }
    }

    final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    setState(() {
      _lat = pos.latitude;
      _lng = pos.longitude;
      _gpsReady = true;
    });

    _resolveCity();
    _resolveNearestAllowedLocation();
  }

  Future<void> _resolveCity() async {
    try {
      if (_lat == null || _lng == null) return;
      final placemarks = await placemarkFromCoordinates(_lat!, _lng!);
      setState(() => _city = placemarks.first.locality ?? tr("unknown_city"));
    } catch (_) {
      _snack(tr("error_fetching_city"));
    }
  }

  /// Pull allowed locations; check if inside any circle (meters)
  Future<void> _resolveNearestAllowedLocation() async {
    try {
      if (_lat == null || _lng == null) return;
      final locations = await _locationService.fetchLocationCoordinates(); // name, starting_lat, starting_long, circle_range (m)

      double? bestDist;
      Map<String, dynamic>? best;
      for (final loc in locations) {
        final distM = _distanceMeters(_lat!, _lng!, loc["starting_lat"], loc["starting_long"]);
        if (bestDist == null || distM < bestDist) {
          bestDist = distM;
          best = loc;
        }
      }

      bool inside = false;
      String label = tr("no_location_in_range");
      double? allowedRadius;

      if (best != null && bestDist != null) {
        allowedRadius = (best["circle_range"] as num?)?.toDouble();
        inside = allowedRadius != null ? bestDist <= allowedRadius : false;
        label = inside ? (best["name"]?.toString() ?? tr("unknown_city")) : tr("no_location_in_range");
      }

      setState(() {
        _matchedLocation = best;
        _distanceToZoneM = bestDist;
        _currentAllowedRadiusM = allowedRadius;
        _inAllowedZone = inside;
        _locationName = label; // ALWAYS visible (below)
      });
    } catch (_) {
      _snack(tr("error_fetching_location"));
    }
  }

  // ---------------- Utils ----------------
  double _distanceMeters(double lat1, double lon1, double lat2, double lon2, {double multiplier = 1.0}) {
    const double earthRadiusM = 6371000; // meters
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) * cos(_degToRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusM * c * multiplier; // meters
  }

  double _degToRad(double d) => d * pi / 180;

  String _fmtMeters(double? m) {
    if (m == null) return tr("fetching");
    if (m >= 1000) return "${(m / 1000).toStringAsFixed(2)} km";
    return "${m.toStringAsFixed(0)} m";
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ---------------- Attendance status ----------------
  Future<void> _checkIfCheckedIn() async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {"Content-Type": "application/json", "api_key": AppGlobals.apiKey};
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.attendance",
        "sort_column": "id",
        "sort_desc": 1,
        "sudo": 1,
        "limit": 1,
        "domain": [
          ["employee_id", "=", GlobalUser.employeeId]
        ]
      }
    };

    try {
      final resp = await http.post(url, headers: headers, body: json.encode(body));
      if (resp.statusCode == 200) {
        final data = json.decode(resp.body);
        final recs = data['result']?['response'] as List?;
        if (recs != null && recs.isNotEmpty) {
          final r = recs.first;
          setState(() {
            _isCheckedIn = r['check_out'] == false;
            _latestCheckinId = _isCheckedIn ? (r['id'] as int) : -1;
            _lastCheckInTime = r['check_in']?.toString();
          });
        }
      }
    } catch (_) {/* ignore */}
  }

  // ---------------- Actions ----------------
  Future<void> _createCheckIn() async {
    if (!_inAllowedZone) {
      _snack(tr("checkin_not_allowed_here"));
      return;
    }
    if (_lat == null || _lng == null) {
      _snack(tr("enable_gps_msg"));
      return;
    }

    setState(() => _isLoading = true);
    final checkInDate = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.attendance",
        "method": "create",
        "sudo": 1,
        "dict": {
          "employee_id": _employeeIdController.text,
          "check_in": checkInDate,
          "in_latitude": _lat,
          "in_longitude": _lng,
          "in_mode": "manual",
          "in_location_name": _locationName, // optional field in backend
        }
      }
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {"Content-Type": "application/json", "api_key": AppGlobals.apiKey},
        body: json.encode(body),
      );
      final data = json.decode(response.body);
      if (response.statusCode == 200 && data['result'] != null) {
        _snack(tr("checkin_success"));
        setState(() {
          _isCheckedIn = true;
          _latestCheckinId = data['result']["id"];
        });
      } else {
        _snack("Error: ${data['error']?['message'] ?? 'unknown'}");
      }
    } catch (e) {
      _snack("Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _createCheckOut() async {
    if (_latestCheckinId <= 0) {
      _snack(tr("no_open_attendance"));
      return;
    }
    setState(() => _isLoading = true);

    final checkOutDate = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "hr.attendance",
        "method": "update",
        "domain": [
          ["id", "=", _latestCheckinId]
        ],
        "sudo": 1,
        "dict": {"check_out": checkOutDate}
      }
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {"Content-Type": "application/json", "api_key": AppGlobals.apiKey},
        body: json.encode(body),
      );
      final data = json.decode(response.body);
      if (response.statusCode == 200 && data['result'] != null) {
        _snack(tr("checkout_success"));
        setState(() {
          _isCheckedIn = false;
          _latestCheckinId = -1;
        });
      } else {
        _snack("Error: ${data['error']?['message'] ?? 'unknown'}");
      }
    } catch (e) {
      _snack("Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ---------------- UI ----------------
  Widget _statusBanner() {
    final isIn = _isCheckedIn;
    final color = isIn ? Colors.green : Colors.redAccent;
    final statusText = isIn ? tr("you_are_checked_in") : tr("you_are_checked_out");
    final icon = isIn ? Icons.check_circle : Icons.logout;

    return Card(
      color: color.withOpacity(0.9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, size: 28, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(statusText, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                if (_lastCheckInTime != null && isIn)
                  Text("${tr("last_checkin")}: $_lastCheckInTime", style: const TextStyle(color: Colors.white70)),
              ]),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: () async {
                await _getCurrentLocation();
                await _checkIfCheckedIn();
              },
            )
          ],
        ),
      ),
    );
  }

  Widget _readOnly(String labelKey, String value) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr(labelKey), style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
      const SizedBox(height: 4),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(value, style: const TextStyle(fontSize: 16)),
      ),
    ]);
  }

  Widget _form() {
    final inside = _inAllowedZone;
    final dist = _fmtMeters(_distanceToZoneM);
    final radius = _fmtMeters(_currentAllowedRadiusM);

    return Column(
      children: [
        _statusBanner(),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 8,
          shadowColor: AppGlobals.primaryColor.withOpacity(0.2),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ALWAYS visible
              _readOnly("location_name", _locationName ?? tr("fetching")),
              const SizedBox(height: 12),

              // Collapsed by default
              ExpansionTile(
                title: Text(tr("more_details")),
                initiallyExpanded: false,
                children: [
                  _readOnly("employee_id", _employeeIdController.text),
                  const SizedBox(height: 12),
                  _readOnly("latitude", _lat?.toString() ?? tr("fetching")),
                  const SizedBox(height: 12),
                  _readOnly("longitude", _lng?.toString() ?? tr("fetching")),
                  const SizedBox(height: 12),
                  _readOnly("city", _city ?? tr("fetching")),
                  const SizedBox(height: 12),
                  _readOnly("distance_to_zone", dist),
                  const SizedBox(height: 12),
                  _readOnly("allowed_radius", radius),
                  const SizedBox(height: 8),
                ],
              ),
              const SizedBox(height: 12),

              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                onPressed: _isCheckedIn ? _createCheckOut : (inside ? _createCheckIn : null),
                icon: Icon(_isCheckedIn ? Icons.logout : Icons.login),
                label: Text(_isCheckedIn ? tr("check_out") : tr("check_in")),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppGlobals.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              if (!inside)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    tr("checkin_not_allowed_here"),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
                  ),
                ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _gpsError() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.gps_off, color: Colors.redAccent, size: 48),
        const SizedBox(height: 16),
        Text(tr("enable_gps_msg"), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          icon: const Icon(Icons.refresh),
          label: Text(tr("retry")),
          onPressed: _initGpsThenLoad,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppGlobals.primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _gpsReady ? SingleChildScrollView(child: _form()) : _gpsError(),
      ),
    );
  }
}
