


import 'dart:io';
import 'package:xvanFieldOpt/HR/vanSales/Reports/PdfAssetsHelper.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:xvanFieldOpt/HR/vanSales/Reports/PrintFontSizes.dart';

Future<File> generatePaymentPDF({
  required String customerName,
  required double amount,
  required String journalName,
  required String paymentMethod,
  required String memo,
  required String date,
  required PdfPageFormat pageFormat, required paymentId, // <-- New parameter
}) async {

  // int paymentId ;


  final pdf = pw.Document();

  final fontData = await rootBundle.load("assets/fonts/Amiri-Regular.ttf");
  final arabicFont = pw.Font.ttf(fontData);

  final fontDataSR = await rootBundle.load("assets/fonts/sar-symbol.ttf");
  final arabicFontSR = pw.Font.ttf(fontDataSR);

  final Uint8List? logoImage = await PdfAssetsHelper.getCompanyLogoBytes();

  pdf.addPage(
    pw.Page(
      pageFormat: pageFormat,
      textDirection: pw.TextDirection.rtl,
      build: (pw.Context context) {
        return pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (logoImage != null && logoImage.isNotEmpty)
                pw.Center(child: pw.Image(pw.MemoryImage(logoImage), width: 80, height: 80)),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  "سند قبض ",
                  style: pw.TextStyle(
                    font: arabicFont,
                    fontSize: PrintFontSizes.prnt_currencySymbolFontSize,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              ///new by ai
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("التاريخ: $date",
                      style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
                  pw.Text("رقم السداد: $paymentId",                      // <-- show paymentId
                      style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
                ],
              ),
              ///new by ai

              pw.SizedBox(height: 10),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("التاريخ: $date", style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
                ],
              ),


              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("اسم العميل: $customerName", style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Row(
                children: [
                  pw.Text("المبلغ: ${amount.toStringAsFixed(2)}", style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
                  pw.SizedBox(width: 4),
                  pw.Text("", style: pw.TextStyle(font: arabicFontSR, fontSize: PrintFontSizes.prnt_headerFontSize)),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Text("طريقة الدفع: $paymentMethod", style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
              pw.Text("دفتر اليومية: $journalName", style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
              pw.Text("المذكرة: $memo", style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
              pw.SizedBox(height: 12),
              pw.Divider(),
              pw.Center(
                child: pw.Text(
                  "شكراً لك على السداد!",
                  style: pw.TextStyle(
                    font: arabicFont,
                    fontSize: PrintFontSizes.prnt_headerFontSize,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  final output = await getTemporaryDirectory();
  final file = File("${output.path}/Customer_Payment_Receipt.pdf");
  await file.writeAsBytes(await pdf.save());
  return file;
}
