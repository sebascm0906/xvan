import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/SelfServices/loans/EmployeeLoanService.dart';

class CreateEmployeeLoanRequestScreen extends StatefulWidget {
  const CreateEmployeeLoanRequestScreen({super.key});

  @override
  State<CreateEmployeeLoanRequestScreen> createState() => _EmployeeLoanRequestScreenState();
}

class _EmployeeLoanRequestScreenState extends State<CreateEmployeeLoanRequestScreen> {
  final _loanAmountController = TextEditingController();
  final _termController = TextEditingController();
  final _interestRateController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _startDate = DateTime.now();
  final String _paymentMethod = 'by_payslip';
  bool _isApplyInterest = false;
  String? _interestType;

  final OdooService _odoo = OdooService();
  bool _submitting = false;

  Future<void> _submitLoanRequest() async {
    setState(() => _submitting = true);
    try {
      await _odoo.login_and_get_session();

      final Map<String, dynamic> loanData = {
        "notes": _notesController.text,
        "loan_amount": double.tryParse(_loanAmountController.text) ?? 0,
        "term": int.tryParse(_termController.text) ?? 0,
        "loan_type_id": 2,
        "employee_id": GlobalUser.employeeId,
      };

      if (GlobalUser.parent_id != null) {
        loanData["manager_id"] = GlobalUser.parent_id;
      } else {
        loanData["manager_id"] = GlobalUser.employeeId;
      }

      bool created = await EmployeeLoanService.createLoanRecord(
        context: context,
        loanData: loanData,
      );

      if (created) {
        _loanAmountController.clear();
        _termController.clear();
        _notesController.clear();
        _interestRateController.clear();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ ${tr("error")}: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Text(tr("employee_loan_request")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _buildSectionHeader(tr("loan_details")),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "${tr("employee")}: ${GlobalUser.employeeName ?? ''}",
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 10),
                _buildTextField(tr("loan_amount"), _loanAmountController, TextInputType.number),
                _buildTextField(tr("term_months"), _termController, TextInputType.number),
                _buildMultilineField(tr("reason"), _notesController),
                const SizedBox(height: 20),
                _buildSectionHeader(tr("start_date")),
                Row(
                  children: [
                    const Icon(Icons.calendar_today, size: 20),
                    const SizedBox(width: 8),
                    Text(DateFormat.yMMMd().format(_startDate)),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _startDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 30)),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) setState(() => _startDate = picked);
                      },
                      child: Text(tr("select")),
                    )
                  ],
                ),
                const SizedBox(height: 20),
                _buildSectionHeader(tr("interest")),
                SwitchListTile(
                  value: _isApplyInterest,
                  onChanged: (val) => setState(() => _isApplyInterest = val),
                  title: Text(tr("apply_interest")),
                  activeColor: AppGlobals.primaryColor,
                ),
                if (_isApplyInterest) ...[
                  _buildDropdownField(
                    tr("interest_type"),
                    _interestType,
                    ['liner', 'reduce'],
                        (val) => setState(() => _interestType = val),
                  ),
                  _buildTextField(tr("interest_rate"), _interestRateController, TextInputType.number),
                ],
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _submitting ? null : _submitLoanRequest,
                    icon: const Icon(Icons.send),
                    label: Text(tr("submit_request")),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppGlobals.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, TextInputType keyboardType) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _buildMultilineField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        maxLines: 3,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _buildDropdownField(String label, String? value, List<String> items, Function(String?) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
