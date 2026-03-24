import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;

class LocationCoordinatesService {

  /// Fetch location coordinates
  Future<List<Map<String, dynamic>>> fetchLocationCoordinates() async {
    final Map<String, String> headers = {
      "Content-Type": "application/json",
      "api_key": AppGlobals.apiKey ,
    };

    final Map<String, dynamic> body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "location.coordinates2",
        "domainx": [],
        "fieldsx": ["id", "name", "starting_lat", "starting_long", "circle_range"],
        "langx": "ar",
        "sudo": true
      }
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: headers,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        if (responseData.containsKey("result") && responseData["result"]["response"] is List) {
          return List<Map<String, dynamic>>.from(responseData["result"]["response"]);
        } else {
          throw Exception("Unexpected response format: $responseData");
        }
      } else {
        throw Exception("Failed to fetch data. Status code: ${response.statusCode}");
      }
    } catch (error) {
      throw Exception("Error occurred while fetching data: $error");
    }
  }

  // /// Calculate distance between two coordinates using the haversine formula
  // double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
  //   const double earthRadius = 6371; // Radius of the Earth in kilometers
  //   final double dLat = _degreesToRadians(lat2 - lat1);
  //   final double dLon = _degreesToRadians(lon2 - lon1);
  //
  //   final double a = sin(dLat / 2) * sin(dLat / 2) +
  //       cos(_degreesToRadians(lat1)) * cos(_degreesToRadians(lat2)) * sin(dLon / 2) * sin(dLon / 2);
  //
  //   final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
  //   return earthRadius * c *1.25;/// to do add 25%
  // }
  //
  // double _degreesToRadians(double degrees) {
  //   return degrees * pi / 180;
  // }
}

