import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/SelfServices/loans/CreateEmployeeLoanRequestScreen.dart';
import 'package:xvanFieldOpt/SelfServices/loans/EmployeeLoanDetailScreen.dart';

class EmployeeLoanListScreen extends StatefulWidget {
  const EmployeeLoanListScreen({super.key});

  @override
  State<EmployeeLoanListScreen> createState() => _EmployeeLoanListScreenState();
}

class _EmployeeLoanListScreenState extends State<EmployeeLoanListScreen> {
  final OdooService _odoo = OdooService();
  List<Map<String, dynamic>> _loans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLoans();
  }

  Future<void> _loadLoans() async {
    setState(() => _loading = true);
    try {
      await _odoo.login_and_get_session();
      final uid = await OdooService.login_get_uid();

      final response = await _odoo.client.post(
        Uri.parse('${_odoo.odooUrl}jsonrpc'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "jsonrpc": "2.0",
          "method": "call",
          "params": {
            "service": "object",
            "method": "execute_kw",
            "args": [
              AppGlobals.odooDatabase,
              uid,
              AppGlobals.password,
              "employee.loan",
              "search_read",
              [
                 [            ["employee_id", "=",  GlobalUser.employeeId]]
                // [            ["employee_id", "=",  1192]]

              ],
              {
                "fields": ["name", "loan_amount", "term", "state", "start_date"],
                "limit": 100
              }
            ]
          },
          "id": 1
        }),
      );

      //["employee_id.id", "=", GlobalUser.employeeId]

      final data = jsonDecode(response.body);
      if (data["error"] != null) throw Exception(data["error"]["message"]);

      setState(() {
        _loans = List<Map<String, dynamic>>.from(data["result"]);
      });
    }
    catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ ${tr("error_fetching_loans")}: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  Widget _buildLoanItem(Map<String, dynamic> loan) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EmployeeLoanDetailScreen(loanData: loan),
            ),
          );
        },
        leading: const Icon(Icons.request_page, color: Colors.blue),
        title: Text(loan["name"]),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("${tr("amount")}: ${loan['loan_amount']}"),
            Text("${tr("term")}: ${loan['term']} ${tr("months")}"),
            Text("${tr("start")}: ${loan['start_date'] ?? '-'}"),
          ],
        ),
        trailing: Text(
          // loan['state'].toString().toUpperCase(),
         tr( loan['state'].toString()),
          style: TextStyle(
            color: AppGlobals.primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _navigateToAddLoan() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateEmployeeLoanRequestScreen()),
    );
    _loadLoans();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr("my_loan_requests")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadLoans,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _loans.length,
          itemBuilder: (context, index) => _buildLoanItem(_loans[index]),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        onPressed: _navigateToAddLoan,
        tooltip: tr("add_new_loan"),
        child: const Icon(Icons.add),
      ),
    );
  }
}
