// import 'package:xvanFieldOpt/HR/HomeScreen.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_localizations/flutter_localizations.dart';
// import 'package:easy_localization/easy_localization.dart';
//
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   await EasyLocalization.ensureInitialized();
//
//   runApp(
//     EasyLocalization(
//       saveLocale: true,
//         supportedLocales: [Locale('en', 'US'), Locale('ar', 'AR')],
//         path: 'assets/translations', // <-- change the path of the translation files
//         fallbackLocale: Locale('en', 'US'),
//         child: MyApp()
//     ),
//   );
// }
//
// class MyApp extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       localizationsDelegates: context.localizationDelegates,
//       supportedLocales: context.supportedLocales,
//       locale: context.locale,
//       home: HomeScreen(), // your home screen
//     );
//   }
// }




///important nearst app
// import 'package:nearest_branches/BranchMapScreen.dart';
// import 'package:nearest_branches/HR/CheckInScreen.dart';
// import 'package:nearest_branches/Providers/BranchProvider.dart';
// import 'package:nearest_branches/UI/SplashScreen.dart';
// import 'package:nearest_branches/UserInfoScreen.dart';
// import 'BranchListScreen.dart';
// import 'package:provider/provider.dart';
//
//
// void main() {
//   runApp(
//     MultiProvider(
//       providers: [
//         ChangeNotifierProvider(create: (_) => BranchProvider()),  // Providing BranchProvider
//       ],
//       child: const MyApp(),
//     ),
//   );
// }
//
//
// class MyApp extends StatelessWidget {
//   const MyApp({super.key});
//
//   @override
//   Widget build(BuildContext context) {
//     return const MaterialApp(
//       debugShowCheckedModeBanner: false,
//       home: SplashScreen(),
//     );
//   }
//
// }
//
//
//
//
//