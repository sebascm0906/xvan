import 'dart:math';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/CustomerDetailScreen.dart';
import 'package:xvanFieldOpt/HR/util/QrScanScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/service/VisitPlans.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/GFStopDetailsScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/VisitDetailsScreen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:xvanFieldOpt/app_theme.dart';

class SalesPersonPlannedVisits extends StatefulWidget {
  const SalesPersonPlannedVisits({super.key});

  @override
  _SalesPersonPlannedVisitsState createState() =>
      _SalesPersonPlannedVisitsState();
}

class _SalesPersonPlannedVisitsState extends State<SalesPersonPlannedVisits> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController searchController = TextEditingController();
  final FocusNode searchFocusNode = FocusNode();

  String searchQuery = '';
  bool showOnlyPending = false;
  int visit_plan_id = -1;

  List<dynamic> visits = [];
  List<dynamic> visit_plan = [];
  String? googleMapsUrlCombined;
  String summary = "";
  String summary_ar = "";
  bool isLoading = true;
  String errorMessage = "";
  Position? currentPosition;
  bool showMapView = false;
  final RegExp _latLonRegExp = RegExp(r'q=(-?\d+\.\d+),(-?\d+\.\d+)');

  DateTime selectedDate = DateTime.now();

  List<dynamic> allCustomers = [];
  List<dynamic> filteredCustomers = [];

  @override
  void dispose() {
    _scrollController.dispose();
    searchController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    refresh_all();
    searchFocusNode.addListener(() {
      if (searchFocusNode.hasFocus) {
        searchController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: searchController.text.length,
        );
      }
    });
  }

  void handleStartVisit(Map<String, dynamic> visit) {
    final id = visit["id"];
    if (_isAnotherVisitInProgress(id)) {
      return; // Disabled
    }
    updateVisit(id, "action_start_visit");
  }

  //
  // //disable this two functions , make them show a toast that he is not allowed if this value is false :GlobalUser.allow_offdate_visits
  //   Future<void> _selectDate(BuildContext context) async {
  //     final DateTime? picked = await showDatePicker(
  //       context: context,
  //       initialDate: selectedDate,
  //       firstDate: DateTime(2000),
  //       lastDate: DateTime(2101),
  //     );
  //     if (picked != null && picked != selectedDate) {
  //       setState(() => selectedDate = picked);
  //       await refresh_all(date: picked);
  //     }
  //   }
  //
  //   // NEW: shift date and auto refresh
  //   Future<void> _shiftDay(int deltaDays) async {
  //
  //     final newDate = selectedDate.add(Duration(days: deltaDays));
  //     setState(() => selectedDate = newDate);
  //     await refresh_all(date: newDate);
  //   }

  // Disable if not allowed
  Future<void> _selectDate(BuildContext context) async {
    if (!GlobalUser.allow_offdate_visits!) {
      // Fluttertoast.showToast(msg: "You are not allowed to change date");
      Fluttertoast.showToast(msg: tr("not_allowed_change_date"));
      return;
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null && picked != selectedDate) {
      setState(() => selectedDate = picked);
      await refresh_all(date: picked);
    }
  }

  // Shift date and auto refresh
  Future<void> _shiftDay(int deltaDays) async {
    if (!GlobalUser.allow_offdate_visits!) {
      // Fluttertoast.showToast(msg: "You are not allowed to change date");
      Fluttertoast.showToast(msg: tr("not_allowed_change_date"));
      return;
    }

    final newDate = selectedDate.add(Duration(days: deltaDays));
    setState(() => selectedDate = newDate);
    await refresh_all(date: newDate);
  }

  Future<void> _ensureCurrentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return;
        }
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      currentPosition = pos;
    } catch (_) {
      // ignore inability to access GPS
    }
  }

  Future<void> refresh_all({DateTime? date}) async {
    date ??= selectedDate;
    setState(() {
      isLoading = true;
      errorMessage = "";
    });
    await _ensureCurrentPosition();
    await fetchVisits(date: date);
    await loadVisitPlans(date: date);
  }

  Future<void> loadVisitPlans({DateTime? date}) async {
    final result = await VisitPlanService.fetchVisitPlans(
      employeeId: GlobalUser.employeeId!,
      date: date,
    );

    if (!mounted) return;
    if (result["success"]) {
      setState(() {
        visit_plan = result["data"];
        isLoading = false;
        if (visit_plan.isNotEmpty) {
          summary = visit_plan[0]["summary"] ?? "";
          summary_ar = visit_plan[0]["summary_ar"] ?? "";
        }
      });
    } else {
      setState(() {
        errorMessage = result["message"];
        isLoading = false;
      });
    }
  }

  Future<void> fetchVisits({DateTime? date}) async {
    date ??= DateTime.now();
    final result = await VisitPlanService.fetchPlanStops(
      employeeId: GlobalUser.employeeId ?? 0,
      date: date,
    );

    if (!mounted) return;
    if (result["success"] == true) {
      final resp = (result["stops"] as List?) ?? const [];
      final plan = result["plan"] as Map<String, dynamic>?;
      setState(() {
        visits = resp;
        if (plan != null) {
          visit_plan_id = (plan["id"] ?? -1) as int;
          googleMapsUrlCombined = result["googleMapsUrlCombined"]?.toString();
        } else if (resp.isNotEmpty) {
          visit_plan_id = (resp.first["visit_plan_id"]?[0] ?? -1);
          googleMapsUrlCombined =
              resp.first["google_maps_url_combined"]?.toString();
        } else {
          visit_plan_id = -1;
          googleMapsUrlCombined = null;
        }
        isLoading = false;
      });
    } else {
      setState(() {
        errorMessage = result["message"]?.toString() ?? "Failed to load data";
        isLoading = false;
      });
    }
  }

  Future<void> updateVisit(int visitId, String action) async {
    if (action == "action_start_visit") {
      final result = await VisitPlanService.startStopCheckin(visitId);
      if (result["success"] == true) {
        _showSnackbar("Visit started");
        if (!mounted) return;
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
        await refresh_all(date: selectedDate);
        return;
      }
      _showSnackbar(result["message"]?.toString() ?? "Action not allowed");
      return;
    }

    _showSnackbar("Action not supported in GF logistics mode");
  }

  bool _isAnotherVisitInProgress(int currentVisitId) {
    return visits.any(
      (v) => v["state"] == "in_progress" && v["id"] != currentVisitId,
    );
  }

  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double radius = 6371000;
    double dLat = (lat2 - lat1) * pi / 180;
    double dLon = (lon2 - lon1) * pi / 180;
    double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLon / 2) *
            sin(dLon / 2);
    double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return radius * c;
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showSnackbar("Could not open the map");
    }
  }

  void _filterCustomers(String query) {
    setState(() {
      filteredCustomers =
          allCustomers.where((customer) {
            final name = customer['name']?.toLowerCase() ?? '';
            final serial = customer['serial_number']?.toLowerCase() ?? '';
            return name.contains(query.toLowerCase()) ||
                serial.contains(query.toLowerCase());
          }).toList();
    });
  }

  Color _getStateColor(String state) {
    switch (state) {
      case 'pending':
        return Colors.orange;
      case 'in_progress':
        return Colors.green;
      case 'done':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  PageRouteBuilder _animatedRoute(Widget screen) {
    return PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, __, ___) => screen,
      transitionsBuilder: (_, animation, __, child) {
        final tween = Tween(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeInOut));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    );
  }

  List<Widget> _buildFilterWidgets(
    bool isDark,
    int totalVisits,
    int completedVisits,
  ) {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (summary.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? Colors.white30 : Colors.grey.shade400,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.summarize,
                      size: 18,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        (context.locale.toString() == "ar_AR")
                            ? summary_ar
                            : summary,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Switch(
              value: showOnlyPending,
              onChanged: (val) => setState(() => showOnlyPending = val),
            ),
            Text(
              context.tr('pending_visits'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (totalVisits > 0)
              Padding(
                padding: const EdgeInsets.only(left: 12, right: 12, bottom: 4),
                child: Chip(
                  label: Text(
                    "$completedVisits / $totalVisits",
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  backgroundColor:
                      isDark ? const Color(0xFF1D3A2B) : Colors.green.shade100,
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: TextField(
          controller: searchController,
          focusNode: searchFocusNode,
          decoration: InputDecoration(
            hintText: tr("search_by_customer_or_product"),
            suffixIcon: IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () async {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (context) => QrScanScreen(
                          onScanned: (code) {
                            setState(() {
                              searchController.text = code;
                              _filterCustomers(code);
                            });
                          },
                        ),
                  ),
                );
              },
            ),
          ),
          onChanged: (value) {
            setState(() {
              searchQuery = value;
              _filterCustomers(searchController.text);
            });
          },
        ),
      ),
    ];
  }

  Widget _buildMainContent(
    bool isDark,
    int totalVisits,
    int completedVisits,
    List<dynamic> filteredVisits, {
    bool mapView = false,
  }) {
    return Column(
      children: [
        ..._buildFilterWidgets(isDark, totalVisits, completedVisits),
        Expanded(
          child:
              mapView
                  ? _buildMapView(filteredVisits)
                  : _buildVisitList(filteredVisits),
        ),
      ],
    );
  }

  Widget _buildVisitList(List<dynamic> filteredVisits) {
    final isDark = context.isDarkMode;
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: filteredVisits.length,
      itemBuilder: (context, index) {
        final visit = filteredVisits[index];
        final String state = visit["state"];
        final String googleMapsUrl = visit["google_maps_url"] ?? "";
        final bool isGFRouteStop = visit["source_model"] == "gf.route.stop";

        String customerName = "Unknown";
        if (visit["customer_id"] != null &&
            visit["customer_id"] is List &&
            visit["customer_id"].length > 1) {
          customerName = visit["customer_id"][1];
        }

        // Extract coordinates
        double? customerLat, customerLon;
        final match = _latLonRegExp.firstMatch(googleMapsUrl);
        if (match != null) {
          customerLat = double.tryParse(match.group(1)!);
          customerLon = double.tryParse(match.group(2)!);
        }

        // Distance
        double distance = double.infinity;
        if (currentPosition != null &&
            customerLat != null &&
            customerLon != null) {
          distance = _calculateDistance(
            currentPosition!.latitude,
            currentPosition!.longitude,
            customerLat,
            customerLon,
          );
        }
        final distanceLabel =
            distance.isInfinite ? "--" : "${distance.toStringAsFixed(2)} M";

        return Card(
          color:
              state == "in_progress"
                  ? (isDark ? const Color(0xFF14281F) : Colors.green.shade50)
                  : context.appSurface,
          elevation: state == "in_progress" ? 4 : 1,
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.only(left: 10),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        customerName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.appPrimaryText,
                        ),
                        softWrap: true,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getStateColor(state),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        tr(state),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _launchURL(googleMapsUrl),
                  child: Text(
                    context.tr('open_location'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                Text(
                  "${context.tr('distance')}: $distanceLabel",
                  style: TextStyle(color: context.appSecondaryText),
                ),
                if ((visit["summary_string"] ?? "")
                    .toString()
                    .trim()
                    .isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      visit["summary_string"].toString(),
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: context.appSecondaryText,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                if (visit["customer_approved_by_coach"] == false)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tr("pending_approval"),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 6),
                if (visit["customer_kyc_complete"] == false)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.person_search),
                      label: Text(context.tr('complete_kyc')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        final cid =
                            (visit["customer_id"] is List &&
                                    visit["customer_id"].length > 0)
                                ? visit["customer_id"][0]
                                : null;

                        if (cid != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => CustomerDetailScreen(customerId: cid),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                if (visit["customer_approved_by_coach"] == true &&
                    visit["customer_kyc_complete"] == true &&
                    state == "pending")
                  ElevatedButton(
                    onPressed: () => handleStartVisit(visit),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(context.tr('start_visit')),
                  ),
                buildAttachmentButton(visit),
                if (isGFRouteStop)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      "GF Logistics stop",
                      style: TextStyle(
                        color:
                            isDark
                                ? Colors.lightBlue.shade200
                                : Colors.blueGrey.shade700,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            trailing:
                (visit["customer_kyc_complete"] ?? false)
                    ? ((visit["is_merchandising"] ?? false)
                        ? const Icon(Icons.stacked_bar_chart)
                        : const Icon(Icons.arrow_forward_ios))
                    : null,
            onTap: () async {
              if (isGFRouteStop) {
                await Navigator.of(
                  context,
                ).push(_animatedRoute(GFStopDetailsScreen(visit: visit)));
                await refresh_all(date: selectedDate);
                return;
              }
              if (visit["customer_approved_by_coach"] == true &&
                  visit["customer_kyc_complete"] == true &&
                  (state == "pending" || state == "in_progress")) {
                await Navigator.of(
                  context,
                ).push(_animatedRoute(VisitDetailsScreenx(visit: visit)));
                await refresh_all(date: selectedDate);
              }
            },
          ),
        );
      },
    );
  }

  String _customerName(Map<String, dynamic> visit) {
    if (visit["customer_id"] is List && visit["customer_id"].length > 1) {
      return visit["customer_id"][1];
    }
    return visit["customer_name"]?.toString() ?? "Unknown";
  }

  LatLng? _extractVisitLatLng(Map<String, dynamic> visit) {
    final url = visit["google_maps_url"]?.toString() ?? "";
    final match = _latLonRegExp.firstMatch(url);
    if (match == null) return null;
    final lat = double.tryParse(match.group(1)!);
    final lon = double.tryParse(match.group(2)!);
    if (lat == null || lon == null) return null;
    return LatLng(lat, lon);
  }

  Widget _buildMapView(List<dynamic> filteredVisits) {
    final visitsWithCoords =
        filteredVisits
            .map((visit) {
              final point = _extractVisitLatLng(visit);
              if (point == null) return null;
              return {'visit': visit, 'point': point};
            })
            .where((element) => element != null)
            .cast<Map<String, dynamic>>()
            .toList();

    if (visitsWithCoords.isEmpty) {
      return Center(child: Text(tr("no_location_in_range")));
    }

    final userPoint =
        currentPosition != null
            ? LatLng(currentPosition!.latitude, currentPosition!.longitude)
            : null;
    final initialCenter =
        userPoint ?? visitsWithCoords.first['point'] as LatLng;

    final markers = <Marker>[];
    if (userPoint != null) {
      markers.add(
        Marker(
          point: userPoint,
          width: 140,
          height: 90,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.my_location, color: Colors.blueAccent, size: 30),
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.appSurface,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(color: context.appShadow, blurRadius: 4),
                  ],
                ),
                child: Text(
                  tr("my_location"),
                  style: TextStyle(fontSize: 11, color: context.appPrimaryText),
                ),
              ),
            ],
          ),
        ),
      );
    }

    for (final entry in visitsWithCoords) {
      final visit = entry['visit'] as Map<String, dynamic>;
      final point = entry['point'] as LatLng;
      final color = _getStateColor(visit["state"] ?? '');
      final distanceMeters =
          (userPoint != null)
              ? _calculateDistance(
                userPoint.latitude,
                userPoint.longitude,
                point.latitude,
                point.longitude,
              )
              : null;
      final distanceLabel =
          (distanceMeters == null)
              ? null
              : "${(distanceMeters / 1000).toStringAsFixed(2)} km";

      markers.add(
        Marker(
          point: point,
          width: 180,
          height: 140,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => _showVisitBottomSheet(visit, point: point),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on, color: color, size: 36),
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 6),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _customerName(visit),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (distanceLabel != null)
                        Text(
                          distanceLabel,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.black54,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return FlutterMap(
      options: MapOptions(initialCenter: initialCenter, initialZoom: 12),
      children: [
        TileLayer(
          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
          subdomains: const ['a', 'b', 'c'],
          userAgentPackageName: 'com.cashvan0.app',
        ),
        MarkerLayer(markers: markers),
      ],
    );
  }

  void _showVisitBottomSheet(Map<String, dynamic> visit, {LatLng? point}) {
    final state = visit["state"] ?? '';
    final color = _getStateColor(state);
    final googleMapsUrl = visit["google_maps_url"] ?? '';
    final bool isGFRouteStop = visit["source_model"] == "gf.route.stop";
    final distanceMeters =
        (point != null && currentPosition != null)
            ? _calculateDistance(
              currentPosition!.latitude,
              currentPosition!.longitude,
              point.latitude,
              point.longitude,
            )
            : null;
    final distanceLabel =
        distanceMeters == null
            ? "--"
            : "${(distanceMeters / 1000).toStringAsFixed(2)} km";

    final approved = visit["customer_approved_by_coach"] == true;
    final kycComplete = visit["customer_kyc_complete"] == true;
    final canStart = approved && kycComplete && state == "pending";
    final canOpenDetails =
        approved &&
        kycComplete &&
        (state == "pending" || state == "in_progress");

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder:
          (_) => SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                top: 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _customerName(visit),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(tr(state), style: TextStyle(color: color)),
                    ),
                    const SizedBox(height: 8),
                    Text("${tr("distance")}: $distanceLabel"),
                    const SizedBox(height: 6),
                    if (!approved)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tr("pending_approval"),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    if (!kycComplete)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.person_search),
                          label: Text(context.tr('complete_kyc')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            final cid =
                                (visit["customer_id"] is List &&
                                        visit["customer_id"].length > 0)
                                    ? visit["customer_id"][0]
                                    : null;
                            if (cid != null) {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (_) =>
                                          CustomerDetailScreen(customerId: cid),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _launchURL(googleMapsUrl);
                          },
                          icon: const Icon(Icons.map),
                          label: Text(tr("open_map")),
                        ),
                        if (canStart)
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              handleStartVisit(visit);
                            },
                            icon: const Icon(Icons.play_arrow),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                            label: Text(tr("start_visit")),
                          ),
                        if (canOpenDetails)
                          ElevatedButton.icon(
                            onPressed: () async {
                              if (isGFRouteStop) {
                                Navigator.pop(context);
                                await Navigator.of(context).push(
                                  _animatedRoute(
                                    GFStopDetailsScreen(visit: visit),
                                  ),
                                );
                                await refresh_all(date: selectedDate);
                                return;
                              }
                              Navigator.pop(context);
                              await Navigator.of(context).push(
                                _animatedRoute(
                                  VisitDetailsScreenx(visit: visit),
                                ),
                              );
                              await refresh_all(date: selectedDate);
                            },
                            icon: const Icon(Icons.info_outline),
                            label: Text(tr("visits")),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    buildAttachmentButton(visit),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filteredVisits =
        visits.where((v) {
          final customerName =
              (v["customer_id"] != null &&
                      v["customer_id"] is List &&
                      v["customer_id"].length > 1)
                  ? v["customer_id"][1].toString().toLowerCase()
                  : "";
          final customerSerial =
              (v["related_customer_serial_number"] ?? "")
                  .toString()
                  .toLowerCase();
          final matchesSearch =
              customerName.contains(searchQuery.toLowerCase()) ||
              customerSerial.contains(searchQuery.toLowerCase());
          final matchesPending =
              showOnlyPending
                  ? (v["state"] == "pending" || v["state"] == "in_progress")
                  : true;
          return matchesSearch && matchesPending;
        }).toList();

    final int totalVisits = visits.length;
    final int completedVisits =
        visits
            .where((v) => v["state"] == "done" || v["state"] == "completed")
            .length;

    if (currentPosition != null) {
      filteredVisits.sort((a, b) {
        double getDistance(Map<String, dynamic> visit) {
          final String url = visit["google_maps_url"] ?? "";
          final match = RegExp(r'q=(-?\d+\.\d+),(-?\d+\.\d+)').firstMatch(url);
          if (match != null) {
            final lat = double.tryParse(match.group(1)!);
            final lon = double.tryParse(match.group(2)!);
            if (lat != null && lon != null) {
              return _calculateDistance(
                currentPosition!.latitude,
                currentPosition!.longitude,
                lat,
                lon,
              );
            }
          }
          return double.infinity;
        }

        return getDistance(a).compareTo(getDistance(b));
      });
    }

    filteredVisits.sort((a, b) {
      if (a["state"] == "in_progress" && b["state"] != "in_progress") return -1;
      if (a["state"] != "in_progress" && b["state"] == "in_progress") return 1;
      return 0;
    });

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        toolbarHeight: 72, // extra vertical room
        titleSpacing: 0,
        title: Text(
          '${context.tr("visits")} #$visit_plan_id',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        actions: [
          IconButton(
            tooltip:
                showMapView ? context.tr('visits') : context.tr('view_on_map'),
            icon: Icon(
              showMapView ? Icons.list : Icons.map,
              color: Colors.white,
            ),
            onPressed: () => setState(() => showMapView = !showMapView),
          ),
          if (googleMapsUrlCombined != null)
            IconButton(
              tooltip: context.tr('full_route'),
              icon: const Icon(Icons.map, color: Colors.white),
              onPressed: () => _launchURL(googleMapsUrlCombined!),
            ),
          IconButton(
            tooltip: context.tr('refresh'),
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => refresh_all(date: selectedDate),
          ),
          // Date controls (kept compact and safe)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.tr('previous_day'),
                  icon: const Icon(
                    Icons.chevron_left,
                    size: 22,
                    color: Colors.white,
                  ),
                  onPressed: () => _shiftDay(-1),
                ),
                InkWell(
                  onTap: () => _selectDate(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today,
                          size: 18,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          // Locale-independent yyyy-MM-dd
                          DateTime(
                            selectedDate.year,
                            selectedDate.month,
                            selectedDate.day,
                          ).toIso8601String().split('T').first,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('next_day'),
                  icon: const Icon(
                    Icons.chevron_right,
                    size: 22,
                    color: Colors.white,
                  ),
                  onPressed: () => _shiftDay(1),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ],
      ),

      body:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : errorMessage.isNotEmpty
              ? Center(child: Text(errorMessage))
              : showMapView
              ? _buildMainContent(
                isDark,
                totalVisits,
                completedVisits,
                filteredVisits,
                mapView: true,
              )
              : RefreshIndicator(
                color: Colors.blue,
                displacement: 80,
                onRefresh: () async => refresh_all(date: selectedDate),
                child: _buildMainContent(
                  isDark,
                  totalVisits,
                  completedVisits,
                  filteredVisits,
                ),
              ),
    );
  }

  Widget buildAttachmentButton(Map<String, dynamic> visit) {
    final attachments = visit["planogram_attachment_ids"];
    if (attachments == null || attachments.isEmpty)
      return const SizedBox.shrink();

    final attachmentId = attachments[0];
    final url = '${AppGlobals.baseUrl}/web/content/$attachmentId?download=true';

    return ElevatedButton(
      onPressed: () async {
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Text(tr('planogram')),
    );
  }
}
