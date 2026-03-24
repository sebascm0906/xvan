import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:xvanFieldOpt/HR/vanSales/Reports/PdfAssetsHelper.dart';

enum PrintFormat { roll80, a4 }

class CustomerStatementService {
  static Future<Uint8List> generateStatementPDFBytes({
    required String direction,
    required String customerName,
    required List<Map<String, dynamic>> statementData,
    PrintFormat format = PrintFormat.roll80,
  }) async {
    final file = await generateStatementPDF(
      direction: direction,
      customerName: customerName,
      statementData: statementData,
      format: format,
    );
    return await file.readAsBytes();
  }

  static Future<File> generateStatementPDF({
    required String direction,
    required String customerName,
    required List<Map<String, dynamic>> statementData,
    PrintFormat format = PrintFormat.roll80,
  }) async {
    final pdf = pw.Document();

    final fontData = await rootBundle.load("assets/fonts/Amiri-Regular.ttf");
    final arabicFont = pw.Font.ttf(fontData);

    // SAFE logo: null if empty
    final Uint8List? logoRaw = await PdfAssetsHelper.getCompanyLogoBytes();
    final Uint8List? logoImage = (logoRaw == null || logoRaw.isEmpty) ? null : logoRaw;

    if (format == PrintFormat.a4) {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          textDirection: pw.TextDirection.rtl,
          margin: const pw.EdgeInsets.all(24),
          header: (ctx) => _buildA4Header(logoImage, customerName, arabicFont),
          build: (ctx) => _buildA4Body(statementData, arabicFont),
          footer: (ctx) => pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'صفحة ${ctx.pageNumber} من ${ctx.pagesCount}',
              style: pw.TextStyle(font: arabicFont, fontSize: 9, color: PdfColors.grey700),
              textDirection: pw.TextDirection.rtl,
            ),
          ),
        ),
      );
    } else {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.roll80,
          textDirection: pw.TextDirection.rtl,
          margin: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          build: (pw.Context context) {
            double runningBalance = 0.0;
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                if (logoImage != null)
                  pw.Center(child: _buildLogo(logoImage, w: 60, h: 60)),
                pw.SizedBox(height: 6),
                pw.Center(
                  child: pw.Text("كشف حساب",
                      style: pw.TextStyle(font: arabicFont, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ),
                pw.Center(
                  child: pw.Text(customerName,
                      style: pw.TextStyle(font: arabicFont, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(height: 8),
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 6),
                pw.Container(
                  color: PdfColors.grey200,
                  padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(child: pw.Text("التاريخ", style: pw.TextStyle(font: arabicFont, fontSize: 10))),
                      pw.Expanded(child: pw.Text("الوصف", style: pw.TextStyle(font: arabicFont, fontSize: 10))),
                      pw.Text("مدين", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                      pw.SizedBox(width: 6),
                      pw.Text("دائن", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                      pw.SizedBox(width: 6),
                      pw.Text("الرصيد", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                    ],
                  ),
                ),
                ...statementData.map((row) {
                  final bool isOpening = row['is_opening'] == true;
                  final double debit = (row['debit'] as num?)?.toDouble() ?? 0.0;
                  final double credit = (row['credit'] as num?)?.toDouble() ?? 0.0;
                  final double balance = (row['balance'] as num?)?.toDouble() ?? 0.0;
                  final String date = (row['date'] ?? '').toString();
                  final String name = "${row['name'] ?? ''} - ${row['journal_id'] != null ? row['journal_id'][1] : ''}";
                  final String refText = "${row['move_name'] ?? ''} - ${row['ref'] ?? ''}".trim();

                  if (isOpening) {
                    runningBalance = balance;
                    return pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 6),
                      color: PdfColors.blue50,
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Expanded(
                            child: pw.Text(date,
                                style: pw.TextStyle(font: arabicFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          ),
                          pw.Expanded(
                            child: pw.Text("الرصيد الافتتاحي",
                                style: pw.TextStyle(font: arabicFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          ),
                          pw.Text("0.0", style: pw.TextStyle(font: arabicFont, fontSize: 9)),
                          pw.SizedBox(width: 6),
                          pw.Text("0.0", style: pw.TextStyle(font: arabicFont, fontSize: 9)),
                          pw.SizedBox(width: 6),
                          pw.Text(runningBalance.toStringAsFixed(2),
                              style: pw.TextStyle(font: arabicFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    );
                  } else {
                    runningBalance += balance;
                    return pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 4),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Expanded(child: pw.Text(date, style: pw.TextStyle(font: arabicFont, fontSize: 9))),
                              pw.Expanded(child: pw.Text(name, style: pw.TextStyle(font: arabicFont, fontSize: 9))),
                              pw.Text(debit.toStringAsFixed(2), style: pw.TextStyle(font: arabicFont, fontSize: 9)),
                              pw.SizedBox(width: 6),
                              pw.Text(credit.toStringAsFixed(2), style: pw.TextStyle(font: arabicFont, fontSize: 9)),
                              pw.SizedBox(width: 6),
                              pw.Text(runningBalance.toStringAsFixed(2),
                                  style: pw.TextStyle(font: arabicFont, fontSize: 9)),
                            ],
                          ),
                          if (refText.isNotEmpty)
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(top: 2),
                              child: pw.Text(refText,
                                  style: pw.TextStyle(font: arabicFont, fontSize: 8, color: PdfColors.grey600)),
                            ),
                          pw.Divider(height: 10, thickness: 0.3),
                        ],
                      ),
                    );
                  }
                }),
                pw.SizedBox(height: 8),
                _buildClosingBalance(_computeClosingBalance(statementData), arabicFont, statementData),
              ],
            );
          },
        ),
      );
    }

    final dir = await getTemporaryDirectory();
    final name = format == PrintFormat.a4 ? "Customer_Statement_A4.pdf" : "Customer_Statement_80mm.pdf";
    final file = File("${dir.path}/$name");
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  // Helpers
  static pw.Widget _buildLogo(Uint8List? logo, {double w = 64, double h = 64}) {
    if (logo == null || logo.isEmpty) return pw.SizedBox();
    return pw.Image(pw.MemoryImage(logo), width: w, height: h);
    // (No crash if bytes empty)
  }

  static pw.Widget _buildA4Header(Uint8List? logo, String customerName, pw.Font font) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('كشف حساب', style: pw.TextStyle(font: font, fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text(customerName, style: pw.TextStyle(font: font, fontSize: 12)),
              ],
            ),
            _buildLogo(logo, w: 64, h: 64),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(),
        pw.SizedBox(height: 8),
      ],
    );
  }

  static List<pw.Widget> _buildA4Body(List<Map<String, dynamic>> rows, pw.Font font) {
    double running = 0.0;

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFECECEC)),
        children: [
          _cell('التاريخ', font, bold: true),
          _cell('الوصف', font, bold: true),
          _cell('مرجع', font, bold: true),
          _cell('مدين', font, bold: true, align: pw.TextAlign.center),
          _cell('دائن', font, bold: true, align: pw.TextAlign.center),
          _cell('الرصيد', font, bold: true, align: pw.TextAlign.center),
        ],
      ),
    ];

    for (final r in rows) {
      final isOpening = r['is_opening'] == true;
      final debit = (r['debit'] as num?)?.toDouble() ?? 0.0;
      final credit = (r['credit'] as num?)?.toDouble() ?? 0.0;
      final bal = (r['balance'] as num?)?.toDouble() ?? 0.0;
      final date = (r['date'] ?? '').toString();
      final name = "${r['name'] ?? ''}";
      final jrnl = r['journal_id'] != null ? (r['journal_id'][1] as String) : '';
      final refText = "${r['move_name'] ?? ''}${(r['ref'] ?? '').toString().isNotEmpty ? ' - ${r['ref']}' : ''}";

      if (isOpening) {
        running = bal;
        tableRows.add(
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFDDEBFF)),
            children: [
              _cell(date, font, bold: true),
              _cell('الرصيد الافتتاحي', font, bold: true),
              _cell('', font),
              _cell('0.00', font, align: pw.TextAlign.center),
              _cell('0.00', font, align: pw.TextAlign.center),
              _cell(running.toStringAsFixed(2), font, bold: true, align: pw.TextAlign.center),
            ],
          ),
        );
      } else {
        running += bal;
        tableRows.add(
          pw.TableRow(
            children: [
              _cell(date, font),
              _cell("$name${jrnl.isNotEmpty ? ' - $jrnl' : ''}", font),
              _cell(refText, font),
              _cell(debit.toStringAsFixed(2), font, align: pw.TextAlign.center),
              _cell(credit.toStringAsFixed(2), font, align: pw.TextAlign.center),
              _cell(running.toStringAsFixed(2), font, align: pw.TextAlign.center),
            ],
          ),
        );
      }
    }

    final closing = _computeClosingBalance(rows);

    return [
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
        columnWidths: const {
          0: pw.FixedColumnWidth(70),
          1: pw.FlexColumnWidth(3),
          2: pw.FlexColumnWidth(2),
          3: pw.FixedColumnWidth(60),
          4: pw.FixedColumnWidth(60),
          5: pw.FixedColumnWidth(70),
        },
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: tableRows,
      ),
      pw.SizedBox(height: 12),
      _buildClosingBalance(closing, font, rows),
    ];
  }

  static pw.Widget _cell(String text, pw.Font font,
      {bool bold = false, pw.TextAlign align = pw.TextAlign.right}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      child: pw.Text(
        text,
        textAlign: align,
        textDirection: pw.TextDirection.rtl,
        style: pw.TextStyle(font: font, fontSize: 10, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal),
      ),
    );
  }

  static double _computeClosingBalance(List<Map<String, dynamic>> data) {
    double rb = 0.0;
    for (final r in data) {
      final bal = (r['balance'] as num?)?.toDouble() ?? 0.0;
      rb += bal;
    }
    return rb;
  }

  static pw.Widget _buildClosingBalance(double closingBalance, pw.Font font, List<Map<String, dynamic>> data) {
    final lastDate = data.where((e) => e['date'] != null).isNotEmpty ? data.last['date'] : '';
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColors.grey600),
        color: PdfColors.grey100,
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("الرصيد الختامي",
                  style: pw.TextStyle(font: font, fontSize: 12, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 3),
              pw.Text("حتى تاريخ: $lastDate", style: pw.TextStyle(font: font, fontSize: 10)),
            ],
          ),
          pw.Text(
            closingBalance.toStringAsFixed(2),
            style: pw.TextStyle(
              font: font,
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
              color: closingBalance >= 0 ? PdfColors.green800 : PdfColors.red800,
            ),
          ),
        ],
      ),
    );
  }
}
