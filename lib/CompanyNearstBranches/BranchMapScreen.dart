


import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart'; // For geolocation
import 'package:xvanFieldOpt/CompanyNearstBranches/BranchDetailsScreen.dart';
import 'package:xvanFieldOpt/CompanyNearstBranches/Models/BranchModel.dart';
import 'package:xvanFieldOpt/CompanyNearstBranches/Providers/BranchProvider.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:provider/provider.dart'; // For accessing BranchProvider
import 'package:xvanFieldOpt/widgets/CustomAppBar.dart';
import 'dart:math'; // For distance calculation
import 'dart:async'; // For handling double click detection

class BranchMapScreen extends StatefulWidget {
  const BranchMapScreen({super.key});

  @override
  _BranchMapScreenState createState() => _BranchMapScreenState();
}

class _BranchMapScreenState extends State<BranchMapScreen> {
  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};
  LatLng? _currentLocation;
  Marker? _nearestBranchMarker;
  Timer? _clickTimer;
  int _clickCount = 0;

  @override
  void initState() {
    super.initState();
    // Get user's current location and load markers once the data is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getCurrentLocation();
    });
  }

  // Method to get user's current location
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Check if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return; // Handle if location services are not enabled
    }

    // Check for location permissions
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return; // Handle if permissions are denied
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return; // Handle if permissions are permanently denied
    }

    // Get the current position
    Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    _currentLocation = LatLng(position.latitude, position.longitude);

    // Load branch markers and find the nearest branch
    _loadMarkers();
  }

  // Method to calculate the distance between two points (in kilometers)
  double _calculateDistance(LatLng point1, LatLng point2) {
    const earthRadius = 6371; // Earth's radius in kilometers
    double dLat = _degToRad(point2.latitude - point1.latitude);
    double dLng = _degToRad(point2.longitude - point1.longitude);
    double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(point1.latitude)) * cos(_degToRad(point2.latitude)) *
            sin(dLng / 2) * sin(dLng / 2);
    double c = 2 * asin(sqrt(a));
    return earthRadius * c;
  }

  double _degToRad(double deg) {
    return deg * (pi / 180);
  }

  // Method to load markers and find the nearest branch
  void _loadMarkers() {
    final branchProvider = Provider.of<BranchProvider>(context, listen: false);
    LatLng? nearestBranchLocation;
    Branch? nearestBranch;//#tarek
    double shortestDistance = double.infinity;

    // Check if we have a current location
    if (_currentLocation != null) {
      setState(() {
        _markers.add(Marker(
          markerId: const MarkerId('current_location'),
          position: _currentLocation!,
          infoWindow: const InfoWindow(title: 'Your Location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ));
      });

      // Loop through branches and find the nearest one
      for (var branch in branchProvider.branches) {
        if (branch.location != null) {
          double distance = _calculateDistance(_currentLocation!, branch.location!);

          if (distance < shortestDistance) {
            shortestDistance = distance;
            nearestBranchLocation = branch.location!;
             nearestBranch=branch;//#tarek

          }

          // Add a marker for each branch, detect taps, and navigate to BranchDetailsScreen
          setState(() {
            _markers.add(Marker(
              markerId: MarkerId(branch.name),
              position: branch.location!,
              infoWindow: InfoWindow(
                title: branch.name,
                snippet: 'Services: ${branch.services?.join(", ") ?? "N/A"}\n'
                    'Working Hours: ${branch.workingHours ?? "N/A"}',
                onTap: () {
                  // Tooltip like feature on single click
                  _showTooltip(context, branch.name, branch.services?.join(", ") ?? "N/A", branch.workingHours ?? "N/A");
                },
              ),
              onTap: () => _handleMarkerClick(
                  nearestBranch!
              ),//#tarek
            ));
          });
        }
      }

      // Set the nearest branch marker and move the camera to it
      if (nearestBranchLocation != null) {
        setState(() {
          _nearestBranchMarker = Marker(
            markerId: const MarkerId('nearest_branch'),
            position: nearestBranchLocation!,
            infoWindow: const InfoWindow(title: 'Nearest Branch 💫'),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            onTap: () => _handleMarkerClick(nearestBranchLocation as Branch),
          );

          _markers.add(_nearestBranchMarker!);
        });

        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(nearestBranchLocation, 14),
        );
      }
    }

    setState(() {
      // Set the initial camera position at the user's current location
      if (_currentLocation != null) {
        _mapController?.moveCamera(CameraUpdate.newLatLngZoom(_currentLocation!, 14));
      }
    });
  }

  void _handleMarkerClickx(branch) {
    _clickCount++;
    if (_clickTimer == null || !_clickTimer!.isActive) {
      _clickTimer = Timer(const Duration(milliseconds: 300), () {
        if (_clickCount == 1) {
          // Single click: show tooltip
          _showTooltip(context, branch.name, branch.services?.join(", ") ?? "N/A", branch.workingHours ?? "N/A");
        } else if (_clickCount == 2) {
          // Double click: open BranchDetailsScreen
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BranchDetailsScreen(branch: branch),
            ),
          );
        }
        _clickCount = 0; // Reset click count
      });
    }
  }

  void _handleMarkerClickzzz(Branch branch) {
    _clickCount++;
    if (_clickTimer == null || !_clickTimer!.isActive) {
      _clickTimer = Timer(const Duration(milliseconds: 300), () {
        if (_clickCount == 1) {
          // Single click: show tooltip
          _showTooltip(context, branch.name, branch.services?.join(", ") ?? "N/A", branch.workingHours ?? "N/A");
        } else if (_clickCount == 2) {
          // Double click: open BranchDetailsScreen
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BranchDetailsScreen(branch: branch),
            ),
          );
        }
        _clickCount = 0; // Reset click count
      });
    }
  }
  void _handleMarkerClick(Branch branch) {
    _clickCount++;
    if (_clickTimer == null || !_clickTimer!.isActive) {
      _clickTimer = Timer(const Duration(milliseconds: 300), () {
        if (_clickCount == 1) {
          // Single click: show quick details with option to open full details
          _showQuickDetailsBottomSheet(branch);
        } else if (_clickCount == 2) {
          // Double click: open BranchDetailsScreen directly
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BranchDetailsScreen(branch: branch),
            ),
          );
        }
        _clickCount = 0; // Reset click count
      });
    }
  }


  void _showQuickDetailsBottomSheet(Branch branch) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                branch.name,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Text('Services: ${branch.services?.join(", ") ?? "N/A"}'),
              Text('Working Hours: ${branch.workingHours ?? "N/A"}'),
              const SizedBox(height: 10),
              ElevatedButton(
                style: Constants.os_ButtonStyle,

                onPressed: () {
                  // Navigate to the full BranchDetailsScreen
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BranchDetailsScreen(branch: branch),
                    ),
                  );
                },
                child: const Text('View Full Details'),
              ),
            ],
          ),
        );
      },
    );
  }




  // Method to show tooltip when a marker is clicked
  void _showTooltip(BuildContext context, String title, String services, String workingHours) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Branch: $title\nServices: $services\nWorking Hours: $workingHours'),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final branchProvider = Provider.of<BranchProvider>(context);

    return Scaffold(
      appBar: buildAppBar(true, addtionalText: 'Branch Map'),
      body: branchProvider.isLoading || _currentLocation == null
          ? const Center(child: CircularProgressIndicator()) // Show loading until branches and location are loaded
          : GoogleMap(
        initialCameraPosition: CameraPosition(
          target: _currentLocation ?? const LatLng(24.774265, 46.738586), // Default to Riyadh if location isn't ready
          zoom: 12,
        ),
        markers: _markers,
        onMapCreated: (GoogleMapController controller) {
          _mapController = controller;
        },
        myLocationEnabled: true,
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    _clickTimer?.cancel();
    super.dispose();
  }
}
