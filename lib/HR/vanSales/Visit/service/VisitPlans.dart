import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xvanFieldOpt/Constants.dart';

class VisitPlanService {
  static Uri _gfUri(String path) => Uri.parse("${AppGlobals.baseUrl}$path");
  static Uri _gfEmployeeUri(String path) =>
      _gfUri("gf/logistics/api/employee/$path");

  static Map<String, String> _headers() => {
    "Content-Type": "application/json",
    if (AppGlobals.apiKey.isNotEmpty) "Api-Key": AppGlobals.apiKey,
    if (AppGlobals.apiKey.isNotEmpty) "api_key": AppGlobals.apiKey,
    if (AppGlobals.apiKey.isNotEmpty) "apikey": AppGlobals.apiKey,
  };

  static Future<Map<String, String>> _gfHeaders() async {
    final headers = Map<String, String>.from(_headers());
    var token = AppGlobals.gfEmployeeToken.trim();
    if (token.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      token = (prefs.getString('gf_employee_token') ?? '').trim();
      if (token.isNotEmpty) {
        AppGlobals.gfEmployeeToken = token;
      }
    }
    if (token.isNotEmpty) {
      headers["X-GF-Employee-Token"] = token;
      headers["gf_employee_token"] = token;
    }
    return headers;
  }

  static String _dateString(DateTime? date) {
    final formattedDate = (date ?? DateTime.now()).toLocal();
    return "${formattedDate.year}-${formattedDate.month.toString().padLeft(2, '0')}-${formattedDate.day.toString().padLeft(2, '0')}";
  }

  static String _planSummary(Map<String, dynamic> plan) {
    final route = (plan["route"] ?? "").toString().trim();
    final generationMode = (plan["generation_mode"] ?? "").toString().trim();
    final selected = plan["selected_count"] ?? 0;
    final eligible = plan["eligible_count"] ?? 0;
    final capacity = (plan["capacity_status"] ?? "").toString().trim();
    final parts = <String>[
      if (route.isNotEmpty) route,
      if (generationMode.isNotEmpty) generationMode,
      "$selected/$eligible",
      if (capacity.isNotEmpty) capacity,
    ];
    return parts.join(" • ");
  }

  static List<String> _combinedWaypointUrls(List<dynamic> stops) {
    final urls = <String>[];
    for (final raw in stops) {
      if (raw is! Map<String, dynamic>) continue;
      final url = (raw["google_maps_url"] ?? "").toString().trim();
      if (url.isNotEmpty) {
        urls.add(url);
      }
    }
    return urls;
  }

  static String? _combinedGoogleMapsUrl(List<dynamic> stops) {
    final waypoints = <String>[];
    for (final raw in stops) {
      if (raw is! Map<String, dynamic>) continue;
      final lat = raw["customer_latitude"];
      final lon = raw["customer_longitude"];
      if (lat == null || lon == null) continue;
      waypoints.add("$lat,$lon");
    }
    if (waypoints.isEmpty) return null;
    if (waypoints.length == 1) {
      return "https://www.google.com/maps?q=${waypoints.first}";
    }
    final destination = waypoints.removeLast();
    final origin = waypoints.first;
    final waypointParam =
        waypoints.length > 1 ? "&waypoints=${waypoints.skip(1).join('|')}" : "";
    return "https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination$waypointParam";
  }

  static Map<String, dynamic> _mapLegacyPlan(Map<String, dynamic> plan) {
    return {
      "id": plan["plan_id"],
      "name": plan["name"] ?? "",
      "visit_date": plan["date"] ?? "",
      "employee_id":
          plan["driver_employee_id"] != null
              ? [plan["driver_employee_id"], plan["driver_employee_name"] ?? ""]
              : false,
      "warehouse_id":
          plan["warehouse_id"] != null
              ? [plan["warehouse_id"], plan["warehouse_name"] ?? ""]
              : false,
      "state": plan["state"] ?? "draft",
      "expected_distance_km": 0.0,
      "summary": _planSummary(plan),
      "summary_ar": _planSummary(plan),
      "source_model": "gf.route.plan",
    };
  }

  static Map<String, dynamic> _mapLegacyVisitStop(
    Map<String, dynamic> stop,
    Map<String, dynamic> plan, {
    String? combinedGoogleMapsUrl,
  }) {
    return {
      "id": stop["id"],
      "visit_plan_id": [plan["plan_id"], plan["name"] ?? ""],
      "visit_plan_state": plan["state"] ?? "",
      "visit_date": plan["date"] ?? "",
      "customer_id": [stop["customer_id"], stop["customer_name"] ?? ""],
      "customer_name": stop["customer_name"] ?? "",
      "related_customer_serial_number": stop["customer_ref"] ?? "",
      "google_maps_url_combined": combinedGoogleMapsUrl ?? "",
      "google_maps_url": stop["google_maps_url"] ?? "",
      "employee_id":
          plan["driver_employee_id"] != null
              ? [plan["driver_employee_id"], plan["driver_employee_name"] ?? ""]
              : false,
      "warehouse_id":
          plan["warehouse_id"] != null
              ? [plan["warehouse_id"], plan["warehouse_name"] ?? ""]
              : false,
      "state": stop["state"] ?? "pending",
      "is_closed": (stop["state"] ?? "") == "done",
      "sale_order_count": 0,
      "payment_count": 0,
      "summary_string": stop["inclusion_reason"] ?? "",
      "summary_string_ar": stop["inclusion_reason"] ?? "",
      "actual_start_time": stop["actual_start_time"] ?? "",
      "actual_end_time": stop["actual_end_time"] ?? "",
      "image_count": stop["image_count"] ?? 0,
      "agent_notes": stop["comments"] ?? "",
      "agent_failure_notes": "",
      "customer_approved_by_coach": true,
      "customer_kyc_complete": true,
      "is_merchandising": false,
      "planogram_attachment_ids": const [],
      "incident_ids": stop["incident_ids"] ?? const [],
      "incident_names": stop["incident_names"] ?? const [],
      "source_model": "gf.route.stop",
    };
  }

  static Future<Map<String, dynamic>> _fetchGFPlan({DateTime? date}) async {
    final headers = await _gfHeaders();
    final response = await http.post(
      _gfEmployeeUri("my_plan"),
      headers: headers,
      body: jsonEncode({"date": _dateString(date)}),
    );
    if (response.statusCode != 200) {
      return {
        "success": false,
        "message": "HTTP Error: ${response.statusCode}",
      };
    }
    final responseData = jsonDecode(response.body) as Map<String, dynamic>;
    if (responseData["ok"] != true) {
      return {
        "success": false,
        "message": responseData["message"] ?? "GF logistics API error",
      };
    }
    final data = Map<String, dynamic>.from(responseData["data"] ?? {});
    if (data["found"] != true) {
      return {"success": true, "data": []};
    }
    return {
      "success": true,
      "data": [_mapLegacyPlan(data)],
      "raw_plan": data,
    };
  }

  static Future<Map<String, dynamic>> fetchPlanStops({
    DateTime? date,
    required int employeeId,
  }) async {
    final gfResult = await _fetchGFPlan(date: date);
    if (gfResult["success"] == true &&
        (gfResult["data"] as List? ?? const []).isNotEmpty) {
      try {
        final headers = await _gfHeaders();
        final response = await http.post(
          _gfEmployeeUri("plan/stops"),
          headers: headers,
          body: jsonEncode({"date": _dateString(date)}),
        );

        if (response.statusCode != 200) {
          return {
            "success": false,
            "message": "HTTP Error: ${response.statusCode}",
          };
        }

        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        if (responseData["ok"] != true) {
          return {
            "success": false,
            "message": responseData["message"] ?? "GF logistics API error",
          };
        }

        final data = Map<String, dynamic>.from(responseData["data"] ?? {});
        if (data["found"] != true) {
          return {
            "success": true,
            "plan": null,
            "stops": <Map<String, dynamic>>[],
            "googleMapsUrlCombined": null,
          };
        }

        final plan = Map<String, dynamic>.from(data["plan"] ?? {});
        final rawStops = List<Map<String, dynamic>>.from(
          (data["stops"] as List? ?? const []).map(
            (item) => Map<String, dynamic>.from(item as Map),
          ),
        );
        final combinedUrl = _combinedGoogleMapsUrl(rawStops);
        final legacyStops =
            rawStops
                .map(
                  (stop) => _mapLegacyVisitStop(
                    stop,
                    plan,
                    combinedGoogleMapsUrl: combinedUrl,
                  ),
                )
                .toList();

        return {
          "success": true,
          "plan": _mapLegacyPlan(plan),
          "raw_plan": plan,
          "stops": legacyStops,
          "raw_stops": rawStops,
          "googleMapsUrlCombined": combinedUrl,
          "waypoint_urls": _combinedWaypointUrls(rawStops),
        };
      } catch (e) {
        return {"success": false, "message": "Exception: $e"};
      }
    }

    return _fetchLegacyVisitStops(date: date, employeeId: employeeId);
  }

  static Future<Map<String, dynamic>> _fetchLegacyVisitStops({
    DateTime? date,
    required int employeeId,
  }) async {
    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.line",
        "fields": [
          "customer_approved_by_coach",
          "customer_kyc_complete",
          "id",
          "visit_plan_id",
          "actual_start_time",
          "actual_end_time",
          "summary_string",
          "summary_string_ar",
          "visit_date",
          "is_achieved",
          "customer_id",
          "related_customer_serial_number",
          "is_merchandising",
          "planogram_attachment_ids",
          "google_maps_url_combined",
          "google_maps_url",
          "visit_plan_state",
          "warehouse_id",
          "employee_id",
          "state",
          "is_closed",
          "sale_order_count",
          "payment_count",
          "agent_notes",
          "agent_failure_notes",
        ],
        "domain": [
          "&",
          ["visit_date", "=", _dateString(date)],
          ["employee_id", "=", employeeId],
        ],
        "sudo": 1,
        "limit": 200,
        "many": ["payment_ids"],
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: _headers(),
        body: jsonEncode(requestBody),
      );

      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }

      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["result"]?["status"] != 200) {
        return {
          "success": false,
          "message":
              responseData["result"]?["message"] ??
              "Unexpected error from server.",
        };
      }

      return {
        "success": true,
        "plan": null,
        "stops": responseData["result"]?["response"] ?? const [],
        "googleMapsUrlCombined": null,
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> startStopCheckin(int stopId) async {
    try {
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("stop/checkin"),
        headers: headers,
        body: jsonEncode({"stop_id": stopId}),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      return {
        "success": true,
        "data": Map<String, dynamic>.from(responseData["data"] ?? {}),
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> refreshGFStop({
    required int stopId,
    required int planId,
  }) async {
    try {
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("plan/stops"),
        headers: headers,
        body: jsonEncode({"plan_id": planId}),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      final data = Map<String, dynamic>.from(responseData["data"] ?? {});
      final plan = Map<String, dynamic>.from(data["plan"] ?? {});
      final rawStops = List<Map<String, dynamic>>.from(
        (data["stops"] as List? ?? const []).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
      final rawStop = rawStops.cast<Map<String, dynamic>?>().firstWhere(
        (item) => item?["id"] == stopId,
        orElse: () => null,
      );
      if (rawStop == null) {
        return {"success": false, "message": "Stop not found in current plan"};
      }
      return {
        "success": true,
        "raw_plan": plan,
        "raw_stop": rawStop,
        "stop": _mapLegacyVisitStop(rawStop, plan),
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> checkoutStop({
    required int stopId,
    required String resultStatus,
    int? notVisitedReasonId,
    String? comments,
  }) async {
    try {
      final payload = <String, dynamic>{
        "stop_id": stopId,
        "result_status": resultStatus,
      };
      if (notVisitedReasonId != null) {
        payload["not_visited_reason_id"] = notVisitedReasonId;
      }
      if (comments != null) {
        payload["comments"] = comments;
      }
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("stop/checkout"),
        headers: headers,
        body: jsonEncode(payload),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      return {
        "success": true,
        "data": Map<String, dynamic>.from(responseData["data"] ?? {}),
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> fetchNotVisitedReasons() async {
    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "gf.not.visited.reason",
        "fields": ["id", "display_name", "name", "company_id"],
        "sudo": 1,
        "limit": 200,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: _headers(),
        body: jsonEncode(requestBody),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["result"]?["status"] != 200) {
        return {
          "success": false,
          "message":
              responseData["result"]?["message"] ??
              "Unexpected error from server.",
        };
      }
      return {
        "success": true,
        "data": responseData["result"]?["response"] ?? const [],
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> fetchStopLines({
    required int stopId,
  }) async {
    try {
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("stop/lines"),
        headers: headers,
        body: jsonEncode({"stop_id": stopId}),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      return {
        "success": true,
        "lines": responseData["data"]?["lines"] ?? const [],
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> replaceStopLines({
    required int stopId,
    required List<Map<String, dynamic>> lines,
  }) async {
    try {
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("stop/lines"),
        headers: headers,
        body: jsonEncode({"stop_id": stopId, "replace": true, "lines": lines}),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      return {
        "success": true,
        "lines": responseData["data"]?["lines"] ?? const [],
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> fetchProducts({
    String query = "",
    int limit = 60,
  }) async {
    final trimmed = query.trim();
    final dynamic domain =
        trimmed.isNotEmpty
            ? [
              "&",
              ["sale_ok", "=", true],
              "|",
              ["name", "ilike", trimmed],
              ["default_code", "ilike", trimmed],
            ]
            : [
              ["sale_ok", "=", true],
            ];

    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "product.product",
        "fields": [
          "id",
          "name",
          "display_name",
          "default_code",
          "uom_id",
          "qty_available",
          "sale_ok",
        ],
        "domain": domain,
        "sudo": 1,
        "limit": limit,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: _headers(),
        body: jsonEncode(requestBody),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["result"]?["status"] != 200) {
        return {
          "success": false,
          "message":
              responseData["result"]?["message"] ??
              "Unexpected error from server.",
        };
      }
      return {
        "success": true,
        "data": responseData["result"]?["response"] ?? const [],
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> fetchIncidentCatalog() async {
    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "gf.route.incident",
        "fields": [
          "id",
          "name",
          "incident_type",
          "severity",
          "requires_follow_up",
        ],
        "domain": [
          ["active", "=", true],
        ],
        "sudo": 1,
        "limit": 200,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: _headers(),
        body: jsonEncode(requestBody),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["result"]?["status"] != 200) {
        return {
          "success": false,
          "message":
              responseData["result"]?["message"] ??
              "Unexpected error from server.",
        };
      }
      return {
        "success": true,
        "data": responseData["result"]?["response"] ?? const [],
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> updateStopIncidents({
    required int stopId,
    required List<int> incidentIds,
    String? comments,
  }) async {
    try {
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("stop/incidents"),
        headers: headers,
        body: jsonEncode({
          "stop_id": stopId,
          "incident_ids": incidentIds,
          "replace": true,
          if (comments != null) "comments": comments,
        }),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      return {"success": true, "data": responseData["data"] ?? const {}};
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> fetchStopImages({
    required int stopId,
  }) async {
    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "gf.route.stop.image",
        "fields": ["id", "name", "image", "capture_time"],
        "domain": [
          ["stop_id", "=", stopId],
        ],
        "sudo": 1,
        "limit": 200,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: _headers(),
        body: jsonEncode(requestBody),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["result"]?["status"] != 200) {
        return {
          "success": false,
          "message":
              responseData["result"]?["message"] ??
              "Unexpected error from server.",
        };
      }
      return {
        "success": true,
        "data": responseData["result"]?["response"] ?? const [],
      };
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> uploadStopImage({
    required int stopId,
    required String name,
    required String base64Image,
  }) async {
    try {
      final headers = await _gfHeaders();
      final response = await http.post(
        _gfEmployeeUri("stop/images"),
        headers: headers,
        body: jsonEncode({
          "stop_id": stopId,
          "name": name,
          "image": base64Image,
        }),
      );
      if (response.statusCode != 200) {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
      final responseData = jsonDecode(response.body) as Map<String, dynamic>;
      if (responseData["ok"] != true) {
        return {
          "success": false,
          "message": responseData["message"] ?? "GF logistics API error",
        };
      }
      return {"success": true, "data": responseData["data"] ?? const {}};
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }

  static Future<Map<String, dynamic>> fetchVisitPlans({
    DateTime? date,
    required int employeeId,
  }) async {
    final gfResult = await _fetchGFPlan(date: date);
    if (gfResult["success"] == true &&
        (gfResult["data"] as List? ?? const []).isNotEmpty) {
      return gfResult;
    }

    final String visitDate = _dateString(date);

    final Map<String, dynamic> requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "salesperson.visit.plan",
        "fieldsx": [
          "id",
          "name",
          "visit_date",
          "employee_id",
          "employee_id_actual",
          "warehouse_id",
          "warehouse_id_actual",
          "salesperson_id",
          "zone_id",
          "zone_ids",
          "state",
          "weekday_name",
          "expected_distance_km",
          "summary",
          "summary_ar",
        ],
        "domain": [
          "&",
          ["visit_date", "=", visitDate],
          ["employee_id", "=", employeeId],
        ],
        "sudo": 1,
        "limit": 200,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: _headers(),
        body: jsonEncode(requestBody),
      );
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final result = responseData["result"];

        if (result["status"] == 200) {
          return {"success": true, "data": result["response"]};
        } else {
          return {
            "success": false,
            "message": result["message"] ?? "Unexpected error from server.",
          };
        }
      } else {
        return {
          "success": false,
          "message": "HTTP Error: ${response.statusCode}",
        };
      }
    } catch (e) {
      return {"success": false, "message": "Exception: $e"};
    }
  }
}
