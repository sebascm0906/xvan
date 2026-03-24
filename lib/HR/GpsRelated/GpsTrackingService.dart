import 'dart:async';
import 'package:xvanFieldOpt/HR/GpsRelated/sendLocationToOdoo.dart';
import 'package:geolocator/geolocator.dart';

class GpsTrackingService {
  static Timer? _timer;

  static void startTracking() {
    _timer = Timer.periodic(Duration(minutes: 10), (timer) async {
      await _getAndSubmitLocation();
    });

    // Optional: first run immediately
    _getAndSubmitLocation();
  }

  static Future<void> _getAndSubmitLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      await submitRequest_update_employee_location(position);
    } catch (e) {
      print('Error while getting location: $e');
    }
  }


  static void stopTracking() {
    _timer?.cancel();
    _timer = null;
  }
}
