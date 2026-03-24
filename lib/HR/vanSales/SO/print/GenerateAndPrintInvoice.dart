import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:xvanFieldOpt/HR/vanSales/Reports/PdfAssetsHelper.dart';
import 'package:xvanFieldOpt/HR/vanSales/Reports/PrintFontSizes.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateZatcaQrCode.dart';

Future<File> generateInvoicePdf({
  required Map<String, dynamic> order,
  required List<Map<String, dynamic>> orderLines,
  required double total,                 // excl. VAT
  required double vat,
  required String invoiceNumber,
  required String customerName,
  required String customerVatNumber,
  required String propertyPaymentTermIdName,
  required String customerPhoneNumber,
  required PdfPageFormat pageFormat,
}) async {
  final pdf = pw.Document();

  final totalWithVat =
  double.parse((total + vat).toStringAsFixed(2)); // round once
  final double totalQty = orderLines.fold<double>(
      0.0, (sum, item) => sum + ((item['quantity'] ?? 0).toDouble()));

  final arabicFont = pw.Font.ttf(await rootBundle.load("assets/fonts/Amiri-Regular.ttf"));
  final sarFont = pw.Font.ttf(await rootBundle.load("assets/fonts/sar-symbol.ttf"));

  final qrImage = await generateZatcaQrImage(
    sellerName: GlobalUser.company_name ?? '',
    vatNumber: GlobalUser.company_vat_number ?? '',
    invoiceDate: (order["invoice_date"] is String
        ? DateTime.tryParse(order["invoice_date"])
        : order["invoice_date"] is DateTime
        ? order["invoice_date"]
        : null)
        ?.toIso8601String() ??
        DateTime.now().toIso8601String(),
    totalWithVat: totalWithVat,
    vatAmount: double.parse(vat.toStringAsFixed(2)),
  );

  final Uint8List? logoImage = await PdfAssetsHelper.getCompanyLogoBytes();

  pdf.addPage(
    pw.Page(
      pageFormat: pageFormat,
      textDirection: pw.TextDirection.rtl,
      build: (_) {
        if (pageFormat == PdfPageFormat.roll80) {
          return _buildRoll80Layout(
            arabicFont,
            sarFont,
            logoImage,
            qrImage,
            order,
            orderLines,
            totalQty,
            totalWithVat,
            customerName,
            customerVatNumber,
            propertyPaymentTermIdName,
            customerPhoneNumber,
            total,
            vat,
          );
        } else if (pageFormat == PdfPageFormat.roll57) {
          return _buildRoll57Layout(
            arabicFont,
            sarFont,
            logoImage,
            qrImage,
            order,
            orderLines,
            totalQty,
            totalWithVat,
            customerName,
            customerVatNumber,
            propertyPaymentTermIdName,
            customerPhoneNumber,
            total,
            vat,
          );
        } else {
          return _buildA4Layout(
            arabicFont,
            sarFont,
            logoImage,
            qrImage,
            order,
            orderLines,
            totalQty,
            totalWithVat,
            customerName,
            customerVatNumber,
            propertyPaymentTermIdName,
            customerPhoneNumber,
            total,
            vat,
          );
        }
      },
    ),
  );

  final dir = await getTemporaryDirectory();
  final safeName =
  invoiceNumber.replaceAll(RegExp(r'[^0-9A-Za-z_\-]+'), '_');
  final file = File("${dir.path}/فاتورة_$safeName.pdf");
  await file.writeAsBytes(await pdf.save(), flush: true);
  return file;
}

pw.Widget _buildRoll80Layout(
    pw.Font arabicFont,
    pw.Font sarFont,
    Uint8List? logoImage,
    Uint8List qrImage,
    Map order,
    List orderLines,
    double totalQty,
    double totalWithVat,
    String customerName,
    String customerVatNumber,
    String propertyPaymentTermIdName,
    String customerPhoneNumber,
    double totalExclVat,
    double vat,
    ) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      if (logoImage != null && logoImage.isNotEmpty)
        pw.Align(
          alignment: pw.Alignment.center,
          child: pw.Image(pw.MemoryImage(logoImage), width: 100, height: 100),
        ),
      ..._buildInvoiceHeader(
        font: arabicFont,
        order: order,
        customerName: customerName,
        customerVatNumber: customerVatNumber,
        propertyPaymentTermIdName: propertyPaymentTermIdName,
        customerPhoneNumber: (customerPhoneNumber ?? "").replaceAll(RegExp(r'\s+'), ''),
        showPhone: true,
      ),
      pw.SizedBox(height: 6),
      pw.Container(height: 0.5, color: PdfColors.grey600),
      pw.SizedBox(height: 4),

      // Lines
      pw.Table(
        columnWidths: {0: const pw.FlexColumnWidth()},
        border: pw.TableBorder.all(width: 0.5),
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  "تفاصيل المنتج",
                  style: pw.TextStyle(
                    font: arabicFont,
                    fontSize: PrintFontSizes.prnt_bodyFontSize,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          ...orderLines.map((line) {
            final q = (line["quantity"] ?? 0).toDouble();
            final p = (line["price"] ?? 0).toDouble();
            final d = (line["discount"] ?? 0).toDouble(); // percent
            final unitAfter = p * (1 - d / 100);
            final subtotal = q * unitAfter;

            return pw.TableRow(
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '${line["product_name"] ?? ""}',
                        style: pw.TextStyle(
                          font: arabicFont,
                          fontSize: PrintFontSizes.prnt_productFontSize,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text("الكمية: ${q.toStringAsFixed(q % 1 == 0 ? 0 : 2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("السعر: ${p.toStringAsFixed(2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("خصم: ${d.toStringAsFixed(d % 1 == 0 ? 0 : 2)}%",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("بعد الخصم: ${unitAfter.toStringAsFixed(2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("الإجمالي: ${subtotal.toStringAsFixed(2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ],
      ),

      pw.SizedBox(height: 6),
      pw.Container(height: 0.5, color: PdfColors.grey600),
      pw.SizedBox(height: 4),

      // Totals
      _totalsBox(
        arabicFont: arabicFont,
        sarFont: sarFont,
        totalQty: totalQty,
        totalExclVat: totalExclVat,
        vat: vat,
        totalIncl: totalWithVat,
      ),

      pw.SizedBox(height: 20),
      pw.Center(child: pw.Image(pw.MemoryImage(qrImage), width: 100, height: 100)),
      pw.SizedBox(height: 10),
      footer(arabicFont, PrintFontSizes.prnt_currencySymbolFontSize),
    ],
  );
}

pw.Widget _buildA4Layout(
    pw.Font arabicFont,
    pw.Font sarFont,
    Uint8List? logoImage,
    Uint8List qrImage,
    Map order,
    List orderLines,
    double totalQty,
    double totalWithVat,
    String customerName,
    String customerVatNumber,
    String propertyPaymentTermIdName,
    String customerPhoneNumber,
    double totalExclVat,
    double vat,
    ) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(12),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (logoImage != null && logoImage.isNotEmpty)
          pw.Center(child: pw.Image(pw.MemoryImage(logoImage), width: 120)),
        pw.SizedBox(height: 16),
        pw.Text("فاتورة ضريبية",
            style: pw.TextStyle(
              font: arabicFont,
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            )),
        ..._buildInvoiceHeader(
          font: arabicFont,
          order: order,
          customerName: customerName,
          customerVatNumber: customerVatNumber,
          propertyPaymentTermIdName: propertyPaymentTermIdName,
          customerPhoneNumber:  (customerPhoneNumber ?? "").replaceAll(RegExp(r'\s+'), ''),//customerPhoneNumber,
          showPhone: true,
        ),
        pw.SizedBox(height: 16),

        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(2.8), // product
            1: pw.FlexColumnWidth(1.2), // qty
            2: pw.FlexColumnWidth(1.3), // price
            3: pw.FlexColumnWidth(1.3), // disc%
            4: pw.FlexColumnWidth(1.6), // unit after
            5: pw.FlexColumnWidth(1.6), // subtotal
          },
          border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColors.grey300),
              children: [
                _th("المنتج", arabicFont),
                _th("كمية", arabicFont),
                _th("السعر", arabicFont),
                _th("خصم %", arabicFont),
                _th("بعد الخصم", arabicFont),
                _th("الإجمالي", arabicFont),
              ],
            ),
            ...orderLines.map((line) {
              final q = (line["quantity"] ?? 0).toDouble();
              final p = (line["price"] ?? 0).toDouble();
              final d = (line["discount"] ?? 0).toDouble();
              final unitAfter = p * (1 - d / 100);
              final subtotal = q * unitAfter;

              return pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('${line["product_name"] ?? ""}',
                            style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                        if (line["product_code"] != null)
                          pw.Text(
                            "[${line["product_code"]}]",
                            style: pw.TextStyle(
                              font: arabicFont,
                              fontSize: 9,
                              color: PdfColors.grey700,
                            ),
                          ),
                        if (line["product_name_ar"] != null)
                          pw.Text('${line["product_name_ar"]}',
                              style: pw.TextStyle(font: arabicFont, fontSize: 10)),
                      ],
                    ),
                  ),
                  _td(q.toStringAsFixed(q % 1 == 0 ? 0 : 2), arabicFont),
                  _td(p.toStringAsFixed(2), arabicFont),
                  _td("${d.toStringAsFixed(d % 1 == 0 ? 0 : 2)}%", arabicFont),
                  _td(unitAfter.toStringAsFixed(2), arabicFont),
                  _td(subtotal.toStringAsFixed(2), arabicFont),
                ],
              );
            }),
          ],
        ),

        pw.SizedBox(height: 12),
        _totalsRow(
          arabicFont: arabicFont,
          totalQty: totalQty,
          totalExclVat: totalExclVat,
          vat: vat,
          totalIncl: totalWithVat,
        ),

        pw.SizedBox(height: 20),
        pw.Center(child: pw.Image(pw.MemoryImage(qrImage), width: 100, height: 100)),
        pw.SizedBox(height: 10),
        footer(arabicFont, PrintFontSizes.prnt_currencySymbolFontSize),
      ],
    ),
  );
}

pw.Widget _buildRoll57Layout(
    pw.Font arabicFont,
    pw.Font sarFont,
    Uint8List? logoImage,
    Uint8List qrImage,
    Map order,
    List orderLines,
    double totalQty,
    double totalWithVat,
    String customerName,
    String customerVatNumber,
    String propertyPaymentTermIdName,
    String customerPhoneNumber,
    double totalExclVat,
    double vat,
    ) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      if (logoImage != null && logoImage.isNotEmpty)
        pw.Align(
          alignment: pw.Alignment.center,
          child: pw.Image(pw.MemoryImage(logoImage), width: 100, height: 100),
        ),
      ..._buildInvoiceHeader(
        font: arabicFont,
        order: order,
        customerName: customerName,
        customerVatNumber: customerVatNumber,
        propertyPaymentTermIdName: propertyPaymentTermIdName,
        customerPhoneNumber: (customerPhoneNumber ?? "").replaceAll(RegExp(r'\s+'), ''),
        showPhone: true,
      ),
      pw.SizedBox(height: 6),
      pw.Container(height: 0.5, color: PdfColors.grey600),
      pw.SizedBox(height: 4),

      pw.Table(
        columnWidths: {0: const pw.FlexColumnWidth()},
        border: pw.TableBorder.all(width: 0.5),
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  "تفاصيل المنتج",
                  style: pw.TextStyle(
                    font: arabicFont,
                    fontSize: PrintFontSizes.prnt_bodyFontSize,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          ...orderLines.map((line) {
            final q = (line["quantity"] ?? 0).toDouble();
            final p = (line["price"] ?? 0).toDouble();
            final d = (line["discount"] ?? 0).toDouble();
            final unitAfter = p * (1 - d / 100);
            final subtotal = q * unitAfter;

            return pw.TableRow(
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('${line["product_name"] ?? ""}',
                          style: pw.TextStyle(
                              font: arabicFont,
                              fontSize: PrintFontSizes.prnt_productFontSize)),
                      pw.SizedBox(height: 4),
                      pw.Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          pw.Text("الكمية: ${q.toStringAsFixed(q % 1 == 0 ? 0 : 2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("السعر: ${p.toStringAsFixed(2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("خصم: ${d.toStringAsFixed(d % 1 == 0 ? 0 : 2)}%",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("بعد الخصم: ${unitAfter.toStringAsFixed(2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                          pw.Text("الإجمالي: ${subtotal.toStringAsFixed(2)}",
                              style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_smallFontSize)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ],
      ),

      pw.SizedBox(height: 6),
      pw.Container(height: 0.5, color: PdfColors.grey600),
      pw.SizedBox(height: 4),

      _totalsBox(
        arabicFont: arabicFont,
        sarFont: sarFont,
        totalQty: totalQty,
        totalExclVat: totalExclVat,
        vat: vat,
        totalIncl: totalWithVat,
      ),

      pw.SizedBox(height: 20),
      pw.Center(child: pw.Image(pw.MemoryImage(qrImage), width: 100, height: 100)),
      pw.SizedBox(height: 10),
      footer(arabicFont, PrintFontSizes.prnt_bodyFontSize),
    ],
  );
}

List<pw.Widget> _buildInvoiceHeader({
  required pw.Font font,
  required Map order,
  required String customerName,
  required String customerVatNumber,
  required String propertyPaymentTermIdName,
  required String customerPhoneNumber,
  bool showPhone = false,
}) {
  final header = <pw.Widget>[];
  final companyName = GlobalUser.company_name ?? '';
  final companyVat = GlobalUser.company_vat_number ?? '';
  final companyAddr = GlobalUser.company_address ?? '';
  final employee = GlobalUser.employeeName ?? '';

  header.add(pw.Text("فاتورة ضريبية",
      style: pw.TextStyle(
          font: font,
          fontSize: PrintFontSizes.prnt_headerFontSize,
          fontWeight: pw.FontWeight.bold)));
  header.add(pw.Text("رقم الفاتورة: ${order["id"] ?? ""}",
      style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  header.add(pw.Text("بواسطة : $employee",
      style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  header.add(pw.Text("التاريخ: ${DateTime.now().toString().split(' ')[0]}",
      style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  if (companyVat.isNotEmpty) {
    header.add(pw.Text("الرقم الضريبي: $companyVat",
        style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  }
  if (companyAddr.isNotEmpty) {
    header.add(pw.Text("العنوان: $companyAddr",
        style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  }

  header.add(pw.Text("------------------------",
      style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  header.add(pw.Text("العميل: $customerName",
      style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  if (showPhone && customerPhoneNumber.isNotEmpty) {
    header.add(pw.Text("الجوال: $customerPhoneNumber",
        style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  }
  if (customerVatNumber.isNotEmpty) {
    header.add(pw.Text("رقمه الضريبي: $customerVatNumber",
        style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  }

  final ptName = (propertyPaymentTermIdName).toLowerCase();
  final isCash = ptName.contains('cash') || ptName.contains('نقد');
  final cashOrCredit = isCash ? 'نقدي' : 'آجل';

  if (propertyPaymentTermIdName.isNotEmpty) {
    header.add(pw.Text("السداد : $propertyPaymentTermIdName",
        style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
    //header.add(pw.Text("نوع الفاتورة : $cashOrCredit",
     //   style: pw.TextStyle(font: font, fontSize: PrintFontSizes.prnt_bodyFontSize)));
  }

  return header;
}

pw.Widget _totalsRow({
  required pw.Font arabicFont,
  required double totalQty,
  required double totalExclVat,
  required double vat,
  required double totalIncl,
}) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.SizedBox(height: 6),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text("إجمالي الكمية: ${totalQty.toStringAsFixed(totalQty % 1 == 0 ? 0 : 2)}",
              style: pw.TextStyle(font: arabicFont, fontSize: 12)),
          pw.Text("الإجمالي بدون ضريبة: ${totalExclVat.toStringAsFixed(2)}",
              style: pw.TextStyle(font: arabicFont, fontSize: 12)),
        ],
      ),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text("قيمة الضريبة: ${vat.toStringAsFixed(2)}",
              style: pw.TextStyle(font: arabicFont, fontSize: 12)),
          pw.Text("الإجمالي مع الضريبة: ${totalIncl.toStringAsFixed(2)}",
              style: pw.TextStyle(font: arabicFont, fontSize: 12, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    ],
  );
}

pw.Widget _totalsBox({
  required pw.Font arabicFont,
  required pw.Font sarFont,
  required double totalQty,
  required double totalExclVat,
  required double vat,
  required double totalIncl,
}) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.black, width: 0.5),
      color: PdfColors.grey200,
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text("إجمالي الكمية: ${totalQty.toStringAsFixed(totalQty % 1 == 0 ? 0 : 2)}",
                style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
            pw.Text("بدون ضريبة: ${totalExclVat.toStringAsFixed(2)}",
                style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
          ],
        ),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text("الضريبة: ${vat.toStringAsFixed(2)}",
                style: pw.TextStyle(font: arabicFont, fontSize: PrintFontSizes.prnt_bodyFontSize)),
            pw.Row(children: [
              pw.Text("الإجمالي مع الضريبة: ${totalIncl.toStringAsFixed(2)}",
                  style: pw.TextStyle(
                      font: arabicFont,
                      fontSize: PrintFontSizes.prnt_bodyFontSize,
                      fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(width: 6),
              pw.Text("", style: pw.TextStyle(font: sarFont, fontSize: PrintFontSizes.prnt_currencySymbolFontSize)),
            ]),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _th(String s, pw.Font font) => pw.Padding(
  padding: const pw.EdgeInsets.all(6),
  child: pw.Text(s,
      style: pw.TextStyle(font: font, fontSize: 12),
      textAlign: pw.TextAlign.center),
);

pw.Widget _td(String s, pw.Font font) => pw.Padding(
  padding: const pw.EdgeInsets.all(6),
  child: pw.Text(s, style: pw.TextStyle(font: font, fontSize: 10)),
);

pw.Widget footer(pw.Font arabicFont, double fontSize) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(height: 10),
      pw.Center(
        child: pw.Text("الاستلام",
            style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 2)),
      ),
      pw.SizedBox(height: 20),
      pw.Text("اسم المستلم : ",
          style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.SizedBox(height: 10),
      pw.Text("تاريخ السداد : ",
          style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.SizedBox(height: 10),
      pw.Text("طريقة السداد : ",
          style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.SizedBox(height: 10),
      pw.Text("توقيع المستلم : ",
          style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.SizedBox(height: 10),
      pw.Text("الختم \\ التوقيع : ",
          style: pw.TextStyle(font: arabicFont, fontSize: fontSize - 3)),
      pw.SizedBox(height: 30),
      pw.Center(
        child: pw.Text("شكراً لتعاملكم معنا",
            style: pw.TextStyle(font: arabicFont, fontSize: fontSize)),
      ),
    ],
  );
}
