import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/app_theme.dart';
import 'package:xvanFieldOpt/HR/HomeScreen.dart';
import 'package:xvanFieldOpt/HR/loginSteps/CompanyEntryScreenHelper.dart';
import 'package:xvanFieldOpt/HR/loginSteps/EmplyeeLogin.dart';

class CompanyEntryScreen extends StatefulWidget {
  const CompanyEntryScreen({super.key});

  @override
  State<CompanyEntryScreen> createState() => _CompanyEntryScreenState();
}

class _CompanyEntryScreenState extends State<CompanyEntryScreen> {
  static const String _brandLogoAsset = 'assets/branding/grupo_frio_logo.png';

  final TextEditingController _companyController = TextEditingController();
  late final FocusNode _companyFocus;

  bool _loading = false;
  bool _isSubmitting = false;
  String? _error;
  bool rememberMe = true; // ✅ Default is checked

  @override
  void initState() {
    super.initState();

    _companyFocus = FocusNode();
    _companyFocus.addListener(() {
      if (_companyFocus.hasFocus) {
        final text = _companyController.text;
        _companyController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: text.length,
        );
      }
    });

    _companyController.addListener(() => setState(() {}));
    _loadSavedCompanyName();
  }

  @override
  void dispose() {
    _companyFocus.dispose();
    _companyController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCompanyName() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('companyName');
    final savedRemember = prefs.getBool('rememberCompany') ?? true;
    setState(() {
      if (savedName != null && savedRemember) {
        _companyController.text = savedName;
      }
      rememberMe = savedRemember;
    });
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 14)),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _submitCompany() async {
    if (_isSubmitting) return;
    final companyName = _companyController.text.trim().toLowerCase();

    if (companyName.isEmpty || companyName == "notallowed") {
      final msg =
          companyName.isEmpty
              ? tr("company_required")
              : tr("company_does_not_exist");
      if (mounted) {
        setState(() => _error = msg);
      }
      return;
    }

    _isSubmitting = true;
    if (mounted) setState(() => _loading = true);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rememberCompany', rememberMe);
    if (rememberMe) {
      await prefs.setString('companyName', companyName);
    } else {
      await prefs.remove('companyName');
    }

    if (AppGlobals.original_company_name == "") {
      AppGlobals.original_company_name = companyName;
    }
    if (companyName == "petroly") {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
      return;
    }

    for (final company in CompanyEntryScreenHelper.companyLogins) {
      if (company.name == companyName) {
        if (!mounted) return;
        await CompanyEntryScreenHelper.quickLogin(
          context,
          company.name,
          company.db,
          userName: company.userName,
          password: company.password,
          url: company.url,
          original_company_name: company.name,
        );
        return;
      }
    }

    try {
      final response = await http.get(
        Uri.parse(
          'https://odoostationcredentialapivs-b5d7d2evcnehfyga.uaenorth-01.azurewebsites.net/api/company/$companyName',
        ),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final isInvalid =
            data['serverUrl'] == null ||
            data['databaseName'] == null ||
            data['serverUrl'].toString().toLowerCase().contains("default") ||
            data['databaseName'].toString().toLowerCase() == "notallowed";

        if (isInvalid) {
          if (mounted) setState(() => _error = tr("company_does_not_exist"));
          return;
        }

        AppGlobals.odooDatabase = data['databaseName'];
        AppGlobals.baseUrl = data['serverUrl'];
        AppGlobals.baseUrlGetRecords18 = "${data['serverUrl']}get_records";
        AppGlobals.apiUrlCreateUpdate = "${data['serverUrl']}api/create_update";
        AppGlobals.apiKey = data['apiKey'] ?? '';
        AppGlobals.userName = data['userName'];
        AppGlobals.password = data['password'];
        AppGlobals.companyName = companyName;

        if (!mounted) return;
        final ok = await CompanyEntryScreenHelper.refreshOsApiKey(context);
        if (!ok) {
          return;
        }

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const HrLoginScreen()),
          );
        }
      } else {
        if (mounted) setState(() => _error = tr("company_not_found"));
      }
    } catch (e) {
      _showSnack("${tr("error")}: $e");
    } finally {
      _isSubmitting = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: context.appLoginGradient,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: AnimatedScale(
            scale: 1,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutBack,
            child: Card(
              elevation: 16,
              shadowColor: AppGlobals.primaryColor.withOpacity(0.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              margin: const EdgeInsets.symmetric(horizontal: 24),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 170,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color:
                            context.isDarkMode
                                ? const Color(0xFF0D0F14)
                                : Colors.black,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Image.asset(_brandLogoAsset, fit: BoxFit.contain),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      tr("company_name"),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _companyController,
                      focusNode: _companyFocus,
                      textInputAction:
                          TextInputAction.done, // ✅ shows "Done" on mobile
                      onSubmitted: (_) {
                        // ✅ fires on soft keyboard "Done"
                        if (!_loading && !_isSubmitting) _submitCompany();
                      },
                      onEditingComplete: () {
                        // ✅ fallback for some keyboards/desktops
                        if (!_loading && !_isSubmitting) _submitCompany();
                      },
                      onTap: () {
                        final t = _companyController.text;
                        _companyController.selection = TextSelection(
                          baseOffset: 0,
                          extentOffset: t.length,
                        );
                      },
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: context.appSurfaceMuted,
                        labelText: tr("company_name"),
                        labelStyle: TextStyle(color: theme.colorScheme.primary),
                        prefixIcon: Icon(
                          Icons.business_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        suffixIcon:
                            _companyController.text.isEmpty
                                ? null
                                : IconButton(
                                  tooltip: tr("clear"),
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _companyController.clear();
                                    setState(() => _error = null);
                                    _companyFocus.requestFocus();
                                  },
                                ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: context.appBorder),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: theme.colorScheme.primary,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Checkbox(
                          value: rememberMe,
                          onChanged: (value) {
                            setState(() => rememberMe = value ?? true);
                          },
                        ),
                        Text(tr("remember_me")),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child:
                          _error == null
                              ? const SizedBox.shrink()
                              : Padding(
                                key: ValueKey(_error),
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                    ),
                    const SizedBox(height: 20),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: double.infinity,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient:
                            _loading
                                ? null
                                : const LinearGradient(
                                  colors: [
                                    Color(AppGlobals.colorIntPrim),
                                    AppGlobals.gradientEnd,
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                        color: _loading ? Colors.grey : null,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          if (!_loading)
                            BoxShadow(
                              color: AppGlobals.primaryColor.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                        ],
                      ),
                      child: TextButton(
                        onPressed: _loading ? null : _submitCompany,
                        child:
                            _loading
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
                                  tr("continue"),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed:
                          () async =>
                              CompanyEntryScreenHelper.useTestServer(context),
                      icon: Icon(
                        Icons.settings,
                        color: theme.colorScheme.primary,
                      ),
                      label: Text(
                        tr("test_server"),
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
