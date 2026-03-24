import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/CompanyNearstBranches/Models/BranchModel.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/widgets/CustomAppBar.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'; // For LatLng type

class BranchDetailsScreen extends StatelessWidget {
  final Branch branch;

  const BranchDetailsScreen({super.key, required this.branch});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildAppBar(true , addtionalText :'${branch.name} - Details'),
      // appBar: AppBar(
      //   title: Text('${branch.name} - Details'),
      // ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.network(branch.photoUrl!, fit: BoxFit.cover),
              const SizedBox(height: 20),

              Text(
                branch.name,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 10),
              _buildInfoRow('Working Hours:', branch.workingHours!),
              _buildInfoRow('Services:', branch.services!.join(', ')),

              // Show additional fields if they are provided
              if (branch.mobile != null) _buildInfoRow('Mobile:', branch.mobile!),
              if (branch.tel != null) _buildInfoRow('Telephone:', branch.tel!),
              if (branch.locationDescriptionAr != null)
                _buildInfoRow('Location (Arabic):', branch.locationDescriptionAr!),
              if (branch.locationDescriptionEn != null)
                _buildInfoRow('Location (English):', branch.locationDescriptionEn!),
              if (branch.isCurrentlyOpen != null)
                _buildInfoRow('Currently Open:', branch.isCurrentlyOpen! ? 'Yes' : 'No'),

              if (branch.shops != null && branch.shops!.isNotEmpty)
                _buildInfoRow('Shops:', branch.shops!.join(', ')),

              const SizedBox(height: 10),

              ElevatedButton(
                style: Constants.os_ButtonStyle,

                onPressed: () {
                  _openGoogleMaps(branch.location!);
                },
                child: const Text('Open in Google Maps'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Function to open Google Maps at the given location
  void _openGoogleMaps(LatLng location) async {
    final googleMapsUrl = 'https://www.google.com/maps/search/?api=1&query=${location.latitude},${location.longitude}';

    if (await canLaunch(googleMapsUrl)) {
      await launch(googleMapsUrl);
    } else {
      throw 'Could not open Google Maps.';
    }
  }

  // Helper method to create information rows
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Text(
            '$label ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
