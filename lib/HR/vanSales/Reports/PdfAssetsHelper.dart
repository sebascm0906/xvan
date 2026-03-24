import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';

class PdfAssetsHelper {
  static Future<Uint8List?> getCompanyLogoBytes() async {
    final String logoUrl = "${AppGlobals.baseUrl}/web/content/res.company/1/logo/logo";

    try {
      final response = await http.get(Uri.parse(logoUrl));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      } else {
        print("Logo fetch failed: Status ${response.statusCode}");
        return null;
      }
    } catch (e) {
      print("Failed to load logo: $e");
      return null;
    }
  }
}
