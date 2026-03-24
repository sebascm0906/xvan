import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:xvanFieldOpt/HR/vanSales/Reports/PdfAssetsHelper.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateZatcaQrCode.dart';



Future<void> generateFuelTransactionPdf({
  required Map<String, dynamic> transaction,
  required PdfPageFormat pageFormat,
  bool open = false,
  bool share = false,
}) async {
  final pdf = pw.Document();

  final arabicFontData = await rootBundle.load("assets/fonts/Amiri-Regular.ttf");
  final arabicFont = pw.Font.ttf(arabicFontData);

  final Uint8List? logoImage = await PdfAssetsHelper.getCompanyLogoBytes();

  final double totalWithVat = transaction["Tutar"]?.toDouble() ?? 0.0;


  final vatRate = 0.16; // 15% VAT
  final subtotal = totalWithVat / (1 + vatRate);
  final vatAmount = totalWithVat - subtotal;

  final qrImage = await generateZatcaQrImage(
    sellerName: GlobalUser.company_name,
    vatNumber: GlobalUser.company_vat_number,
    invoiceDate: DateTime.now().toIso8601String(),
    totalWithVat: totalWithVat,
    vatAmount: vatAmount,
  );






  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat(162, double.infinity, marginAll: 5), // 57mm roll
      textDirection: pw.TextDirection.rtl,
      build: (pw.Context context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (logoImage != null && logoImage.isNotEmpty)
              pw.Center(
                child: pw.Image(pw.MemoryImage(logoImage), width: 80),
              ),
            pw.SizedBox(height: 5),

            pw.Center(
              child: pw.Text(
                "فاتورة ضريبية مبسطة",
                style: pw.TextStyle(
                  font: arabicFont,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 5),

            pw.Text("رقم الفاتورة: ${transaction["ID"]}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
            pw.Text("الرقم الضريبي: ${GlobalUser.company_vat_number}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),

            pw.Text(
              "التاريخ: ${transaction["Tarih"]?.split('T').first}  الوقت: ${transaction["Saat"]?.split('T').last}",
              style: pw.TextStyle(font: arabicFont, fontSize: 10),
            ),
            pw.Divider(),

            pw.Text("المضخة: ${transaction["Pompa"]}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
            pw.Text("التانك: ${transaction["TankNo"]}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
            pw.Text("اللتر: ${transaction["Litre"]}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
            pw.Text("سعر الوحدة: ${transaction["BirimFiyat"]}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
            pw.Divider(),

            // Totals aligned neatly
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text("الإجمالي بدون ضريبة:", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                pw.Text(subtotal.toStringAsFixed(2), style: pw.TextStyle(font: arabicFont, fontSize: 10)),
              ],
            ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text("ضريبة (15%):", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                pw.Text(vatAmount.toStringAsFixed(2), style: pw.TextStyle(font: arabicFont, fontSize: 10)),
              ],
            ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text("الإجمالي:", style: pw.TextStyle(font: arabicFont, fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.Text(totalWithVat.toStringAsFixed(2), style: pw.TextStyle(font: arabicFont, fontSize: 12, fontWeight: pw.FontWeight.bold)),
              ],
            ),
            pw.Divider(),

            pw.Text("اللوحة: ${transaction["Plaka"]?.trim()}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),
            pw.Text("الموظف: ${transaction["Aciklama"]?.trim()}", style: pw.TextStyle(font: arabicFont, fontSize: 10)),

            pw.SizedBox(height: 10),
            pw.Center(
              child: pw.Image(pw.MemoryImage(qrImage), width: 80, height: 80),
            ),

            pw.SizedBox(height: 10),
            footer(arabicFont, 10),
          ],
        );
      },
    ),
  );


  final output = await getTemporaryDirectory();
  final file = File("${output.path}/fuel_tx_${transaction["ID"]}.pdf");
  await file.writeAsBytes(await pdf.save());

  if (open) {
    await Printing.layoutPdf(onLayout: (_) => pdf.save());
  }

  if (share) {
    await Share.shareXFiles([XFile(file.path)], text: 'Fuel Transaction Report');
  }
}





pw.Widget footer(pw.Font arabicFont, double fontSize) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(height: 20),
      pw.Center(
        child: pw.Text("الاستلام", style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 2)),
      ),
      pw.SizedBox(height: 10),
      pw.Text("اسم المستلم : ", style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.Text("توقيع المستلم : ", style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.Text("الختم \\ التوقيع : ", style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.SizedBox(height: 20),
      pw.Center(
        child: pw.Text("شكراً لتعاملكم معنا", style: pw.TextStyle(font: arabicFont, fontSize: fontSize)),
      ),
    ],
  );
}

