// branch_model.dart

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class Branch {
  final String name; // Required field
  final LatLng? location; // Optional location
  final List<String>? services; // Optional services list
  final String? workingHours; // Optional working hours
  final String? photoUrl; // Optional photo URL
  final List<String>? extraServices; // Optional extra services list
  final String? mobile; // Optional mobile number
  final String? tel; // Optional telephone number
  final String? locationDescriptionAr; // Optional location description in Arabic
  final String? locationDescriptionEn; // Optional location description in English
  final List<String>? shops; // Optional shops list
  final bool? isCurrentlyOpen; // Optional is currently open status

  Branch({
    required this.name, // Name is required
    this.location, // Optional location
    this.services, // Optional services
    this.workingHours, // Optional working hours
    this.photoUrl, // Optional photo URL
    this.extraServices, // Optional extra services
    this.mobile, // Optional mobile number
    this.tel, // Optional telephone number
    this.locationDescriptionAr, // Optional Arabic location description
    this.locationDescriptionEn, // Optional English location description
    this.shops, // Optional shops
    this.isCurrentlyOpen, // Optional open status
  });

  // Method to calculate the distance from the user's current location
  double distanceFrom(double lat, double lng) {
    return Geolocator.distanceBetween(location!.latitude, location!.longitude, lat, lng);
  }
}
