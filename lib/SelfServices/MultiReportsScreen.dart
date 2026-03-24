import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';

class MultiReportsScreen extends StatefulWidget {
  const MultiReportsScreen({super.key});

  @override
  _MultiReportsScreenState createState() => _MultiReportsScreenState();
}

class _MultiReportsScreenState extends State<MultiReportsScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _englishRecipientController = TextEditingController();
  final TextEditingController _arabicRecipientController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  String? _letterType;
  File? _selectedFile;
  bool _isLoading = false;

  final List<String> _letterTypes = [
    "تعريف (عربي/إنجليزي)",
    "طلب إجازة",
    "طلب راتب",
    "أخرى"
  ];

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    const String url = "http://e.cccc.sa:9010/api/create_update";
    const String apiKey = "xxxxx";

    Map<String, String> headers = {
      "Content-Type": "application/json",
      "api_key": apiKey,
    };

    Map<String, dynamic> body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "multi.reports",
        "method": "create",
        "dict": {
          "letter_type": _letterType,
          "recipient_in_english": _englishRecipientController.text,
          "recipient_in_arabic": _arabicRecipientController.text,
          "description": _descriptionController.text,
          "attachment": _selectedFile != null ? [1] : [],
        }
      }
    };

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: json.encode(body),
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        if (responseData['result'] != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Report submitted successfully!")),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: ${responseData['error']['message']}")),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to submit report. Status code: ${response.statusCode}")),
        );
      }
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $error")),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _selectFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles();
    if (result != null) {
      setState(() {
        _selectedFile = File(result.files.single.path!);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("الخطابات"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "تفاصيل الخطاب",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _letterType,
                  onChanged: (value) {
                    setState(() {
                      _letterType = value;
                    });
                  },
                  items: _letterTypes.map((type) {
                    return DropdownMenuItem<String>(
                      value: type,
                      child: Text(type),
                    );
                  }).toList(),
                  decoration: const InputDecoration(
                    labelText: "نوع الخطاب",
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "يرجى اختيار نوع الخطاب";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _englishRecipientController,
                  decoration: const InputDecoration(
                    labelText: "موجه إلى (بالإنجليزي)",
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "يرجى إدخال الموجه إليه (بالإنجليزي)";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _arabicRecipientController,
                  decoration: const InputDecoration(
                    labelText: "موجه إلى (بالعربي)",
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "يرجى إدخال الموجه إليه (بالعربي)";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: "السبب",
                    hintText: "اكتب الوصف...",
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "يرجى إدخال السبب";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    ElevatedButton(
                      onPressed: _selectFile,
                      child: const Text("اضغط للتحميل"),
                    ),
                    const SizedBox(width: 16),
                    if (_selectedFile != null)
                      Expanded(
                        child: Text(
                          _selectedFile!.path.split('/').last,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 32),
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : Center(
                  child: ElevatedButton(
                    onPressed: _submitReport,
                    child: const Text("إرسال"),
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
