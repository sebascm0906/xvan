// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'dart:convert';
//
// class CreateLeadScreen extends StatefulWidget {
//   @override
//   _CreateLeadScreenState createState() => _CreateLeadScreenState();
// }
//
// class _CreateLeadScreenState extends State<CreateLeadScreen> {
//   final _formKey = GlobalKey<FormState>();
//   final TextEditingController _nameController = TextEditingController();
//   final TextEditingController _emailController = TextEditingController();
//   final TextEditingController _phoneController = TextEditingController();
//   final TextEditingController _descriptionController = TextEditingController();
//
//   bool _isSubmitting = false;
//
//   Future<void> _createLead() async {
//     if (!_formKey.currentState!.validate()) return;
//
//     setState(() {
//       _isSubmitting = true;
//     });
//
//     const String url = 'https://your-odoo-domain.com/jsonrpc';
//     const String db = 'your-database';
//     const String username = 'your-username';
//     const String password = 'your-password';
//
//     try {
//       // Step 1: Authenticate and get uid
//       var authResponse = await http.post(
//         Uri.parse(url),
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode({
//           'jsonrpc': '2.0',
//           'method': 'call',
//           'params': {
//             'service': 'common',
//             'method': 'authenticate',
//             'args': [db, username, password, {}]
//           },
//           'id': 1,
//         }),
//       );
//
//       var authResult = jsonDecode(authResponse.body);
//       int uid = authResult['result'];
//
//       if (uid == 0) {
//         throw Exception('Authentication failed');
//       }
//
//       // Step 2: Create Lead
//       var createResponse = await http.post(
//         Uri.parse(url),
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode({
//           'jsonrpc': '2.0',
//           'method': 'call',
//           'params': {
//             'service': 'object',
//             'method': 'execute_kw',
//             'args': [
//               db,
//               uid,
//               password,
//               'crm.lead',
//               'create',
//               [
//                 {
//                   'name': _nameController.text,
//                   'email_from': _emailController.text,
//                   'phone': _phoneController.text,
//                   'description': _descriptionController.text,
//                 }
//               ]
//             ],
//           },
//           'id': 2,
//         }),
//       );
//
//       var createResult = jsonDecode(createResponse.body);
//
//       if (createResult['error'] != null) {
//         throw Exception(createResult['error']['data']['message']);
//       }
//
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Lead created successfully!')),
//       );
//
//       _formKey.currentState!.reset();
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Error: $e')),
//       );
//     } finally {
//       setState(() {
//         _isSubmitting = false;
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('Create New CRM Lead'),
//       ),
//       body: Padding(
//         padding: const EdgeInsets.all(16.0),
//         child: Form(
//           key: _formKey,
//           child: ListView(
//             children: [
//               TextFormField(
//                 controller: _nameController,
//                 decoration: InputDecoration(labelText: 'Name'),
//                 validator: (value) => value!.isEmpty ? 'Enter name' : null,
//               ),
//               TextFormField(
//                 controller: _emailController,
//                 decoration: InputDecoration(labelText: 'Email'),
//                 validator: (value) => value!.isEmpty ? 'Enter email' : null,
//               ),
//               TextFormField(
//                 controller: _phoneController,
//                 decoration: InputDecoration(labelText: 'Phone'),
//                 validator: (value) => value!.isEmpty ? 'Enter phone' : null,
//               ),
//               TextFormField(
//                 controller: _descriptionController,
//                 decoration: InputDecoration(labelText: 'Description'),
//                 maxLines: 3,
//               ),
//               SizedBox(height: 20),
//               ElevatedButton(
//                 onPressed: _isSubmitting ? null : _createLead,
//                 child: _isSubmitting
//                     ? CircularProgressIndicator()
//                     : Text('Create Lead'),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
