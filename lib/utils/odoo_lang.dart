import 'package:flutter/widgets.dart';

/// Turn a Flutter Locale into an Odoo lang code (underscore style).
/// Examples:
///   Locale('en','US') -> 'en_US'
///   Locale('ar','SA') -> 'ar_SA'
///   Locale('ar')      -> 'ar_001' (Odoo’s generic Arabic)
///   Locale('en')      -> 'en_US'  (sensible default)
String odooLangFromLocale(Locale locale) {
  final lang = locale.languageCode;
  final cc = locale.countryCode;

  if (cc != null && cc.isNotEmpty) return '${lang}_$cc';

  // No country? pick good Odoo defaults:
  switch (lang) {
    case 'ar':
      return 'ar_001';
    case 'en':
      return 'en_US';
    default:
    // Fallback: convert BCP-47 to Odoo style (en-GB -> en_GB)
      final tag = locale.toLanguageTag(); // e.g., en-GB
      return tag.replaceAll('-', '_');
  }
}
