import 'dart:math';

import 'package:geolocator/geolocator.dart';


/// Calculate distance between two coordinates using the haversine formula
double calculateDistance(double lat1, double lon1, double lat2, double lon2 ,{ double multiplyer =1.0} ) {
  const double earthRadius = 6371; // Radius of the Earth in kilometers
  final double dLat = _degreesToRadians(lat2 - lat1);
  final double dLon = _degreesToRadians(lon2 - lon1);

  final double a = sin(dLat / 2) * sin(dLat / 2) +
      cos(_degreesToRadians(lat1)) * cos(_degreesToRadians(lat2)) * sin(dLon / 2) * sin(dLon / 2);

  final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadius * c *  multiplyer ;//1.25;/// to do add 25%
}

double _degreesToRadians(double degrees) {
  return degrees * pi / 180;
}



bool isToday(DateTime date) {
  final now = DateTime.now();
  return now.year == date.year &&
      now.month == date.month &&
      now.day == date.day;
}




class GPS_util {
  static String formatDistance(double distanceInMeters) {
    if (distanceInMeters >= 1000) {
      double km = distanceInMeters / 1000;
      return "${km.toStringAsFixed(2)} km";
    } else {
      return "${distanceInMeters.toStringAsFixed(0)}M";
    }
  }








}





Future<Position?> getCurrentPosition() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) return null;

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) return null;
  }

  return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
}
