import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';

class EmployeeLoanDetailScreen extends StatefulWidget {
  final Map<String, dynamic> loanData;

  const EmployeeLoanDetailScreen({super.key, required this.loanData});

  @override
  State<EmployeeLoanDetailScreen> createState() => _EmployeeLoanDetailScreenState();
}

class _EmployeeLoanDetailScreenState extends State<EmployeeLoanDetailScreen> {
  final OdooService _odoo = OdooService();
  Map<String, dynamic>? _loanDetails;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchLoanDetails();
  }

  Future<void> _fetchLoanDetails() async {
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
              "read",
              [
                [widget.loanData["id"]],
              ],
              {
                "fields": [
                  "name",
                  "loan_amount",
                  "term",
                  "state",
                  "start_date",
                  "notes",
                  "installment_lines",
                ]
              }
            ]
          },
          "id": 1
        }),
      );

      final result = jsonDecode(response.body);
      if (result["error"] != null) throw Exception(result["error"]["message"]);

      final List<dynamic> records = result["result"];
      if (records.isNotEmpty) {
        final fullLoan = records.first;

        final instResp = await _odoo.client.post(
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
                "installment.line",
                "search_read",
                [
                  [
                    ["loan_id", "=", widget.loanData["id"]]
                  ]
                ],
                {
                  "fields": [
                    "name",
                    "date",
                    "installment_amt",
                    "total_installment",
                    "interest",
                    "amount",
                    "is_paid"
                  ],
                  "limit": 100,
                }
              ]
            },
            "id": 2
          }),
        );

        final instData = jsonDecode(instResp.body);
        if (instData["result"] != null) {
          fullLoan["installment_details"] = List<Map<String, dynamic>>.from(instData["result"]);
        }

        setState(() => _loanDetails = fullLoan);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("${tr("error_loading_loan_details")}: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  Widget _buildInfoRow(String labelKey, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("${tr(labelKey)}: ", style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _buildInstallmentList(List<Map<String, dynamic>> installments) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr("installments"), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        ...installments.map((i) => Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(i["name"] ?? tr("installment")),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("${tr("date")}: ${i["date"] ?? "-"}"),
                Text("${tr("installment_amount")}: ${i["installment_amt"]}"),
                Text("${tr("interest")}: ${i["interest"]}"),
                Text("${tr("total")}: ${i["total_installment"]}"),
              ],
            ),
            trailing: Icon(
              i["is_paid"] == true ? Icons.check_circle : Icons.radio_button_unchecked,
              color: i["is_paid"] == true ? Colors.green : Colors.grey,
            ),
          ),
        ))
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appBarTitle = widget.loanData['name'] ?? tr("loan_details");
    final shortTitle = appBarTitle.split(" ").take(3).join(" ");

    return Scaffold(
      appBar: AppBar(
        title: Text(shortTitle, style: const TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loanDetails == null
          ? Center(child: Text(tr("no_loan_data")))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow("loan_amount", _loanDetails!["loan_amount"].toString()),
            _buildInfoRow("term", "${_loanDetails!["term"]} ${tr("months")}"),
            _buildInfoRow("start_date", _loanDetails!["start_date"] ?? "-"),
            // _buildInfoRow("state", _loanDetails!["state"].toString().toUpperCase()),
            _buildInfoRow("state", tr(_loanDetails!["state"].toString())),
            _buildInfoRow("reason", _loanDetails!["notes"] ?? "-"),
            const SizedBox(height: 10),
            Builder(builder: (_) {
              final installments = List<Map<String, dynamic>>.from(_loanDetails!["installment_details"]);
              final paid = installments.where((i) => i["is_paid"] == true).fold<double>(0.0, (sum, i) => sum + (i["total_installment"] ?? 0.0));
              final total = installments.fold<double>(0.0, (sum, i) => sum + (i["total_installment"] ?? 0.0));
              final percent = total > 0 ? (paid / total) : 0.0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("${tr("paid_total")}: ${paid.toStringAsFixed(2)}"),
                  Text("${tr("unpaid_total")}: ${(total - paid).toStringAsFixed(2)}"),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: percent, color: Colors.green, backgroundColor: Colors.grey.shade300),
                  const SizedBox(height: 20),
                ],
              );
            }),
            if (_loanDetails!["installment_details"] != null)
              _buildInstallmentList(List<Map<String, dynamic>>.from(_loanDetails!["installment_details"])),
          ],
        ),
      ),
    );
  }
}
