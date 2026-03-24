import 'dart:io';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

// AppGlobals.baseUrl
class AppGlobals {
  static const bool useSoPayController = false;

  static const MaterialColor materialPrimarySwatch =
      MaterialColor(0xFF714B67, <int, Color>{
        50: Color(0xFFF3E5F5),
        100: Color(0xFFE1BEE7),
        200: Color(0xFFCE93D8),
        300: Color(0xFFBA68C8),
        400: Color(0xFFAB47BC),
        500: Color(0xFF714B67),
        600: Color(0xFF8E24AA),
        700: Color(0xFF7B1FA2),
        800: Color(0xFF6A1B9A),
        900: Color(0xFF4A148C),
      });

  // static const Color gradientStart = Color(0xFF714B67);
  static const Color gradientEnd = Color(0xFFDABFFF);
  // static const Color bgLight = Color(0xFF3A6073);  // Old gradient start
  static const Color bgLight = Color(0xFFf7f7f7);
  // static const Color bgDark = Color(0xFF16222A);  // Old gradient end
  static const Color bgDark = Color(0xFFeaeaea);

  static bool includeExtraFields = true; // or false based on your logic
  static const int colorIntPrim = 0xFF714B67; // default

  static const int colorIntPrimEmdad = 0xFF094152; //emdad color
  // static const int colorIntPrim = 0xFFAD1545; //petrogen
  // 0xFF3F51B5 //indigo

  static const MaterialColor primaryColor = MaterialColor(
    //  //

    //colorIntPrim
    colorIntPrimEmdad,
    <int, Color>{
      50: Color(colorIntPrim),
      100: Color(colorIntPrim),
      200: Color(colorIntPrim),
      300: Color(colorIntPrim),
      400: Color(colorIntPrim),
      500: Color(colorIntPrim), // base
      600: Color(colorIntPrim),
      700: Color(colorIntPrim),
      800: Color(colorIntPrim),
      900: Color(colorIntPrim),
    },
  );
  // static const Color primaryColor = Color(0xFFAD1545);
  static const Color accentColor = Color(0xFFF0A02A);
  static const Color whiteColor = Colors.white;

  // static final  FlutterLocalization localization = FlutterLocalization.instance;

  static String getLocalePrefix(BuildContext context) {
    String lang = context.locale.toString();
    if (lang == "en_US") return lang;
    return context.locale.toString().substring(0, 2); //"ar"
  }

  static bool includeApiKey = false;
  static String domain = '';
  static String odooDatabase = '';

  static String baseUrl = '';
  static String baseUrlGetRecords18 = '';
  // static String baseUrl_get_records_all_fields_no_img = '';

  //   AppGlobals.apiUrlCreateUpdate
  static String apiUrlCreateUpdate = '';
  static String apiKey = '';
  static String gfEmployeeToken = '';
  static String userName = '';
  static String password = '';
  static String companyName = '';
  static String original_company_name = '';

  static var number_of_days_to_check_cust_stat_purchases = 500;

  //static String employee_id = "2"; //test
}

class Constants {
  static ButtonStyle os_ButtonStyle = ElevatedButton.styleFrom(
    backgroundColor: const Color(
      0xff7c0123,
    ), //Color.fromARGB(255, 0, 122, 119),
    padding: const EdgeInsets.all(9.0),
  );

  static TextStyle os_TextStyle = const TextStyle(
    fontSize: 10.0,
    fontWeight: FontWeight.bold,
    decoration: TextDecoration.underline,
  );

  // Updated constants colors based on the extracted colors from the logo
  // static Color errorColor = const Color(0xffC85250);
  static Color primaryColor1 = const Color(0xff7c0123); // Deep maroon
  // static Color primaryColorWithOpacity = const Color(0xffffdfa2);  // Light peach
  // static String fontFamily = 'ElMessiri';

  static GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  static bool isAdminTesting = true;
  static const double smallPadding = 4.0;
  static const double bigPadding = 16.0;

  // App information
  static String appVersion = "1.4.0";
  static String appApiVersion = "1.4";
  static bool isIos = Platform.isIOS;

  static var CurrencySymbol = " MXN "; // '\$'

  static String formatToAccounting(double? value) {
    if (value == null) return '0.00'; // Handle null case
    final format = NumberFormat('#,##0.00');
    return format.format(value);
  }
}
