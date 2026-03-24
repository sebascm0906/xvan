import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ImagePreviewScreen extends StatefulWidget {
  final String imageUrl;
  final String title;
  final String sessionId;

  const ImagePreviewScreen({
    required this.imageUrl,
    required this.title,
    required this.sessionId,
    super.key,
  });

  @override
  State<ImagePreviewScreen> createState() => _ImagePreviewScreenState();
}

class _ImagePreviewScreenState extends State<ImagePreviewScreen> {
  Uint8List? imageBytes;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadImage();
  }

  Future<void> loadImage() async {
    try {
      final response = await http.get(
        Uri.parse(widget.imageUrl),
        headers: {
          'Cookie': 'session_id=${widget.sessionId}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          imageBytes = response.bodyBytes;
          isLoading = false;
        });
      } else {
        throw Exception("Image load failed");
      }
    } catch (e) {
      print("Failed to load image: $e");
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : imageBytes == null
          ? Center(child: Text("Failed to load image"))
          : InteractiveViewer(
        child: Image.memory(imageBytes!),
      ),
    );
  }
}
