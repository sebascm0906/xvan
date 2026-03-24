import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/CompanyNearstBranches/Models/BranchModel.dart';
import 'package:xvanFieldOpt/Constants.dart';

class BranchProvider with ChangeNotifier {
  List<Branch> _branches = [];
  bool _isLoading = true;

  List<Branch> get branches => _branches;
  bool get isLoading => _isLoading;

  // Fetch branch data once from the API
  Future<void> fetchBranches(BuildContext context ) async {
    const url = 'http://tester.tasawuq.org/get_records';
    const apiKey = '1jg7cfc3od';

    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "stock.warehouse",
        "domain": [
          [
            "company_id.id",
            "=",
            1
          ]
        ],
        "fieldsx": ["id", "name", "shop_tag_ids", "service_tag_ids"],
        "lang": AppGlobals.getLocalePrefix(context),
        "limit": 100,  // Retrieve 100 branches or you can paginate as needed
        "file": "url",
        "sudo": 1,
        "tags": ["shop_tag_ids", "service_tag_ids"]
      }
    };

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'api_key': apiKey,
        },
        body: jsonEncode(requestBody),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final List<dynamic> branchList = responseData['result']['response'];

        _branches = branchList.map((branchData) {
          return Branch(
            name: branchData['name'],
            location: branchData['latitude'] != null && branchData['longitude'] != null
                ? LatLng(branchData['latitude'], branchData['longitude'])
                : null,
            services: branchData['service_tag_ids'] is List
                ? List<String>.from(branchData['service_tag_ids'])
                : branchData['service_tag_ids'] != null
                ? [branchData['service_tag_ids'].toString()]
                : [],
            workingHours: branchData['working_hours'] ?? 'N/A',
            photoUrl: branchData['photo_url'] ?? '',
            extraServices: branchData['extra_services'] is List
                ? List<String>.from(branchData['extra_services'])
                : branchData['extra_services'] != null
                ? [branchData['extra_services'].toString()]
                : [],
            mobile: branchData['mobile'] ?? 'N/A',
            tel: branchData['tel'] ?? 'N/A',
            locationDescriptionAr: branchData['location_description_ar'] ?? 'N/A',
            locationDescriptionEn: branchData['location_description_en'] ?? 'N/A',
            shops: branchData['shop_tag_ids'] != null
                ? List<String>.from(branchData['shop_tag_ids'])
                : [],
            isCurrentlyOpen: branchData['is_currently_open'] ?? false,
          );
        }).toList();

        _isLoading = false;
        notifyListeners();  // Notify all listeners (screens) that data has changed
      } else {
        print('Failed to load branches. Status Code: ${response.statusCode}');
      }
    } catch (e) {
      print('Error occurred: $e');
    }
  }
}
