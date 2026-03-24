import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:pdf/pdf.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentPDF.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/Show/Model_CustomerPayment.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateZatcaQrCode.dart';

class CustomerPaymentsList extends StatefulWidget {
  final int partnerId;
  final Map<String, dynamic> visit;

  const CustomerPaymentsList({
    required this.partnerId,
    super.key,
    required this.visit,
  });

  @override
  State<CustomerPaymentsList> createState() => _CustomerPaymentsScreenState();
}

class _CustomerPaymentsScreenState extends State<CustomerPaymentsList> {
  final String baseUrl = AppGlobals.baseUrlGetRecords18;

  late Future<List<CustomerPayment>> futurePayments;

  final PdfPageFormat _selectedFormat = PdfPageFormat.roll80;

  String get _selectedFormatLabel {
    if (_selectedFormat == PdfPageFormat.a4) return 'A4';
    if (_selectedFormat == PdfPageFormat.roll57) return '57';
    if (_selectedFormat == PdfPageFormat.roll80) return '80';
    return '';
  }

  @override
  void initState() {
    super.initState();
    futurePayments = fetchPayments();
  }

  Future<List<CustomerPayment>> fetchPayments() async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.payment",
        "domain": [
          ["partner_id.id", "=", widget.partnerId],
        ],
        "sudo": 1,
        "limit": 200,
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        'Content-Type': 'application/json',
        // 'api_key': AppGlobals.apiKey,
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final payments = data['result']['response'] as List;
      return payments.map((p) => CustomerPayment.fromJson(p)).toList();
    } else {
      throw Exception(tr("error_loading_payments"));
    }
  }

  Widget _buildStatusTag(String state) {
    Color color = state == 'draft' ? Colors.orange : Colors.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        tr(state),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(title: Text(tr('customer_payments')), centerTitle: true),
      body: FutureBuilder<List<CustomerPayment>>(
        future: futurePayments,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            final payments = snapshot.data!;
            if (payments.isEmpty) {
              return Center(child: Text(tr("no_payments_found")));
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: payments.length,
              itemBuilder: (context, index) {
                final payment = payments[index];
                return Card(
                  color: const Color(0xFFF9FAFB),
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      backgroundColor: Colors.green.withOpacity(0.1),
                      child: const Icon(
                        Icons.payments_outlined,
                        color: Colors.green,
                      ),
                    ),
                    title: Text(
                      payment.displayName.isNotEmpty
                          ? payment.displayName
                          : '${tr("payment_number")}${payment.id}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStatusTag(payment.state),
                          const SizedBox(height: 6),
                          Text(
                            '${tr("amount")}: ${payment.amount.toStringAsFixed(2)}',
                            style: const TextStyle(color: Color(0xFF6B7280)),
                          ),
                          Text(
                            '${tr("date")}: ${payment.date}',
                            style: const TextStyle(color: Color(0xFF6B7280)),
                          ),
                          Text(
                            '${tr("method")}: ${payment.paymentMethod}',
                            style: const TextStyle(color: Color(0xFF6B7280)),
                          ),
                          Text(
                            '${tr("journal")}: ${payment.journal}',
                            style: const TextStyle(color: Color(0xFF6B7280)),
                          ),
                        ],
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 18,
                    ),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder:
                            (dialogContext) => AlertDialog(
                              title: Text(
                                '${tr("payment_number")}${payment.id}',
                              ),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${tr("amount")}: ${payment.amount.toStringAsFixed(2)}',
                                  ),
                                  Text('${tr("date")}: ${payment.date}'),
                                  Text('${tr("status")}: ${payment.state}'),
                                  Text(
                                    '${tr("method")}: ${payment.paymentMethod}',
                                  ),
                                  Text('${tr("journal")}: ${payment.journal}'),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  // onPressed: () => Navigator.pop(dialogContext),
                                  // onPressed: () => Navigator.pop(dialogContext),
                                  onPressed: () {
                                    fetchAndGeneratePDF_payment(payment.id,  "print"); //print or sharePDF
                                  },
                                  child: Text(tr("print")),
                                ),


                                TextButton(
                                  // onPressed: () => Navigator.pop(dialogContext),
                                  // onPressed: () => Navigator.pop(dialogContext),
                                  onPressed: () {
                                    fetchAndGeneratePDF_payment(payment.id,  "sharePDF"); //print or sharePDF
                                  },
                                  child: Text(tr("share")),
                                ),

                                TextButton(
                                   onPressed: () => Navigator.pop(dialogContext),

                                  child: Text(tr("close")),
                                ),
                              ],
                            ),
                      );
                    },
                  ),
                );
              },
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Text("${tr("error_loading_payments")}: ${snapshot.error}"),
            );
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => CustomerPaymentScreen(
                    customer_id: widget.visit["customer_id"][0],
                    customer_name: widget.visit["customer_id"][1],
                    visit: widget.visit,
                    memo: "",
                  ),
            ),
          );
        },
        label: Text(tr("add_payment")),
        icon: const Icon(Icons.payment),
      ),
    );
  }

  // Navigator.push(
  //   context,
  //   MaterialPageRoute(
  //     builder:
  //         (context) => CustomerPaymentScreen(
  //           customer_id: 25,
  //           customer_name: "Al Maha Market",
  //           // payment: payment, // already loaded
  //         ),
  //   ),
  // );



  Future<void> fetchAndGeneratePDF_payment(
    int paymentId,
    String direction,
  ) async {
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
        // "api_key": AppGlobals.apiKey,
      },
      body: jsonEncode(fetchRequestBody),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data["result"]?["response"]?.isNotEmpty ?? false) {
        final payment = data["result"]["response"][0];


        // String x_memo =  payment["memo"] ?? "";


        File pdfFile = await generatePaymentPDF(
          paymentId: paymentId,
          pageFormat: _selectedFormat,
          customerName: widget.visit["customer_id"][1],
          //widget.customer_name,
          amount: (payment["amount"] ?? 0).toDouble(),
          journalName: payment["journal_id"]?[1] ?? tr("not_available"),
          paymentMethod:
              payment["payment_method_id"]?[1] ?? tr("not_available"),
          // memo: x_memo , //payment["memo"] ?? "",
            memo:payment["memo"],
            date:
              payment["date"] ??
              DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now()),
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
