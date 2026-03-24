import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/CompanyNearstBranches/BranchListScreen.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/widgets/CustomAppBar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FancyLoginScreen extends StatefulWidget {
  const FancyLoginScreen({super.key});

  @override
  _FancyLoginScreenState createState() => _FancyLoginScreenState();
}

class _FancyLoginScreenState extends State<FancyLoginScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _dbController = TextEditingController();
  final TextEditingController _serverUrlController = TextEditingController();
  bool _rememberMe = false;
  AnimationController? _controller;
  Animation<double>? _animation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _controller!,
      curve: Curves.easeInOut,
    );

    _loadSavedCredentials();
  }

  bool _isTestServerCollapsed = true;
  bool _isLiveServerCollapsed = true;

  void _toggleLiveServerPanel() {
    setState(() {
      _isLiveServerCollapsed = !_isLiveServerCollapsed;
      _isTestServerCollapsed = true; // Close the test server panel
      _isLiveServerCollapsed
          ? _controller!.reverse()
          : _controller!.forward(); // Animate the panel
    });
  }

  // Function to load saved credentials from SharedPreferences
  Future<void> _loadSavedCredentials() async {
    return;
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _usernameController.text = prefs.getString('username') ?? '';
      _serverUrlController.text = prefs.getString('server_url') ?? '';
      _dbController.text = prefs.getString('db') ?? '';



      _rememberMe = prefs.getBool('remember_me') ?? false;
      if (_rememberMe) {
        _passwordController.text = prefs.getString('password') ?? '';
      }
    });
  }

  // Function to save credentials to SharedPreferences
  Future<void> _saveCredentials() async {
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

  Future<Map<String, dynamic>> authenticateUsernew(
      String username, String password, String db) async {
    final url = '${_serverUrlController.text}api/sign-in'; // Replace with your Odoo server URL
    var headers = {
      'Content-Type': 'application/json',
      //'Cookie': 'session_id=ba99e2b4a46f36ab62f97b0a4c60a6a9f478261d'
    };
    var request = http.Request('POST', Uri.parse(url));
    request.body = json.encode(
        {
          "jsonrpc": "2.0",
          "params": {
            "db": "odoo17",
            "login": "test",
            "password": "12345678",
            "force_login": 1
          }
        }

    );
    request.headers.addAll(headers);
    try {
      final response = await http.post(Uri.parse(url),
          body: request.body, headers: request.headers);
      var result = json.decode(response.body);
      if (result["result"] == null) {
        return {};
      }
      return result;
    } catch (e) {
      // Handle the error here
      print('Error: $e');
      return {}; // Return an empty result or an appropriate value indicating the error
    }
  }



  Future<Map<String, dynamic>> authenticateUser(
      String username, String password, String db) async {


    final url = '${_serverUrlController.text}login'; // Replace with your Odoo server URL
        //'api/sign-in'; // Replace with your Odoo server URL

    var headers = {
      'Content-Type': 'application/json',
      //'Cookie': 'session_id=ba99e2b4a46f36ab62f97b0a4c60a6a9f478261d'
    };
    var request = http.Request('POST', Uri.parse(url));
    request.body = json.encode({
      "jsonrpc": "2.0",
      "params": {
        "db": db, //
        "username": username, //_usernameController.text ,//"test",
        "password": password //_passwordController.text ,//"12345678"
      }
    });
    request.headers.addAll(headers);
    try {
      final response = await http.post(Uri.parse(url),
          body: request.body, headers: request.headers);
      var result = json.decode(response.body);
      if (result["result"] == null) {
        return {};
      }
      return result;
    } catch (e) {
      // Handle the error here
      print('Error: $e');
      return {}; // Return an empty result or an appropriate value indicating the error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildAppBar(true , addtionalText :'Login' ),

      // appBar: buildAppBar(false),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const SizedBox(
                  height: 11,
                ),

                ElevatedButton(
                  style: Constants.os_ButtonStyle,
                  onPressed: () async {
                    AppGlobals.baseUrl = "http://tester.tasawuq.org/";
                    AppGlobals.baseUrl = "http://od18.tasawuq.org/";

                    // baseUrl_get_records = "http://tester.tasawuq.org/generic_api/query";
                  //  baseUrl_get_records = "http://od18.tasawuq.org/generic_api/query";

                    //AppGlobals.baseUrl = "http://tester.tasawuq.org/";


                    _serverUrlController.text = AppGlobals.baseUrl;
                    //todo check user in odoo server

                    //var x = await authenticateUser("ad", "12345678", "od992");
                    //var x = await authenticateUser("a@a.a", "123", "oodd1188x");
                    var x = await authenticateUser(AppGlobals.userName, AppGlobals.password, AppGlobals.odooDatabase);

                    if (x.isEmpty) {
                      //||  x[0] ==null
                      // Show a Snackbar indicating that the result is empty
                      const snackBar = SnackBar(
                        content: Text(' Server is not available , please try again later.'),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(snackBar);
                      return;
                    }
                    // Save credentials when logging in
                    //  await _saveCredentials();
                    bool loginSuccess = true;
                    if (loginSuccess) {
                      // If login is successful, navigate to SalesScreen
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const BranchListScreen()),
                      );
                    }
                  },
                  child: const Text('           Test Server (Direct Login)         '),
                ),
                const SizedBox(height: 12.0),


                //oooooooooooooooorrrrrrrrrrrrrrrrrr temporary comminted for google upload
                const LoginSignUpSplitWidget(),
                const SizedBox(height: 12.0),
                ElevatedButton(
                  style: Constants.os_ButtonStyle,
                  onPressed: _toggleLiveServerPanel,
                  child: const Text('Live Server'),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  // vsync: this,
                  child: _isLiveServerCollapsed
                      ? const SizedBox(height: 0)
                      : Column(
                          children: [
                            TextFormField(
                              onChanged: (value) => setState(() {}),
                              controller: _usernameController,
                              decoration: InputDecoration(
                                  labelText: 'Username',
                                  icon: Icon(
                                    Icons.person,
                                    color: Constants.primaryColor1,
                                  ),
                                  focusColor: Constants.primaryColor1),
                              cursorColor: Constants.primaryColor1,
                              style: TextStyle(color: Constants.primaryColor1),
                            ),
                            TextFormField(
                              onChanged: (value) => setState(() {}),
                              controller: _passwordController,
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                icon: Icon(
                                  Icons.lock,
                                  color: Constants.primaryColor1,
                                ),
                              ),
                            ),
                            TextFormField(
                              onChanged: (value) => setState(() {}),
                              controller: _serverUrlController,
                              decoration: InputDecoration(
                                labelText: 'Server URL',
                                icon: Icon(
                                  Icons.public,
                                  color: Constants.primaryColor1,
                                ),
                              ),
                            ),
                            TextFormField(
                              onChanged: (value) => setState(() {}),
                              controller: _dbController,
                              decoration: InputDecoration(
                                labelText: 'Database',
                                hintText: 'optional',
                                icon: Icon(
                                  Icons.center_focus_strong,
                                  color: Constants.primaryColor1,
                                ),
                              ),
                            ),
                            Row(
                              children: <Widget>[
                                Checkbox(
                                  //checkColor: Constants.primaryColor1,
                                  value: _rememberMe,
                                  onChanged: (value) => {
                                    setState(() {
                                      _rememberMe = value!;
                                    })
                                  },
                                ),
                                const Text('Remember Me'),
                              ],
                            ),
                            const SizedBox(height: 20.0),
                            Visibility(
                              visible:
                              true || (
                              _usernameController.text.isNotEmpty &&
                                  _passwordController.text.isNotEmpty &&
                                  _serverUrlController.text.isNotEmpty),
                              child: ElevatedButton(
                                style: Constants.os_ButtonStyle,
                                onPressed: () async {
                                  if (_passwordController.text == "") {
                                    _passwordController.text = "12345678";
                                  }
                                  if (_usernameController.text == "") {
                                    _usernameController.text = "test";
                                  }
                                  if (_serverUrlController.text == "") {
                                    _serverUrlController.text = "http://20.21.101.164:9016/"; //"http://20.21.101.164:9016/";
                                  }
                                  if (_dbController.text == "") {
                                    _dbController.text = "odoo117";
                                  }
                                  //todo check user in odoo server
                                  var x = await authenticateUser(
                                      _usernameController.text,
                                      _passwordController.text,
                                      _dbController.text);
                                  // Save credentials when logging in
                                  await _saveCredentials();
                                  AppGlobals.baseUrl = _serverUrlController.text;
                                  bool loginSuccess = false;
                                  if (x["result"] != null) {
                                    loginSuccess = true;
                                  } else {
                                    print("fail login");
                                  }
                                  if (loginSuccess) {
                                    // If login is successful, navigate to SalesScreen
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (context) => const BranchListScreen()),
                                    );
                                  }
                                  // Add your login logic here
                                },
                                child: const Text('           Login         '),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginSignUpSplitWidget extends StatelessWidget {
  const LoginSignUpSplitWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Expanded(
                child: Divider(
                  color: Colors.grey,
                  thickness: 1.0,
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(
                  'or',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: Colors.grey,
                  thickness: 1.0,
                ),
              ),
            ],
          ),
        ),


      ],
    );
  }

  void _toggleLiveServerPanel() {}
}
