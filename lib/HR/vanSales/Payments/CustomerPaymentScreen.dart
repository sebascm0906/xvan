import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:easy_localization/easy_localization.dart';
import 'package:open_filex/open_filex.dart';
import 'package:pdf/pdf.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/ApiHelper_callModelFunction.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentPDF.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/payment_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateZatcaQrCode.dart';

class CustomerPaymentScreen extends StatefulWidget {
  final int customer_id;
  final String customer_name;
  final String memo;
  final Map<String, dynamic>? visit;
  final double? amount;

  // NEW: toggle + SO id to use the new settlement controller
  final int? saleOrderId;
  final bool useSoPayController;

  const CustomerPaymentScreen({
    super.key,
    required this.customer_id,
    required this.customer_name,
    required this.memo,
    this.visit,
    this.amount,
    this.saleOrderId,
    this.useSoPayController = false,
  });

  @override
  _CustomerPaymentScreenState createState() => _CustomerPaymentScreenState();
}

class _CustomerPaymentScreenState extends State<CustomerPaymentScreen> {
  int? lastSavedPaymentId;
  bool isLoading = false;
  bool isFetchingJournals = true;
  bool _shouldReturnSuccess = false; // <-- result for parent refresh

  final TextEditingController amountController = TextEditingController();
  final TextEditingController memoController = TextEditingController(text: '');

  List<Map<String, dynamic>> journals = [];
  int? selectedJournalId;

  final List<String> paymentMethods = ['Batch Deposit', 'Wire Transfer'];
  String selectedPaymentMethod = 'Batch Deposit';

  PdfPageFormat _selectedFormat = PdfPageFormat.roll80;

  String get _selectedFormatLabel {
    if (_selectedFormat == PdfPageFormat.a4) return 'A4';
    if (_selectedFormat == PdfPageFormat.roll57) return '57';
    if (_selectedFormat == PdfPageFormat.roll80) return '80';
    return '';
  }

  @override
  void initState() {
    super.initState();
    amountController.text = (widget.amount ?? 0).toStringAsFixed(2);
    memoController.text = widget.memo;
    fetchJournals();
  }

  Future<void> fetchJournals() async {
    setState(() => isFetchingJournals = true);

    final requestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.journal",
        "fields": ["id", "name", "type"],
        "domain": [
          "|",
          ["type", "=", "bank"],
          ["type", "=", "cash"],
        ],
        "sudo": 1,
        "limit": 200,
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        "Content-Type": "application/json",
      },
      body: jsonEncode(requestBody),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data["result"]?['status'] == 200) {
        List<dynamic> journalList = data["result"]['response'];

        final sortedList = journalList
            .map((j) => {"id": j["id"], "name": j["name"], "type": j["type"]})
            .toList();

        // put default journal first
        sortedList.sort((a, b) {
          if (a['id'] == GlobalUser.default_payment_journal_id) return -1;
          if (b['id'] == GlobalUser.default_payment_journal_id) return 1;
          return 0;
        });

        // enforce: only default cash if type is cash
        sortedList.removeWhere((j) {
          final isCash = (j['type'] ?? '').toString().toLowerCase() == 'cash';
          return isCash && j['id'] != GlobalUser.default_payment_journal_id;
        });

        setState(() {
          journals = sortedList;
          selectedJournalId =
              journals.isNotEmpty ? journals[0]["id"] as int : null;
        });
      }
    }

    setState(() => isFetchingJournals = false);
  }

  Future<void> savePayment() async {
    final journalId = selectedJournalId;

    if (amountController.text.isEmpty || journalId == null) {
      _showMessage(tr("fill_required_fields"), Colors.red);
      return;
    }

    setState(() => isLoading = true);

    final visitId = widget.visit?["visit_plan_id"]?[0];
    final visitLineId = widget.visit?["id"];
    final double amountVal =
        double.tryParse(amountController.text) ?? 0.0;

    // NEW: toggle path to call /api/sale/pay when requested and we have SO id
    if (widget.useSoPayController && widget.saleOrderId != null) {
      try {
        final payload =
        {
          "jsonrpc" : "2.0",
          "params" :  {
            "sale_order_id": widget.saleOrderId,
            "journal_id": journalId,
            "amount": amountVal,
            "payment_date":
            DateTime.now().toIso8601String().split('T').first,
            "communication": memoController.text.isEmpty
                ? "Auto Payment"
                : memoController.text,
            // optional extras, backend can ignore if not used
            "visit_plan_id": visitId,
            "visit_line_id": visitLineId,
          }
        }



        ;

        // final resp = await http.post(
        //   Uri.parse("${AppGlobals.baseUrl}api/sale/pay"),
        //   headers: {
        //     'Content-Type': 'application/json',
        //     'Accept': 'application/json',
        //     // 'api_key': AppGlobals.apiKey,
        //     // 'Authorization': 'Bearer ${AppGlobals.apiKey}',
        //   },
        //   body: jsonEncode(payload),
        // );

        final resp = await http.post(
          Uri.parse("${AppGlobals.baseUrl}api/sale/pay"),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',

            // EITHER: API key (if your controller accepts it)
            if (AppGlobals.apiKey.isNotEmpty)
              'api_key': AppGlobals.apiKey,              // simple custom header

            // // OR: Odoo session cookie (if user is logged in on this device)
            // if (GlobalUser.sessionId != null && GlobalUser.sessionId!.isNotEmpty)
            //   'Cookie': 'session_id=${GlobalUser.sessionId}',

            // OPTIONAL alternative if you prefer:
            // 'Authorization': 'Bearer ${AppGlobals.apiKey}',
          },
          body: jsonEncode(payload),
        );


        if (resp.statusCode == 200) {
          final body = jsonDecode(resp.body);
          if (body["result"]["ok"] == true) {
            setState(() {
              lastSavedPaymentId = null; // created inside controller
              _shouldReturnSuccess = true;
            });
            _showMessage(tr("payment_saved"), Colors.green);
          } else {
            _showMessage(
                body["result"]["error"]?? tr("failed_to_save_payment"),
                Colors.red);
          }
        } else {
          _showMessage("API ${resp.statusCode}: ${resp.body}", Colors.red);
        }
      } catch (e) {
        _showMessage("${tr('error_occurred')}: $e", Colors.red);
      }

      await ApiHelper.callModelFunction(
        model: "hr.employee",
        method: "function",
        ids: [GlobalUser.employeeId!],
        function: "action_update_customer_sales_data",
        successMessage: "emp refresh",
        errorMessage: "Cannot refresh",
      );

      setState(() => isLoading = false);
      return;
    }

    // Legacy flow (unchanged)
    final paymentId = await PaymentService.createAndValidateCustomerPayment(
      customerId: widget.customer_id,
      amount: amountVal,
      journalId: journalId,
      memo: memoController.text,
      visitId: visitId,
      visitLineId: visitLineId,
      employeeId: GlobalUser.employeeId!,
    );

    if (paymentId != null) {
      setState(() {
        lastSavedPaymentId = paymentId;
        _shouldReturnSuccess = true; // <-- mark success so parent refreshes
      });
      _showMessage(tr("payment_saved"), Colors.green);
    } else {
      _showMessage(tr("failed_to_save_payment"), Colors.red);
    }

    await ApiHelper.callModelFunction(
      model: "hr.employee",
      method: "function",
      ids: [GlobalUser.employeeId!],
      function: "action_update_customer_sales_data",
      successMessage: "emp refresh",
      errorMessage: "Cannot refresh",
    );

    setState(() => isLoading = false);

    // If you want to close immediately after save, uncomment:
    // if (lastSavedPaymentId != null) Navigator.pop(context, true);
  }

  void _showMessage(String message, Color color) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    final String currentDate = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final bool readOnly = lastSavedPaymentId != null;

    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, _shouldReturnSuccess);
        return false;
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppGlobals.primaryColor,
          foregroundColor: Colors.white,
          centerTitle: true,
          leading: BackButton(
            onPressed: () => Navigator.pop(context, _shouldReturnSuccess),
          ),
          title: Text(
            tr("customer_payment"),
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            Row(
              children: [
                Text(
                  _selectedFormatLabel,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                PopupMenuButton<PdfPageFormat>(
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  tooltip: 'Select Paper Size',
                  onSelected: (format) => setState(() => _selectedFormat = format),
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: PdfPageFormat.roll80,
                      child: Text('Roll 80', style: TextStyle(fontSize: 12)),
                    ),
                    if (readOnly) ...const [
                      PopupMenuItem(
                        value: PdfPageFormat.a4,
                        child: Text('A4', style: TextStyle(fontSize: 12)),
                      ),
                      PopupMenuItem(
                        value: PdfPageFormat.roll57,
                        child: Text('Roll 57', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.print),
              tooltip: tr('print'),
              onPressed: readOnly && lastSavedPaymentId != null
                  ? () => fetchAndGeneratePDF_payment(lastSavedPaymentId!, "openPDFile")
                  : null,
            ),
            IconButton(
              icon: const Icon(Icons.share),
              tooltip: tr('share'),
              onPressed: readOnly && lastSavedPaymentId != null
                  ? () => fetchAndGeneratePDF_payment(lastSavedPaymentId!, "sharePDF")
                  : null,
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              widget.customer_name,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            currentDate,
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                      const Divider(),
                      _buildTextField(
                        amountController,
                        tr("amount"),
                        Icons.attach_money,
                        true,
                        readOnly,
                      ),
                      _buildTextField(
                        memoController,
                        tr("memo"),
                        Icons.note,
                        false,
                        readOnly,
                      ),
                      if (!isFetchingJournals)
                        _buildDropdown<int>(
                          tr("journal"),
                          selectedJournalId,
                          journals
                              .map(
                                (j) => DropdownMenuItem<int>(
                                  value: j["id"] as int,
                                  child: Text(j["name"]?.toString() ?? ""),
                                ),
                              )
                              .toList(),
                          (val) => setState(() => selectedJournalId = val),
                          !readOnly,
                        ),
                      // If you need payment method later:
                      // _buildDropdown<String>(
                      //   tr("payment_method"),
                      //   selectedPaymentMethod,
                      //   paymentMethods
                      //       .map(
                      //         (e) => DropdownMenuItem<String>(
                      //           value: e,
                      //           child: Text(e),
                      //         ),
                      //       )
                      //       .toList(),
                      //   (val) => setState(() {
                      //         if (val != null) selectedPaymentMethod = val;
                      //       }),
                      //   !readOnly,
                      // ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (!readOnly)
                ElevatedButton(
                  onPressed: isLoading ? null : savePayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppGlobals.primaryColor,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(tr("save_payment"), style: const TextStyle(color: Colors.white)),
                ),
            ],
          ),
        ),
        floatingActionButton: readOnly
            ? FloatingActionButton.extended(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.check),
          label: const Text('Done'),
        )
            : null,
      ),
    );
  }

  Widget _buildDropdown<T>(
      String label,
      T? value,
      List<DropdownMenuItem<T>> items,
      ValueChanged<T?> onChanged,
      bool enabled,
      ) {
    final T? effectiveValue =
        value ?? (items.isNotEmpty ? items.first.value : null);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: DropdownButtonFormField<T>(
        value: effectiveValue,
        items: items,
        onChanged: enabled ? onChanged : null,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          filled: true,
          fillColor: enabled ? Colors.grey[100] : Colors.grey[300],
        ),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String label,
      IconData icon,
      bool isNumeric,
      bool readOnly,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: controller,
        keyboardType:
        isNumeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          filled: true,
          fillColor: readOnly ? Colors.grey[200] : Colors.grey[100],
        ),
      ),
    );
  }

  Future<void> fetchAndGeneratePDF_payment(int paymentId, String direction) async {
    final fetchRequestBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.payment",
        "domain": [
          ["id", "=", paymentId],
        ],
        "sudo": 1,
        "limit": 1,
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        "Content-Type": "application/json",
        "api_key": AppGlobals.apiKey,
      },
      body: jsonEncode(fetchRequestBody),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data["result"]?["response"]?.isNotEmpty ?? false) {
        final payment = data["result"]["response"][0];

        final File pdfFile = await generatePaymentPDF(
          paymentId: paymentId,
          pageFormat: _selectedFormat,
          customerName: widget.customer_name,
          amount: (payment["amount"] ?? 0).toDouble(),
          journalName: payment["journal_id"]?[1] ?? tr("not_available"),
          paymentMethod: payment["payment_method_id"]?[1] ?? tr("not_available"),
          memo: payment["memo"] ?? "",
          date: payment["date"] ?? DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now()),
        );

        if (direction == "sharePDF") {
          await shareInvoiceFileWithCustomer(
            phoneNumber: "mobile",
            file: pdfFile,
          );
        } else {
          await OpenFilex.open(pdfFile.path);
        }
      }
    }
  }
}
