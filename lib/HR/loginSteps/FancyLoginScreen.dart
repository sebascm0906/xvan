import 'package:xvanFieldOpt/HR/loginSteps/EmplyeeLogin.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xvanFieldOpt/HR/api/os_api_client.dart';

class FancyLoginScreen extends StatefulWidget {
  const FancyLoginScreen({super.key});

  @override
  _FancyLoginScreenState createState() => _FancyLoginScreenState();
}

class _FancyLoginScreenState extends State<FancyLoginScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _dbController = TextEditingController();
  final TextEditingController _serverUrlController = TextEditingController();

  bool _rememberMe = false;
  bool _showServerAndDb = false;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _usernameController.text = prefs.getString('username') ?? "";
      _serverUrlController.text =
          prefs.getString('server_url') ?? AppGlobals.baseUrl;
      _dbController.text =
          prefs.getString('db') ?? AppGlobals.odooDatabase; //od17
      _passwordController.text =
          prefs.getBool('remember_me') ?? false
              ? prefs.getString('password') ?? ""
              : "";
      _rememberMe = prefs.getBool('remember_me') ?? false;
    });
  }

  Future<void> _saveCredentials(String apiKey, String employeeId) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('username', _usernameController.text);
    await prefs.setString('server_url', _serverUrlController.text);
    await prefs.setString('db', _dbController.text);
    await prefs.setBool('remember_me', _rememberMe);
    if (_rememberMe) {
      await prefs.setString('password', _passwordController.text);
    } else {
      await prefs.remove('password');
    }
  }

  String _withTrailingSlash(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }

  Future<void> _handleLogin() async {
    final baseUrl = _withTrailingSlash(_serverUrlController.text);
    final db = _dbController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    try {
      final client = OsApiClient(baseUrl: baseUrl, db: db);
      final apiKey = await client.signInAndGetApiKey(
        login: username,
        password: password,
      );

      AppGlobals.baseUrl = baseUrl;
      AppGlobals.odooDatabase = db;
      AppGlobals.userName = username;
      AppGlobals.password = password;
      AppGlobals.apiKey = apiKey;
      AppGlobals.baseUrlGetRecords18 = '${baseUrl}get_records';
      AppGlobals.apiUrlCreateUpdate = '${baseUrl}api/create_update';

      await _saveCredentials(apiKey, "");

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => HrLoginApp()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Login failed: $e', maxLines: 3),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height,
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: context.appLoginGradient,
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 10,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          "Login",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppGlobals.primaryColor,

                            // color: Colors.blueAccent,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildTextField(
                          _usernameController,
                          "Username",
                          Icons.person,
                        ),
                        const SizedBox(height: 10),
                        _buildTextField(
                          _passwordController,
                          "Password",
                          Icons.lock,
                          isPassword: true,
                        ),
                        const SizedBox(height: 5),
                        ExpansionTile(
                          title: Text(
                            "Server & Database Settings",
                            style: TextStyle(color: context.appPrimaryText),
                          ),
                          initiallyExpanded: _showServerAndDb,
                          onExpansionChanged: (expanded) {
                            setState(() {
                              _showServerAndDb = expanded;
                            });
                          },
                          children: [
                            _buildTextField(
                              _serverUrlController,
                              "Server URL",
                              Icons.public,
                            ),
                            const SizedBox(height: 5),
                            _buildTextField(
                              _dbController,
                              "Database",
                              Icons.storage,
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              onChanged: (value) {
                                setState(() {
                                  _rememberMe = value!;
                                });
                              },
                            ),
                            Text(
                              "Remember Me",
                              style: TextStyle(color: context.appPrimaryText),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ElevatedButton(
                          onPressed: _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppGlobals.primaryColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 100,
                              vertical: 14,
                            ),
                          ),
                          child: const Text(
                            "Login",
                            style: TextStyle(fontSize: 18, color: Colors.white),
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
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool isPassword = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
