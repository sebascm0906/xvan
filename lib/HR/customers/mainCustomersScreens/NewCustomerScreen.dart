import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

class NewCustomerScreen extends StatefulWidget {
  const NewCustomerScreen({super.key});
  @override
  State<NewCustomerScreen> createState() => _NewCustomerScreenState();
}

class _NewCustomerScreenState extends State<NewCustomerScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameCtrl = TextEditingController();
  final arabicNameCtrl = TextEditingController(); // NEW
  final emailCtrl = TextEditingController();
  final mobileCtrl = TextEditingController();
  final vatCtrl = TextEditingController();
  final streetCtrl = TextEditingController();
  final zipCtrl = TextEditingController();
  final stateCtrl = TextEditingController();

  final nationalAddressAdditionalCtrl = TextEditingController();
  String? regionSa;

  Uint8List? vatAttachmentBytes;
  String? vatAttachmentName;

  Uint8List? ctAttachmentBytes;
  String? ctAttachmentName;

  Uint8List? nationalAddressAttachmentBytes;
  String? nationalAddressAttachmentName;

  double? latitude;
  double? longitude;
  bool isSubmitting = false;
  final ImagePicker _picker = ImagePicker();
  Uint8List? avatarBytes;

  static const saRegions = <DropdownMenuItem<String>>[
    DropdownMenuItem(value: 'riyadh', child: Text('Riyadh')),
    DropdownMenuItem(value: 'makkah', child: Text('Makkah')),
    DropdownMenuItem(value: 'madinah', child: Text('Madinah')),
    DropdownMenuItem(value: 'qassim', child: Text('Qassim')),
    DropdownMenuItem(value: 'eastern', child: Text('Eastern Province')),
    DropdownMenuItem(value: 'asir', child: Text('Asir')),
    DropdownMenuItem(value: 'tabuk', child: Text('Tabuk')),
    DropdownMenuItem(value: 'hail', child: Text('Hail')),
    DropdownMenuItem(value: 'northern_borders', child: Text('Northern Borders')),
    DropdownMenuItem(value: 'jazan', child: Text('Jazan')),
    DropdownMenuItem(value: 'najran', child: Text('Najran')),
    DropdownMenuItem(value: 'al_bahah', child: Text('Al Bahah')),
    DropdownMenuItem(value: 'al_jawf', child: Text('Al Jawf')),
  ];

  Future<void> pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => avatarBytes = bytes);
  }

  Future<void> _pickAttachment({
    required void Function(Uint8List?, String?) onPicked,
  }) async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    onPicked(bytes, file.name);
    setState(() {});
  }

  Future<Position?> getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return null;
    }
    return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  }

  Future<void> saveCustomer() async {
    if (!_formKey.currentState!.validate()) return;

    final position = await getCurrentPosition();
    if (position != null) {
      latitude = position.latitude;
      longitude = position.longitude;
    }

    final data = {
      'name': nameCtrl.text,
      'arabic_name': arabicNameCtrl.text, // NEW
      'is_company': true, // NEW (force company)
      'email': emailCtrl.text,
      'mobile': mobileCtrl.text,
      'vat': vatCtrl.text,
      'street': streetCtrl.text,
      'zip': zipCtrl.text,
      'latitude': latitude,
      'longitude': longitude,
      'employee_id': GlobalUser.employeeId,
      if (avatarBytes != null) 'image_1920': base64Encode(avatarBytes!),
      'region_sa': regionSa,
      'national_address_additional_number': nationalAddressAdditionalCtrl.text,
      if (vatAttachmentBytes != null) 'vat_attachment': base64Encode(vatAttachmentBytes!),
      if (vatAttachmentName != null) 'vat_attachment_filename': vatAttachmentName,
      if (ctAttachmentBytes != null) 'ct_attachment': base64Encode(ctAttachmentBytes!),
      if (ctAttachmentName != null) 'ct_attachment_filename': ctAttachmentName,
      if (nationalAddressAttachmentBytes != null)
        'national_address_attachment': base64Encode(nationalAddressAttachmentBytes!),
      if (nationalAddressAttachmentName != null)
        'national_address_attachment_filename': nationalAddressAttachmentName,
    };

    try {
      setState(() => isSubmitting = true);
      await OdooService().createCustomer(data);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  Widget buildInput(String label, TextEditingController ctrl, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: ctrl,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        validator: required ? (val) => val == null || val.isEmpty ? tr("required") : null : null,
      ),
    );
  }

  Widget buildAttachmentTile({
    required String title,
    required Uint8List? bytes,
    required String? filename,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        title: Text(title),
        subtitle: Text(filename ?? tr("no_file_selected")),
        trailing: Wrap(spacing: 8, children: [
          TextButton.icon(onPressed: onPick, icon: const Icon(Icons.attach_file), label: Text(tr("pick_attachment"))),
          if (bytes != null || filename != null)
            IconButton(onPressed: onClear, icon: const Icon(Icons.clear)),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    arabicNameCtrl.dispose(); // NEW
    emailCtrl.dispose();
    mobileCtrl.dispose();
    vatCtrl.dispose();
    streetCtrl.dispose();
    zipCtrl.dispose();
    stateCtrl.dispose();
    nationalAddressAdditionalCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr("new_customer"), style: const TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Center(
                child: GestureDetector(
                  onTap: pickImage,
                  child: CircleAvatar(
                    radius: 40,
                    backgroundImage: avatarBytes != null ? MemoryImage(avatarBytes!) : null,
                    child: avatarBytes == null ? const Icon(Icons.camera_alt, size: 30) : null,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              buildInput(tr("name"), nameCtrl),
              buildInput(tr("arabic_name"), arabicNameCtrl, required: false), // NEW
              buildInput(tr("email"), emailCtrl, required: false),
              buildInput(tr("mobile"), mobileCtrl),

              // VAT: exactly 15 digits
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextFormField(
                  controller: vatCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(15),
                  ],
                  decoration: InputDecoration(
                    labelText: tr("vat"),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return tr("required");
                    if (v.length != 15) return tr("vat_must_be_15_digits");
                    return null;
                  },
                ),
              ),

              buildInput(tr("street"), streetCtrl),
              buildInput(tr("zip"), zipCtrl),
              buildInput(tr("state_location"), stateCtrl, required: false),

              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: DropdownButtonFormField<String>(
                  value: regionSa,
                  items: saRegions,
                  decoration: InputDecoration(
                    labelText: tr("region_sa"),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => regionSa = v),
                ),
              ),

              buildInput(tr("national_address_additional_number"), nationalAddressAdditionalCtrl, required: false),

              buildAttachmentTile(
                title: tr("vat_attachment"),
                bytes: vatAttachmentBytes,
                filename: vatAttachmentName,
                onPick: () => _pickAttachment(
                  onPicked: (b, n) {
                    vatAttachmentBytes = b;
                    vatAttachmentName = n;
                  },
                ),
                onClear: () {
                  setState(() {
                    vatAttachmentBytes = null;
                    vatAttachmentName = null;
                  });
                },
              ),
              buildAttachmentTile(
                title: tr("ct_attachment"),
                bytes: ctAttachmentBytes,
                filename: ctAttachmentName,
                onPick: () => _pickAttachment(
                  onPicked: (b, n) {
                    ctAttachmentBytes = b;
                    ctAttachmentName = n;
                  },
                ),
                onClear: () {
                  setState(() {
                    ctAttachmentBytes = null;
                    ctAttachmentName = null;
                  });
                },
              ),
              buildAttachmentTile(
                title: tr("national_address_attachment"),
                bytes: nationalAddressAttachmentBytes,
                filename: nationalAddressAttachmentName,
                onPick: () => _pickAttachment(
                  onPicked: (b, n) {
                    nationalAddressAttachmentBytes = b;
                    nationalAddressAttachmentName = n;
                  },
                ),
                onClear: () {
                  setState(() {
                    nationalAddressAttachmentBytes = null;
                    nationalAddressAttachmentName = null;
                  });
                },
              ),

              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: AppGlobals.primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: isSubmitting ? null : saveCustomer,
                icon: const Icon(Icons.save),
                label: Text(tr("save_customer")),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
