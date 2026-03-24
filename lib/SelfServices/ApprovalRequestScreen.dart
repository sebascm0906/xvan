import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';

class ApprovalRequestScreen extends StatefulWidget {
  const ApprovalRequestScreen({super.key});

  @override
  State<ApprovalRequestScreen> createState() => _ApprovalRequestScreenState();
}

class _ApprovalRequestScreenState extends State<ApprovalRequestScreen> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  final _odoo = OdooService();

  List<Map<String, dynamic>> _categories = [];
  Map<String, dynamic>? _selectedCategory;
  bool _loading = false;
  File? _selectedFile;

  @override
  void initState() {
    super.initState();
    _initAsync();
  }

  Future<void> _initAsync() async {
    await _odoo.login_and_get_session();
    await _loadCategories();
  }

  Future<void> _loadCategories() async {
    final response = await _odoo.client.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {'Content-Type': 'application/json', 'X-API-KEY': AppGlobals.apiKey},
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "model": "approval.category",
          "fields": ["id", "name", "has_amount", "has_period", "has_quantity", "has_product"],
          "sudo": 1,
          "limit": 100,
          "lang": AppGlobals.getLocalePrefix(context)
        }
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body)["result"];
      setState(() {
        _categories = List<Map<String, dynamic>>.from(data["response"]);
      });
      _showCategorySelector();
    }
  }

  Future<void> _showCategorySelector() async {
    final selected = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SelectCategoryScreen(categories: _categories),
      ),
    );

    if (selected != null) {
      setState(() => _selectedCategory = selected);
    } else {
      Navigator.pop(context);
    }
  }

  String _buildLabel(String baseLabel, String flagValue) {
    return flagValue == 'required' ? '$baseLabel *' : baseLabel;
  }

  Future<void> _submitApproval() async {
    setState(() => _loading = true);
    try {
      if (_odoo.sessionId == null) await _odoo.login_and_get_session();
      final data = {
        "name": _nameController.text,
        "category_id": _selectedCategory?['id'],
        "amount": double.tryParse(_amountController.text) ?? 0.0,
        "reason": _reasonController.text,
        "request_owner_id": 1,
      };

      final response = await _odoo.client.post(
        Uri.parse("${_odoo.odooUrl}web/dataset/call_kw/approval.request/create"),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': 'session_id=${_odoo.sessionId}',
        },
        body: jsonEncode({
          "jsonrpc": "2.0",
          "method": "call",
          "params": {"model": "approval.request", "method": "create", "args": [data], "kwargs": {}}
        }),
      );

      final result = jsonDecode(response.body);
      final newId = result['result'];

      if (_selectedFile != null && newId != null) {
        final bytes = await _selectedFile!.readAsBytes();
        await _odoo.uploadImageAnyModelAttachment(
          newId,
          _selectedFile!.path.split('/').last,
          bytes,
          "approval.request",
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('approval_created_successfully')), backgroundColor: AppGlobals.accentColor),
      );

      _nameController.clear();
      _amountController.clear();
      _reasonController.clear();
      setState(() {
        _selectedCategory = null;
        _selectedFile = null;
      });

      await _showCategorySelector();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("${tr('error')}: $e"),
        backgroundColor: AppGlobals.primaryColor,
      ));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result != null && result.files.single.path != null) {
      setState(() => _selectedFile = File(result.files.single.path!));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text(tr('new_approval_request'), style: const TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
        centerTitle: true,
      ),
      body: _selectedCategory == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text("${tr('selected_category')}: ${_selectedCategory!['name']}",
                style: const TextStyle(color: Colors.black, fontSize: 18)),
            const SizedBox(height: 20),

            _buildTextField(tr('subject'), _nameController),

            if (_selectedCategory?['has_amount'] != 'no')
              _buildTextField(
                _buildLabel(tr('amount'), _selectedCategory!['has_amount']),
                _amountController,
                keyboardType: TextInputType.number,
              ),

            if (_selectedCategory?['has_period'] != 'no')
              _buildTextField(
                _buildLabel(tr('period'), _selectedCategory!['has_period']),
                TextEditingController(),
              ),

            if (_selectedCategory?['has_quantity'] != 'no')
              _buildTextField(
                _buildLabel(tr('quantity'), _selectedCategory!['has_quantity']),
                TextEditingController(),
                keyboardType: TextInputType.number,
              ),

            if (_selectedCategory?['has_product'] != 'no')
              _buildTextField(
                _buildLabel(tr('product'), _selectedCategory!['has_product']),
                TextEditingController(),
              ),

            _buildTextField(tr('reason'), _reasonController, maxLines: 4),

            const SizedBox(height: 15),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: _pickFile,
                  icon: const Icon(Icons.attach_file, color: Colors.white),
                  label: Text(tr('attach_file'), style: const TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppGlobals.accentColor,
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _selectedFile != null
                        ? _selectedFile!.path.split('/').last
                        : tr('no_file_selected'),
                    style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _submitApproval,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppGlobals.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(tr('submit_request')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller,
      {TextInputType keyboardType = TextInputType.text, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: controller,
        // style: const TextStyle(color: Colors.white),
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          // border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

// --------------------------
// Fullscreen Category Selector
// --------------------------
class SelectCategoryScreen extends StatelessWidget {
  final List<Map<String, dynamic>> categories;

  const SelectCategoryScreen({super.key, required this.categories});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(tr('select_category'), style: const TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final category = categories[index];
          return ElevatedButton(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: AppGlobals.primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context, category),
            child: Text(category['name'], style: const TextStyle(fontSize: 18, color: Colors.white)),
          );
        },
      ),
    );
  }
}
