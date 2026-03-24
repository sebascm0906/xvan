// lib/HR/vanSales/Returns/ReturnDetailsScreen.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

const _bg = Color(0xFFF3F4F6);
const _card = Color(0xFFF9FAFB);
const _primary = AppGlobals.primaryColor;

int _i(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  if (v is bool) return v ? 1 : 0;
  return 0;
}
double _d(dynamic v) {
  if (v == null) return 0.0;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? 0.0;
  return 0.0;
}
String _s(dynamic v) => (v == null || v == false) ? '' : v.toString();
String? _m2oName(dynamic v) => (v is List && v.length >= 2) ? v[1]?.toString() : null;

class ReturnHeader {
  final int id;
  final String name, partnerName, date, currency, state, paymentState, origin;
  final double amountTotal;
  const ReturnHeader({
    required this.id,
    required this.name,
    required this.partnerName,
    required this.date,
    required this.amountTotal,
    required this.currency,
    required this.state,
    required this.paymentState,
    required this.origin,
  });
}

class _MoveLineLite {
  final int id;
  final String? accountName;
  final String name;
  final String date;
  final double debit;
  final double credit;
  final double balance;
  final String? partnerName;
  final String? journalName;
  final String? moveName;

  const _MoveLineLite({
    required this.id,
    required this.accountName,
    required this.name,
    required this.date,
    required this.debit,
    required this.credit,
    required this.balance,
    required this.partnerName,
    required this.journalName,
    required this.moveName,
  });
}

class ReturnDetailsScreen extends StatefulWidget {
  final int moveId;
  final ReturnHeader header;
  const ReturnDetailsScreen({super.key, required this.moveId, required this.header});

  @override
  State<ReturnDetailsScreen> createState() => _ReturnDetailsScreenState();
}

class _ReturnDetailsScreenState extends State<ReturnDetailsScreen> {
  late Future<List<_MoveLineLite>> _future;
  List<_MoveLineLite> _cached = const [];

  @override
  void initState() {
    super.initState();
    _future = _fetchLines().then((v) {
      _cached = v;
      return v;
    });
  }

  Future<List<_MoveLineLite>> _fetchLines() async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "account.move.line",
        "domain": [
          ["move_id.id", "=", widget.moveId]
        ],
        "domainx": [
          ["move_id.id", "=", widget.moveId]
        ],
        "fields": [
          "id","name","date","debit","credit","balance",
          "account_id","partner_id","journal_id","move_id"
        ],
        "many": [],
        "tags": [],
        "count": 0,
        "file": "url",
        "limit": 200,
        "rec_id": null,
        "lang": false,
        "app": "",
        "app_ver": "",
        "sudo": 1
      }
    };

    final res = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }

    final decoded = jsonDecode(res.body);
    final rows = (decoded['result']?['response'] as List?) ?? const [];
    return rows.whereType<Map<String, dynamic>>().map((r) {
      return _MoveLineLite(
        id: _i(r['id']),
        accountName: _m2oName(r['account_id']),
        name: _s(r['name']),
        date: _s(r['date']),
        debit: _d(r['debit']),
        credit: _d(r['credit']),
        balance: _d(r['balance']),
        partnerName: _m2oName(r['partner_id']),
        journalName: _m2oName(r['journal_id']),
        moveName: _m2oName(r['move_id']),
      );
    }).toList();
  }

  // ---------- PDF ----------
  String _fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);
  bool _isAscii(String s) => RegExp(r'^[\x00-\x7F]+$').hasMatch(s);
  pw.Widget _rtl(pw.Widget c) => pw.Directionality(textDirection: pw.TextDirection.rtl, child: c);
  pw.Widget _ltr(pw.Widget c) => pw.Directionality(textDirection: pw.TextDirection.ltr, child: c);
  String _ucIfAscii(String s) => _isAscii(s) ? s.toUpperCase() : s;

  pw.Widget _returnsTable(List<_MoveLineLite> lines) {
    pw.Widget th(String t, {bool rtl = true}) => pw.Container(
      padding: const pw.EdgeInsets.all(6),
      color: PdfColors.grey200,
      child: _rtl(pw.Text(t, textAlign: rtl ? pw.TextAlign.right : pw.TextAlign.left)),
    );

    pw.Widget td(pw.Widget w) => pw.Container(padding: const pw.EdgeInsets.all(6), child: w);

    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          th(tr('account'), rtl: true),
          th(tr('label'), rtl: true),
          th(tr('date'), rtl: false),
          th(tr('debit'), rtl: false),
          th(tr('credit'), rtl: false),
          th(tr('balance'), rtl: false),
        ],
      ),
    ];

    for (final x in lines) {
      rows.add(
        pw.TableRow(
          decoration: rows.length.isOdd
              ? const pw.BoxDecoration(color: PdfColors.grey100)
              : const pw.BoxDecoration(color: PdfColors.white),
          children: [
            td(_rtl(pw.Text(x.accountName ?? '', textAlign: pw.TextAlign.right))),
            td(_rtl(pw.Text(x.name, textAlign: pw.TextAlign.right))),
            td(_ltr(pw.Text(x.date, textAlign: pw.TextAlign.left))),
            td(_ltr(pw.Text(_fmt(x.debit), textAlign: pw.TextAlign.right))),
            td(_ltr(pw.Text(_fmt(x.credit), textAlign: pw.TextAlign.right))),
            td(_ltr(pw.Text(_fmt(x.balance), textAlign: pw.TextAlign.right))),
          ],
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(2),
        1: pw.FlexColumnWidth(3),
        2: pw.FlexColumnWidth(1.5),
        3: pw.FlexColumnWidth(1.2),
        4: pw.FlexColumnWidth(1.2),
        5: pw.FlexColumnWidth(1.2),
      },
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: rows,
    );
  }

  Future<Uint8List> _buildPdf(ReturnHeader h, List<_MoveLineLite> lines) async {
    final baseAr = await PdfGoogleFonts.notoNaskhArabicRegular();
    final boldAr = await PdfGoogleFonts.notoNaskhArabicBold();
    final baseLat = await PdfGoogleFonts.robotoRegular();
    final boldLat = await PdfGoogleFonts.robotoBold();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: baseAr, bold: boldAr).copyWith(
        defaultTextStyle: pw.TextStyle(fontFallback: [baseLat, boldLat]),
      ),
    );

    // HEADER (RTL)
    final header = pw.Directionality(
      textDirection: pw.TextDirection.rtl,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(tr("credit_note"),
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.Text(h.name, style: const pw.TextStyle(fontSize: 14)),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                decoration: pw.BoxDecoration(
                    color: PdfColors.blue100, borderRadius: pw.BorderRadius.circular(4)),
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: pw.Text(_ucIfAscii(h.state),
                    style: pw.TextStyle(color: PdfColors.blue800, fontSize: 10)),
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                decoration: pw.BoxDecoration(
                    color: PdfColors.orange100, borderRadius: pw.BorderRadius.circular(4)),
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: pw.Text(_ucIfAscii(h.paymentState),
                    style: pw.TextStyle(color: PdfColors.orange800, fontSize: 10)),
              ),
            ],
          ),
        ],
      ),
    );

    // INFO BLOCK (RTL) — your updated style (kvAr commented out)
    final infoBlock = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Text("${tr('customer')} : ${h.partnerName}"),
        ),
        // _kvAr(tr('customer'), h.partnerName),

        if (h.origin.isNotEmpty)
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Text("${tr('origin')} : ${h.origin}"),
          ),
        // _kvAr(tr('origin'), h.origin),

        if (h.date.isNotEmpty)
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Text("${tr('date')} : ${h.date}"),
          ),
        // _kvAr(tr('date'), h.date, valueIsLtr: true),

        pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Text("${tr('amount')} : ${_fmt(h.amountTotal)} "), //${h.currency}
        ),
        // _kvAr(tr('amount'), '${_fmt(h.amountTotal)} ', valueIsLtr: true),
        // _kvAr(tr('amount'), '${_fmt(h.amountTotal)} ${h.currency}', valueIsLtr: true),
      ],
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => [
          header,
          pw.SizedBox(height: 8),
          pw.Divider(),
          pw.SizedBox(height: 8),
          infoBlock,
          pw.SizedBox(height: 16),
          _returnsTable(lines),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Text(
                    '${tr("total")} : ',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),

                  pw.SizedBox(width: 6),


                  _ltr(pw.Text(
                    '${_fmt(h.amountTotal)} ',//${h.currency}
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  )),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // ---------- UI ----------
  Widget _badge(String text, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
    child: Text(
      _isAscii(text) ? text.toUpperCase() : text,
      style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12),
    ),
  );

  Color _stateColor(String s) {
    switch (s) {
      case 'draft': return Colors.orange;
      case 'posted': return Colors.blue;
      case 'cancel': return Colors.red;
      default: return Colors.grey;
    }
  }
  Color _payColor(String s) {
    switch (s) {
      case 'paid': return Colors.green;
      case 'partial': return Colors.blue;
      case 'in_payment': return Colors.indigo;
      case 'not_paid': return Colors.orange;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.header;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text('${tr("credit_note")} ${h.name}'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: tr("export_pdf"),
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () async {
              final lines = _cached.isEmpty ? await _future : _cached;
              if (!mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReturnPdfPreviewScreen(
                    fileName: 'Return_${h.id}.pdf',
                    builder: () => _buildPdf(h, lines),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<List<_MoveLineLite>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('${tr("error_with_colon")} ${snap.error}'));
          }
          final items = snap.data ?? const [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: _card,
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(h.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8, runSpacing: 6,
                        children: [
                          _badge(h.state, _stateColor(h.state)),
                          _badge(h.paymentState, _payColor(h.paymentState)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _kv('customer', h.partnerName),
                      if (h.origin.isNotEmpty) _kv('origin', h.origin),
                      if (h.date.isNotEmpty) _kv('date', h.date),
                      _kv('amount', '${_fmt(h.amountTotal)} '),//${h.currency}
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Center(child: Text(tr("no_data")))
              else
                ...items.map((x) => Card(
                  color: _card,
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x.accountName ?? tr("account"),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 8),
                        if (x.moveName?.isNotEmpty == true) _kv('move', x.moveName!),
                        if (x.journalName?.isNotEmpty == true) _kv('journal', x.journalName!),
                        if (x.partnerName?.isNotEmpty == true) _kv('customer', x.partnerName!),
                        if (x.name.isNotEmpty) _kv('label', x.name),
                        if (x.date.isNotEmpty) _kv('date', x.date),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _moneyCell('debit', x.debit)),
                            const SizedBox(width: 8),
                            Expanded(child: _moneyCell('credit', x.credit)),
                            const SizedBox(width: 8),
                            Expanded(child: _moneyCell('balance', x.balance)),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _moneyCell(String label, double v) {
    final txt = _fmt(v);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(label), style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(txt, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${tr(k)}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(child: Text(v, overflow: TextOverflow.ellipsis, maxLines: 2)),
      ],
    ),
  );
}

class ReturnPdfPreviewScreen extends StatelessWidget {
  final String fileName;
  final Future<Uint8List> Function() builder;
  const ReturnPdfPreviewScreen({super.key, required this.fileName, required this.builder});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(fileName)),
      body: PdfPreview(
        canChangePageFormat: true,
        canChangeOrientation: false,
        allowPrinting: true,
        allowSharing: true,
        initialPageFormat: PdfPageFormat.a4,
        build: (format) async => await builder(),
      ),
    );
  }
}
