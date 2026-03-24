import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/customers/customer_statement/CustomerStatementService.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateZatcaQrCode.dart';

class CustomerStatementScreen extends StatefulWidget {
  final int customerId;
  final String customerName;

  const CustomerStatementScreen({
    super.key,
    required this.customerId,
    required this.customerName,
  });

  @override
  State<CustomerStatementScreen> createState() => _CustomerStatementScreenState();
}

class _CustomerStatementScreenState extends State<CustomerStatementScreen> {
  late Future<List<Map<String, dynamic>>> _statementFuture;
  DateTime? _fromDate;
  DateTime? _toDate;

  List<Map<String, dynamic>> _statementData = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _fromDate = DateTime(DateTime.now().year);
    _statementFuture = _loadStatement();
  }

  Future<void> _ensureLoaded() async {
    if (_statementData.isEmpty) {
      final data = await _statementFuture;
      if (mounted) setState(() => _statementData = data);
    }
  }

  Future<List<Map<String, dynamic>>> _loadStatement() async {
    final uid = await OdooService.login_get_uid();
    if (uid == null) throw Exception("Login failed");

    List<Map<String, dynamic>> result = [];
    double openingBalance = 0.0;

    if (_fromDate != null) {
      final openBalResponse = await http.post(
        Uri.parse('${AppGlobals.baseUrl}jsonrpc'),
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
              "account.move.line",
              "search_read",
              [
                [
                  ["partner_id", "=", widget.customerId],
                  ["account_type", "in", ['asset_receivable', 'liability_payable']],
                  ["parent_state", "in", ['posted']],
                  ["date", "<", DateFormat('yyyy-MM-dd', 'en_US').format(_fromDate!)],
                ]
              ],
              {"fields": ["balance"]},
            ],
          },
          "id": 1,
        }),
      );

      if (openBalResponse.statusCode == 200) {
        final openData = jsonDecode(openBalResponse.body)['result'] as List<dynamic>;
        for (var row in openData) {
          openingBalance += (row['balance'] as num).toDouble();
        }

        result.add({
          "name": "Opening Balance",
          "date": DateFormat('yyyy-MM-dd', 'en_US').format(_fromDate!),
          "debit": 0.0,
          "credit": 0.0,
          "balance": openingBalance,
          "is_opening": true,
        });
      }
    }

    List<List<dynamic>> domain = [
      ["partner_id", "=", widget.customerId],
      ["account_type", "in", ['asset_receivable', 'liability_payable']],
      ["parent_state", "in", ['posted']],
    ];
    if (_fromDate != null) {
      domain.add(["date", ">=", DateFormat('yyyy-MM-dd', 'en_US').format(_fromDate!)]);
    }
    if (_toDate != null) {
      domain.add(["date", "<=", DateFormat('yyyy-MM-dd', 'en_US').format(_toDate!)]);
    }

    final response = await http.post(
      Uri.parse('${AppGlobals.baseUrl}jsonrpc'),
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
            "account.move.line",
            "search_read",
            [domain],
            {
              "fields": [
                "date","name","debit","credit","balance","amount_currency","currency_id",
                "move_id","partner_id","journal_id","move_name","display_type","ref",
              ],
              "order": "date,id",
            },
          ],
        },
        "id": 2,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body)['result'] as List<dynamic>;
      result.addAll(data.cast<Map<String, dynamic>>());
      _statementData = result;
      return _statementData;
    } else {
      throw Exception("Failed to load statement");
    }
  }

  final currencyFormatter = NumberFormat.currency(symbol: 'SAR', decimalDigits: 2);
  final dateFormatter = DateFormat.yMMMEd();

  String _sanitize(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

  Future<void> _handlePrint(PrintFormat fmt) async {
    setState(() => _busy = true);
    try {
      await _ensureLoaded();
      final bytes = await CustomerStatementService.generateStatementPDFBytes(
        direction: "open",
        customerName: widget.customerName,
        statementData: _statementData,
        format: fmt,
      );
      try {
        await Printing.layoutPdf(onLayout: (_) async => bytes);
      } catch (_) {
        final file = await CustomerStatementService.generateStatementPDF(
          direction: "open",
          customerName: widget.customerName,
          statementData: _statementData,
          format: fmt,
        );
        await OpenFilex.open(file.path);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleShare(PrintFormat fmt) async {
    setState(() => _busy = true);
    try {
      await _ensureLoaded();
      final bytes = await CustomerStatementService.generateStatementPDFBytes(
        direction: "share",
        customerName: widget.customerName,
        statementData: _statementData,
        format: fmt,
      );
      try {
        await Printing.sharePdf(
          bytes: bytes,
          filename: fmt == PrintFormat.a4 ? 'Customer_Statement_A4.pdf' : 'Customer_Statement_80mm.pdf',
        );
      } catch (_) {
        final file = await CustomerStatementService.generateStatementPDF(
          direction: "share",
          customerName: widget.customerName,
          statementData: _statementData,
          format: fmt,
        );
        await shareInvoiceFileWithCustomer(phoneNumber: "mobile", file: file);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Save a physical PDF file to the app documents folder (persistent), then offer to open it.
  Future<void> _handleSave(PrintFormat fmt) async {
    setState(() => _busy = true);
    try {
      await _ensureLoaded();

      final bytes = await CustomerStatementService.generateStatementPDFBytes(
        direction: "save",
        customerName: widget.customerName,
        statementData: _statementData,
        format: fmt,
      );

      final dir = await getApplicationDocumentsDirectory(); // persistent app folder
      final sanitizedName = _sanitize(widget.customerName);
      final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fname = "Statement_${sanitizedName}_${fmt == PrintFormat.a4 ? 'A4' : '80mm'}_$ts.pdf";
      final file = File("${dir.path}/$fname");
      await file.writeAsBytes(bytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Saved: $fname"),
          action: SnackBarAction(
            label: tr("open"),
            onPressed: () => OpenFilex.open(file.path),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
        centerTitle: true,
        elevation: 4,
        shadowColor: AppGlobals.primaryColor.withOpacity(0.5),
        iconTheme: const IconThemeData(color: Colors.white),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            "${widget.customerName} ${tr('statement')}",
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18),
          ),
        ),
        actions: [
          // PRINT
          PopupMenuButton<String>(
            enabled: !_busy,
            icon: const Icon(Icons.print),
            onSelected: (v) async {
              final fmt = v == 'a4' ? PrintFormat.a4 : PrintFormat.roll80;
              await _handlePrint(fmt);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'a4', child: Text('Print A4')),
              PopupMenuItem(value: 'roll', child: Text('Print 80mm')),
            ],
          ),
          // SHARE
          PopupMenuButton<String>(
            enabled: !_busy,
            icon: const Icon(Icons.share),
            onSelected: (v) async {
              final fmt = v == 'a4' ? PrintFormat.a4 : PrintFormat.roll80;
              await _handleShare(fmt);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'a4', child: Text('Share A4 PDF')),
              PopupMenuItem(value: 'roll', child: Text('Share 80mm PDF')),
            ],
          ),
          // SAVE FILE
          PopupMenuButton<String>(
            enabled: !_busy,
            icon: const Icon(Icons.download),
            onSelected: (v) async {
              final fmt = v == 'a4' ? PrintFormat.a4 : PrintFormat.roll80;
              await _handleSave(fmt);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'a4', child: Text('Save A4 PDF')),
              PopupMenuItem(value: 'roll', child: Text('Save 80mm PDF')),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _statementFuture = _loadStatement());
          await _ensureLoaded();
        },
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _statementFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && _statementData.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text("${tr('error')}: ${snapshot.error}"));
            }

            final data = _statementData.isNotEmpty ? _statementData : (snapshot.data ?? []);
            double finalBalance = data.fold(0.0, (sum, row) => sum + (row['balance'] as num).toDouble());
            double runningBalance = 0;

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
              itemCount: data.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr("from"), style: const TextStyle(fontWeight: FontWeight.w500)),
                              TextButton.icon(
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _fromDate ?? DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime.now(),
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _fromDate = picked);
                                  }
                                },
                                icon: const Icon(Icons.date_range),
                                label: Text(_fromDate != null
                                    ? DateFormat('yyyy-MM-dd', 'en_US').format(_fromDate!)
                                    : tr("select")),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr("to"), style: const TextStyle(fontWeight: FontWeight.w500)),
                              TextButton.icon(
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _toDate ?? DateTime.now(),
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime.now(),
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _toDate = picked);
                                  }
                                },
                                icon: const Icon(Icons.date_range),
                                label: Text(_toDate != null
                                    ? DateFormat('yyyy-MM-dd', 'en_US').format(_toDate!)
                                    : tr("select")),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            setState(() => _statementFuture = _loadStatement());
                            await _ensureLoaded();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppGlobals.primaryColor.shade700,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(tr("filter"), style: const TextStyle(color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (index == 1) {
                  return Card(
                    elevation: 6,
                    margin: const EdgeInsets.only(bottom: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    color: finalBalance >= 0 ? Colors.green.shade50 : Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(tr("final_balance"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 8),
                          Text(
                            currencyFormatter.format(finalBalance),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: finalBalance >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final row = data[index - 2];
                final isOpening = row['is_opening'] == true;

                if (isOpening) {
                  runningBalance = (row['balance'] as num).toDouble();
                  return Card(
                    elevation: 0,
                    color: Colors.blue.shade50,
                    margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(tr("opening_balance"), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text(
                            currencyFormatter.format(runningBalance),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: runningBalance >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                runningBalance += (row['balance'] as num).toDouble();
                final debit = (row['debit'] as num).toDouble();
                final credit = (row['credit'] as num).toDouble();

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Expanded(
                            child: Text(
                              (row['name'] == null || row['name'] == false) ? tr("no_description") : row['name'].toString(),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            dateFormatter.format(DateTime.parse(row['date'])),
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (row['journal_id'] != null)
                              Text("${tr('journal')}: ${(row['journal_id'][1] as String).replaceAll(row['name'].toString(), '') }", style: const TextStyle(fontSize: 12)),
                            if (row['move_name'] != null)
                              Text("${tr('move')}: ${row['move_name']}", style: const TextStyle(fontSize: 12)),
                            if (row['display_type'] != null)
                              Text("${tr('type')}: ${row['display_type']}", style: const TextStyle(fontSize: 12)),
                            if (row['ref'] != null && row['ref'].toString().trim().isNotEmpty)
                              Text("${tr('ref')}: ${row['ref']}", style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text("${tr('debit')}:", style: TextStyle(color: Colors.red.shade700)),
                          Text(currencyFormatter.format(debit), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 4),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text("${tr('credit')}:", style: TextStyle(color: Colors.green.shade700)),
                          Text(currencyFormatter.format(credit), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 8),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text(tr("running_balance"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                          Text(
                            currencyFormatter.format(runningBalance),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: runningBalance >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
