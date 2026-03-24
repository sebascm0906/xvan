import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/os_api_client.dart';
import 'package:xvanFieldOpt/HR/loginSteps/EmplyeeLogin.dart';

class CompanyEntryScreenHelper {
  static Future<void> quickLogin(
      BuildContext context,
      String name,
      String db, {
        String userName = "admin",
        String password = "admin",
        String url = "",
        String original_company_name = "",
      }) async {
    String domain = url.isNotEmpty ? url : "https://$db.dev.odoo.com/";

    AppGlobals.domain = domain;
    AppGlobals.odooDatabase = db;
    AppGlobals.baseUrl = domain;
    AppGlobals.baseUrlGetRecords18 = "${domain}get_records";
    AppGlobals.apiUrlCreateUpdate = "${domain}api/create_update";
    // AppGlobals.apiKey = "yabl3zb2ie1";
    AppGlobals.apiKey = "";
    AppGlobals.userName = userName;
    AppGlobals.password = password;
    AppGlobals.companyName = name;
    AppGlobals.original_company_name = original_company_name;

    final success = await refreshOsApiKey(context);
    if (!success) return;
    if (!context.mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const HrLoginScreen()),
    );
  }


  static Future<void> useTestServer(BuildContext context) async {

    AppGlobals.domain = "od17";
    AppGlobals.odooDatabase = "emdad99_07_07";
    AppGlobals.baseUrl = "http://${AppGlobals.domain}.tasawuq.org/";
    AppGlobals.baseUrlGetRecords18 =
    "https://${AppGlobals.domain}.tasawuq.org/get_records";
    AppGlobals.apiUrlCreateUpdate =
    "https://${AppGlobals.domain}.tasawuq.org/api/create_update";
    AppGlobals.apiKey = "";
    AppGlobals.userName = "tarek";
    AppGlobals.password = "9111tarek";

    final success = await refreshOsApiKey(context);
    if (!success) return;
    if (!context.mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const HrLoginScreen()),
    );
  }

  static final List<CompanyLoginInfo> companyLogins = [
    //company db username pass url:

    CompanyLoginInfo("grupofrio", "grupofrio-grupofrio-20239580", "direccion@grupofrio.mx", "AbundanciaGrupoFrio2025." , url : "http://grupofrio.odoo.com/"),

  ];

  static Future<bool> refreshOsApiKey(BuildContext context) async {
    try {
      if (AppGlobals.baseUrl.isEmpty || AppGlobals.odooDatabase.isEmpty) {
        throw Exception("Faltan datos de servidor/DB");
      }

      final client = OsApiClient(
        baseUrl: AppGlobals.baseUrl,
        db: AppGlobals.odooDatabase,
      );
      final apiKey = await client.signInAndGetApiKey(
        login: AppGlobals.userName,
        password: AppGlobals.password,
      );
      AppGlobals.apiKey = apiKey;
      return true;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al obtener Api-Key: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return false;
    }
  }
}

class CompanyLoginInfo {
  final String name;
  final String db;
  final String userName;
  final String password;
  final String url;
  // final int colorIntPrim;
  // Color(AppGlobals.colorIntPrim)
  CompanyLoginInfo(
      this.name,
      this.db,
      this.userName,
      this.password, {
        this.url = "", // ✅ default value must be here
        // this.colorIntPrim = 0xFF714B67, // ✅ default value must be here
      });
}

