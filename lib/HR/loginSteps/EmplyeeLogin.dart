import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/CompanyEntryScreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HrLoginApp extends StatelessWidget {
  const HrLoginApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      debugShowCheckedModeBanner: false,
      title: tr("employee_login"),
      home: const HrLoginScreen(),
      theme: ThemeData(
        primarySwatch: AppGlobals.materialPrimarySwatch,
        appBarTheme: AppBarTheme(
          backgroundColor: AppGlobals.primaryColor,
          foregroundColor: Colors.white,
          elevation: 2,
          centerTitle: true,
        ),
      ),
    );
  }
}

class HrLoginScreen extends StatefulWidget {
  const HrLoginScreen({super.key});

  @override
  _HrLoginScreenState createState() => _HrLoginScreenState();
}

class _HrLoginScreenState extends State<HrLoginScreen> {
  static const String _brandLogoAsset = 'assets/branding/grupo_frio_logo.png';

  final TextEditingController barcodeController = TextEditingController();
  final TextEditingController pinController = TextEditingController();

  late final FocusNode _barcodeFocus;
  late final FocusNode _pinFocus;

  bool isLoading = false;
  String errorMessage = "";
  bool rememberMe = false;
  String companyName = "";
  bool _obscurePin = true;

  @override
  void initState() {
    super.initState();

    _barcodeFocus = FocusNode();
    _pinFocus = FocusNode();

    // Select-all on focus
    _barcodeFocus.addListener(() {
      if (_barcodeFocus.hasFocus) {
        final t = barcodeController.text;
        barcodeController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: t.length,
        );
      }
    });
    _pinFocus.addListener(() {
      if (_pinFocus.hasFocus) {
        final t = pinController.text;
        pinController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: t.length,
        );
      }
    });

    // Rebuild to show/hide clear buttons
    barcodeController.addListener(() => setState(() {}));
    pinController.addListener(() => setState(() {}));

    _loadSavedCredentials();
    _loadCompanyName();
  }

  @override
  void dispose() {
    _barcodeFocus.dispose();
    _pinFocus.dispose();
    barcodeController.dispose();
    pinController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      barcodeController.text = prefs.getString('barcode') ?? '';
      pinController.text = prefs.getString('pin') ?? '';
      rememberMe = prefs.getBool('rememberMe') ?? false;
    });
  }

  Future<void> _loadCompanyName() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      companyName = prefs.getString('companyName') ?? '';
    });
  }

  Future<void> login_hr_function() async {
    setState(() {
      isLoading = true;
      errorMessage = "";
    });

    final barcode = barcodeController.text.trim();
    final pin = pinController.text.trim();

    if (barcode.isEmpty || pin.isEmpty) {
      setState(() {
        errorMessage = tr("please_enter_barcode_and_pin");
        isLoading = false;
      });
      return;
    }

    final service = HrLoginService();
    final result = await service.loginHrUser(
      context: context,
      barcode: barcode,
      pin: pin,
      rememberMe: rememberMe,
    );

    if (!mounted) return;

    if (result != null) {
      setState(() {
        errorMessage = result;
      });
    }
    setState(() {
      isLoading = false;
    });
  }

  void goBackToCompanyScreen() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const CompanyEntryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        goBackToCompanyScreen();
        return false;
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppGlobals.bgLight, AppGlobals.bgDark],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Center(
            child: Card(
              elevation: 16,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              margin: const EdgeInsets.symmetric(horizontal: 24),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          size: 20,
                          color: AppGlobals.primaryColor,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: goBackToCompanyScreen,
                        tooltip: 'Back',
                      ),
                      Center(
                        child: Container(
                          width: 170,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Image.asset(
                            _brandLogoAsset,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (companyName.isNotEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              tr("employee_login"),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: AppGlobals.primaryColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                companyName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: Colors.black54,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          tr("employee_login"),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppGlobals.primaryColor,
                          ),
                        ),
                      const SizedBox(height: 24),

                      // BARCODE
                      TextField(
                        controller: barcodeController,
                        focusNode: _barcodeFocus,
                        textInputAction: TextInputAction.next,
                        keyboardType: TextInputType.number,
                        onTap: () {
                          final t = barcodeController.text;
                          barcodeController.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: t.length,
                          );
                        },
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          labelText: tr("employee_barcode"),
                          prefixIcon: const Icon(
                            Icons.qr_code_scanner,
                            color: AppGlobals.primaryColor,
                          ),
                          suffixIcon:
                              barcodeController.text.isEmpty
                                  ? null
                                  : IconButton(
                                    tooltip: tr("clear"),
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      barcodeController.clear();
                                      setState(() => errorMessage = "");
                                      _barcodeFocus.requestFocus();
                                    },
                                  ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onSubmitted: (_) => _pinFocus.requestFocus(),
                      ),
                      const SizedBox(height: 16),

                      // PIN
                      TextField(
                        controller: pinController,
                        focusNode: _pinFocus,
                        textInputAction: TextInputAction.done,
                        keyboardType: TextInputType.number,
                        obscureText: _obscurePin,
                        onTap: () {
                          final t = pinController.text;
                          pinController.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: t.length,
                          );
                        },
                        onSubmitted: (_) {
                          if (!isLoading) login_hr_function();
                        },
                        onEditingComplete: () {
                          if (!isLoading) login_hr_function();
                        },
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          labelText: tr("employee_pin"),
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                            color: AppGlobals.primaryColor,
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (pinController.text.isNotEmpty)
                                IconButton(
                                  tooltip: tr("clear"),
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    pinController.clear();
                                    setState(() => errorMessage = "");
                                    _pinFocus.requestFocus();
                                  },
                                ),
                              IconButton(
                                tooltip: _obscurePin ? tr("show") : tr("hide"),
                                icon: Icon(
                                  _obscurePin
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                                onPressed:
                                    () => setState(
                                      () => _obscurePin = !_obscurePin,
                                    ),
                              ),
                            ],
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),

                      Row(
                        children: [
                          Checkbox(
                            value: rememberMe,
                            onChanged:
                                (value) =>
                                    setState(() => rememberMe = value ?? false),
                          ),
                          Text(tr("remember_me")),
                        ],
                      ),

                      if (errorMessage.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            errorMessage,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      const SizedBox(height: 16),

                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: double.infinity,
                        height: 50,
                        decoration: BoxDecoration(
                          gradient:
                              isLoading
                                  ? null
                                  : const LinearGradient(
                                    colors: [
                                      Color(AppGlobals.colorIntPrim),
                                      AppGlobals.gradientEnd,
                                    ],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  ),
                          color: isLoading ? Colors.grey : null,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            if (!isLoading)
                              BoxShadow(
                                color: AppGlobals.primaryColor.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                          ],
                        ),
                        child: TextButton(
                          onPressed: isLoading ? null : login_hr_function,
                          child:
                              isLoading
                                  ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: Image.asset(
                                          _brandLogoAsset,
                                          width: 24,
                                          height: 24,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.3,
                                        ),
                                      ),
                                    ],
                                  )
                                  : Text(
                                    tr("login"),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                        ),
                      ),

                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Text(
                          AppGlobals.baseUrl,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
