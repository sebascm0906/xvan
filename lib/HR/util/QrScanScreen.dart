import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class QrScanScreen extends StatefulWidget {
  final Function(String) onScanned;
  const QrScanScreen({required this.onScanned, super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final MobileScannerController cameraController = MobileScannerController();
  bool _isHandling = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Scan QR Code")),
      body: MobileScanner(
        controller: cameraController,
        onDetect: (BarcodeCapture result) async {
          if (_isHandling) return;
          _isHandling = true;

          final code = result.barcodes.first.rawValue;
          if (code != null) {
            await cameraController.stop(); // safely release camera
            if (mounted) {
              widget.onScanned(code);

              Navigator.pop(context);
            }
          } else {
            _isHandling = false; // allow retry
          }
        },
      ),
    );
  }
}
