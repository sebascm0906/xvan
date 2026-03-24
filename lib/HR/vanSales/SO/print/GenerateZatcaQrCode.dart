
import 'dart:io';
import 'dart:typed_data';

import 'dart:ui' as ui;
import 'dart:convert';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// Generate QR image for ZATCA invoice (PNG format)
Future<Uint8List> generateZatcaQrImage({
  required String sellerName,
  required String vatNumber,
  required String invoiceDate,
  required double totalWithVat,
  required double vatAmount,
}) async
{
  List<int> encodeTLV(int tag, String value) {
    final bytes = utf8.encode(value);
    return [tag, bytes.length, ...bytes];
  }

  final tlvBytes = <int>[
    ...encodeTLV(1, sellerName),
    ...encodeTLV(2, vatNumber),
    ...encodeTLV(3, invoiceDate),
    ...encodeTLV(4, totalWithVat.toStringAsFixed(2)),
    ...encodeTLV(5, vatAmount.toStringAsFixed(2)),
  ];

  final base64Qr = base64.encode(tlvBytes);

  final qrPainter = QrPainter(
    data: base64Qr,
    version: QrVersions.auto,
    gapless: true,
    color: const ui.Color(0xFF000000),
    emptyColor: const ui.Color(0xFFFFFFFF),
  );

  final picData = await qrPainter.toImageData(200, format: ui.ImageByteFormat.png);
  return picData!.buffer.asUint8List();
}




Future<void> shareInvoiceFileWithCustomer({
  required String phoneNumber, // not directly used here
  required File file,
}) async {
  await Share.shareXFiles(
    [XFile(file.path)],
    text: 'فاتورتك من شركتنا. شكراً لتعاملك معنا.',
  );
}