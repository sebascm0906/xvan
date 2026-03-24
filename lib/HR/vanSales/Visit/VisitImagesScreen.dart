import 'dart:convert';
import 'dart:typed_data';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';

class VisitImagesScreen extends StatefulWidget {
  final int visitLineId;

  const VisitImagesScreen({super.key, required this.visitLineId});

  @override
  State<VisitImagesScreen> createState() => _VisitImagesScreenState();
}

class _VisitImagesScreenState extends State<VisitImagesScreen> with TickerProviderStateMixin {
  String? sessionId;
  List<Map<String, dynamic>> images = [];
  bool isLoading = true;
  final odooService = OdooService();

  @override
  void initState() {
    super.initState();
    loginAndFetchImages();
  }

  Future<void> loginAndFetchImages() async {
    odooService.initialize(
      odooUrl: AppGlobals.baseUrl,// "https://od18.tasawuq.org",
      db: AppGlobals.odooDatabase,
      login: AppGlobals.userName,
      password: AppGlobals.password,
    );
    sessionId = await odooService.login_and_get_session();
    await fetchImages();
  }

  Future<void> fetchImages() async {
    setState(() => isLoading = true);

    final url = Uri.parse('${AppGlobals.baseUrl}salesperson_visit/get_images');
    final res = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "lang": AppGlobals.getLocalePrefix(context),
        "params": {'visit_line_id': widget.visitLineId},
      }),
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      setState(() {
        images = List<Map<String, dynamic>>.from(data['result']["images"] ?? []);
        isLoading = false;
      });
    }
  }


  Future<void> uploadImage(XFile imageFile) async {
    final compressedBytes = await FlutterImageCompress.compressWithFile(
      imageFile.path,
      minWidth: 800, // Resize image width (px)
      minHeight: 800, // Resize image height (px)
      quality: 70, // 0-100 (lower = more compression)
      format: CompressFormat.jpeg,
    );

    if (compressedBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ Compression failed')));
      return;
    }

    final base64Image = base64Encode(compressedBytes);
    final filename = imageFile.name;

    final url = Uri.parse('${AppGlobals.baseUrl}salesperson_visit/upload_image');
    final res = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "lang": AppGlobals.getLocalePrefix(context),
        "params": {
          'visit_line_id': widget.visitLineId,
          'filename': filename,
          'image_base64': base64Image,
        },
      }),
    );

    if (res.statusCode == 200) {
      await fetchImages();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('✅ Image uploaded')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ Upload failed')));
    }
  }


//image from gallary
  // Future<void> pickImage() async {
  //   final picker = ImagePicker();
  //   final pickedFile = await picker.pickImage(source: ImageSource.gallery);
  //
  //   if (pickedFile != null) {
  //     await uploadImage(pickedFile);
  //   }
  // }


  Future<void> pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 60,      // Lower quality = smaller file
      maxWidth: 1024,        // Reduce resolution
      maxHeight: 1024,
      preferredCameraDevice: CameraDevice.rear,
    );

    if (pickedFile != null) {
      await uploadImage(pickedFile);
    }
  }


  void showFullImage(Uint8List imageBytes, int index) {
    showGeneralDialog(
      context: context,
      barrierLabel: "Image",
      barrierDismissible: true,
      transitionDuration: Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => Center(
        child: Hero(
          tag: 'image_$index',
          child: InteractiveViewer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(imageBytes),
            ),
          ),
        ),
      ),
      transitionBuilder: (_, anim, __, child) {
        return FadeTransition(opacity: anim, child: ScaleTransition(scale: anim, child: child));
      },
    );
  }

  Widget buildImageTile(Map<String, dynamic> imgData, int index) {
    final base64String = imgData['image_base64'];
    final bytes = base64Decode(base64String);

    return AnimatedScale(
      duration: Duration(milliseconds: 300),
      scale: 1,
      child: GestureDetector(
        onTap: () => showFullImage(bytes, index),
        child: Hero(
          tag: 'image_$index',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[200],
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
              ),
              child: Image.memory(
                bytes,
                fit: BoxFit.cover,
                height: 100,
                width: 100,
              ),
            ),
          ),
        ),
      ),
    );
  }





  Widget buildImageGrid() {
    if (isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (images.isEmpty) {
      return Center(child: Text("🚫 No images found", style: TextStyle(fontSize: 16)));
    }

    return GridView.builder(
      padding: EdgeInsets.all(12),
      itemCount: images.length,
      // gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      //   crossAxisCount: 2, // Instead of 3 — makes tiles wider
      //   mainAxisSpacing: 12,
      //   crossAxisSpacing: 12,
      //   childAspectRatio: 1, // You can try 0.9 or 1.2 depending on image shape
      // ),

      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
      ),
      itemBuilder: (_, i) => buildImageTile(images[i], i),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('Visit Images'),
        elevation: 2,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: fetchImages,
            tooltip: 'Refresh Images',
          )
        ],
      ),
      body: buildImageGrid(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: pickImage,
        label: Text("Capture"),
        icon: Icon(Icons.camera_alt),
        // backgroundColor: Colors.deepPurple,
      ),
    );
  }






  Future<bool> deleteImage(int imageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete Image'),
        content: Text('Are you sure you want to delete this image?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;

    final url = Uri.parse(AppGlobals.apiUrlCreateUpdate);
    final res = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': 'session_id=$sessionId',
      },
      body: jsonEncode({
        "jsonrpc": "2.0",
        "params": {
          "model": "salesperson.visit.image",
          "domain": [
            ["id", "=", imageId]
          ],
          "method": "delete"
        }
      }),
    );

    if (res.statusCode == 200) {
      return true;
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ Failed to delete image')));
      return false;
    }
  }


}
