///important hr app
library;

import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
// اختياري: لو حاب تشغّل Foreground service على أندرويد (يحتاج إضافة الباكدج)
// import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'package:xvanFieldOpt/app_theme.dart';
import 'package:xvanFieldOpt/HR/GpsRelated/GpsTrackingService.dart';
import 'package:xvanFieldOpt/HR/loginSteps/CompanyEntryScreen.dart';
import 'package:xvanFieldOpt/HR/LogoutScreen.dart';
import 'package:xvanFieldOpt/SelfServices/SelfServicesScreen.dart';

/// ========== Styles ==========
class AppStyles {
  static TextStyle appBarTitleStyle(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return TextStyle(
      fontSize: isArabic ? 13 : 14,
      fontWeight: FontWeight.bold,
      color: Colors.white,
      fontFamily: isArabic ? 'Amiri' : null,
    );
  }
}

/// ========== Helpers: حفظ/استرجاع آخر شاشة ==========
class LastRouteStore {
  static const _kKey = 'last_route_name';
  static Future<void> save(String routeName) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kKey, routeName);
  }

  static Future<String?> load() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getString(_kKey);
  }

  static Future<void> clear() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kKey);
  }
}

/// ========== (اختياري) Foreground Keeper لأندرويد ==========
class ForegroundKeeper {
  static bool _inited = false;

  static Future<void> initIfAndroid() async {
    if (_inited || kIsWeb || !Platform.isAndroid) return;
    _inited = true;
    // لو مستخدم flutter_foreground_task:
    // await FlutterForegroundTask.init(
    //   androidNotificationOptions: AndroidNotificationOptions(
    //     channelId: 'fieldopt_keepalive',
    //     channelName: 'FieldOpt – Keep Alive',
    //     channelDescription: 'Keeps FieldOpt alive during critical screens',
    //     channelImportance: NotificationChannelImportance.LOW,
    //     priority: NotificationPriority.LOW,
    //     silent: true,
    //   ),
    //   iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
    //   foregroundTaskOptions: const ForegroundTaskOptions(),
    // );
  }

  static Future<void> start({String? note}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    // await FlutterForegroundTask.startService(
    //   notificationTitle: 'FieldOpt',
    //   notificationText: note ?? 'Keeping session active…',
    // );
  }

  static Future<void> stop() async {
    if (kIsWeb || !Platform.isAndroid) return;
    // await FlutterForegroundTask.stopService();
  }
}

/// ========== main ==========
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  // تتبّع GPS حسب منطقك الحالي
  GpsTrackingService.startTracking();

  // (اختياري) جهّز الـ Foreground على أندرويد
  await ForegroundKeeper.initIfAndroid();
  await AppThemeController.instance.load();

  runApp(
    EasyLocalization(
      saveLocale: true,
      supportedLocales: const [Locale('en', 'US'), Locale('ar', 'AR')],
      path: 'assets/translations',
      fallbackLocale: const Locale('es', 'MX'),
      startLocale: const Locale('es', 'MX'),
      child: const MyApp(),
    ),
  );
}

/// ========== MyApp مع مراقبة دورة الحياة + استرجاع الحالة ==========
class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  // بسيط: افترضنا مستخدم غير مصادق. غيّره بمنطقك.
  bool isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// حفظ آخر Route عند الدخول للخلفية، واسترجاعه عند العودة
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // احفظ آخر شاشة ظاهرة (لو عندك Navigator)
      final ctx = navigatorKey.currentContext;
      final route = ModalRoute.of(ctx ?? context);
      final name = route?.settings.name;
      if (name != null) {
        await LastRouteStore.save(name);
      }
      // (اختياري) لو أنت على شاشة حسّاسة، فعّل Foreground
      // await ForegroundKeeper.start(note: 'Keeping your session active');
    } else if (state == AppLifecycleState.resumed) {
      // (اختياري) أوقف الـ Foreground لو شغّال
      // await ForegroundKeeper.stop();

      // استرجاع آخر شاشة بسرعة
      final last = await LastRouteStore.load();
      if (last != null && navigatorKey.currentState != null) {
        // لو المستخدم اتنقّل بعيد، مافيش داعي ترجع ترميه لشاشة ثانية
        // تأكد إننا مش بالفعل عليها
        final currentRoute =
            ModalRoute.of(navigatorKey.currentContext!)?.settings.name;
        if (currentRoute != last) {
          navigatorKey.currentState!.pushNamedAndRemoveUntil(
            last,
            (r) => true, // أو منطِقك الخاص
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          restorationScopeId:
              'app', // تفعيل State Restoration على مستوى التطبيق
          debugShowCheckedModeBanner: false,
          title: 'FieldOpt',

          // Localization
          supportedLocales: context.supportedLocales,
          localizationsDelegates: context.localizationDelegates,
          locale: context.locale,
          localeResolutionCallback: (locale, supportedLocales) {
            for (var supportedLocale in supportedLocales) {
              if (supportedLocale.languageCode == locale?.languageCode) {
                return supportedLocale;
              }
            }
            return supportedLocales.first;
          },

          themeMode: AppThemeController.instance.themeMode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),

          // مفاتيح التنقّل الموحّدة علشان نعرف أسماء الـ Routes ونسترجعها
          navigatorKey: navigatorKey,
          initialRoute: isAuthenticated ? Routes.home : Routes.companyEntry,
          routes: {
            Routes.companyEntry: (_) => const CompanyEntryScreen(),
            Routes.home: (_) => const HomeScreen(),
            Routes.logout: (_) => const LogoutScreen(),
            Routes.selfServices: (_) => const SelfServicesScreen(),
          },
        );
      },
    );
  }
}

/// مفاتيح Routes موحّدة
class Routes {
  static const companyEntry = '/companyEntry';
  static const home = '/home';
  static const logout = '/logout';
  static const selfServices = '/selfServices';
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// ========== HomeScreen (بسيطة مع أزرار تنتقل بالأسماء) ==========
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: AppBar(
          title: Text("Your Title", style: AppStyles.appBarTitleStyle(context)),
          elevation: 0,
        ),
      ),
      body: const Center(child: Text("Welcome to the App")),
    );
  }
}

/// ========== AuthGate (لو حاب تبقي عليه) ==========
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    // Placeholder: استخدم Routes بدل return widget مباشرة لسهولة الاسترجاع
    final bool isAuthenticated = false; // عدّل بمنطقك الحقيقي
    return isAuthenticated ? const HomeScreen() : const CompanyEntryScreen();
  }
}
