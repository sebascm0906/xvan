import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';

import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/api/Customer_service.dart';
import 'package:xvanFieldOpt/HR/customers/CustomerInventory/CustInvScreen.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/CustomerChangesScreen.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/customer_fields.dart';
import 'package:xvanFieldOpt/HR/customers/customer_statement/CustomerStatementScreen.dart';
import 'package:xvanFieldOpt/HR/customers/mainCustomersScreens/showDialogGPS.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderListScreen.dart';

class CustomerDetailScreen extends StatefulWidget {
  final int? customerId;                      // optional: fetch by id
  final Map<String, dynamic>? customer;       // optional: pass ready map

  const CustomerDetailScreen({
    super.key,
    this.customerId,
    this.customer,
  });

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {

  Uint8List? _newAvatarBytes;

  static const double _imgMaxW = 1600; // px
  static const double _imgMaxH = 1600; // px
  static const int _imgQuality = 70;   // 1..100

  // Data
  Map<String, dynamic>? _fetchedCustomer;
  Map<String, dynamic> get cust => _fetchedCustomer ?? widget.customer ?? <String, dynamic>{};
  // State
  bool isLoading = true;
  bool editMode = false;
  final _formKey = GlobalKey<FormState>();

  // Caches & tools
  final Map<String, Uint8List> _imageCache = {};
  final ImagePicker _picker = ImagePicker();

  // Helpers
  String asString(dynamic v) => (v == null || v == false) ? '' : (v is String ? v : v.toString());
  String? asNullableString(dynamic v) =>
      (v == null || v == false) ? null : (v is String && v.isNotEmpty ? v : null);

  // Controllers
  final nationalAddressAdditionalCtrl = TextEditingController();
  final vatCtrl = TextEditingController();

  String? regionSa;

  final streetCtrl = TextEditingController();
  final districtCtrl = TextEditingController();
  final zipCtrl = TextEditingController();
  final buildingNumberCtrl = TextEditingController();

  final commercialNameCtrl = TextEditingController();
  final ownerNameCtrl = TextEditingController();
  final ownerMobileCtrl = TextEditingController();

  // Base64 attachments from API (single-record fields)
  Uint8List? vatAttachmentBytes;   String? vatAttachmentName;
  Uint8List? ctAttachmentBytes;    String? ctAttachmentName;
  Uint8List? naAttachmentBytes;    String? naAttachmentName;
  Uint8List? municipalAttachmentBytes; String? municipalAttachmentName;
  Uint8List? ownerIdAttachmentBytes;   String? ownerIdAttachmentName;

  // Loaded attachments list (via OdooService URLs, if you still want gallery)
  List<Map<String, dynamic>> attachments = [];

  // KYC
  String kycMissingFields = '';
  String kycMissingFields_ar = '';

  static const saRegions = <DropdownMenuItem<String>>[
    DropdownMenuItem(value: 'aguascalientes', child: Text('Aguascalientes')),
    DropdownMenuItem(value: 'baja_california', child: Text('Baja California')),
    DropdownMenuItem(value: 'baja_california_sur', child: Text('Baja California Sur')),
    DropdownMenuItem(value: 'campeche', child: Text('Campeche')),
    DropdownMenuItem(value: 'coahuila', child: Text('Coahuila')),
    DropdownMenuItem(value: 'colima', child: Text('Colima')),
    DropdownMenuItem(value: 'chiapas', child: Text('Chiapas')),
    DropdownMenuItem(value: 'chihuahua', child: Text('Chihuahua')),
    DropdownMenuItem(value: 'ciudad_de_mexico', child: Text('Ciudad de México')),
    DropdownMenuItem(value: 'durango', child: Text('Durango')),
    DropdownMenuItem(value: 'guanajuato', child: Text('Guanajuato')),
    DropdownMenuItem(value: 'guerrero', child: Text('Guerrero')),
    DropdownMenuItem(value: 'hidalgo', child: Text('Hidalgo')),
    DropdownMenuItem(value: 'jalisco', child: Text('Jalisco')),
    DropdownMenuItem(value: 'mexico', child: Text('México')),
    DropdownMenuItem(value: 'michoacan', child: Text('Michoacán')),
    DropdownMenuItem(value: 'morelos', child: Text('Morelos')),
    DropdownMenuItem(value: 'nayarit', child: Text('Nayarit')),
    DropdownMenuItem(value: 'nuevo_leon', child: Text('Nuevo León')),
    DropdownMenuItem(value: 'oaxaca', child: Text('Oaxaca')),
    DropdownMenuItem(value: 'puebla', child: Text('Puebla')),
    DropdownMenuItem(value: 'queretaro', child: Text('Querétaro')),
    DropdownMenuItem(value: 'quintana_roo', child: Text('Quintana Roo')),
    DropdownMenuItem(value: 'san_luis_potosi', child: Text('San Luis Potosí')),
    DropdownMenuItem(value: 'sinaloa', child: Text('Sinaloa')),
    DropdownMenuItem(value: 'sonora', child: Text('Sonora')),
    DropdownMenuItem(value: 'tabasco', child: Text('Tabasco')),
    DropdownMenuItem(value: 'tamaulipas', child: Text('Tamaulipas')),
    DropdownMenuItem(value: 'tlaxcala', child: Text('Tlaxcala')),
    DropdownMenuItem(value: 'veracruz', child: Text('Veracruz')),
    DropdownMenuItem(value: 'yucatan', child: Text('Yucatán')),
    DropdownMenuItem(value: 'zacatecas', child: Text('Zacatecas')),
  ];


  Future<void> _changeAvatar() async {
    final XFile? file = await _pickImageWithChoice(); // from previous reply
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _newAvatarBytes = bytes;
      // _newAvatarName  = file.name;
    });
  }


  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    nationalAddressAdditionalCtrl.dispose();
    streetCtrl.dispose();
    districtCtrl.dispose();
    zipCtrl.dispose();
    buildingNumberCtrl.dispose();
    commercialNameCtrl.dispose();
    ownerNameCtrl.dispose();
    ownerMobileCtrl.dispose();
    vatCtrl.dispose();
    super.dispose();
  }


  Future<ImageSource?> _chooseImageSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: Text(tr("camera")),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(tr("gallery")),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
  bool _isSaving = false;

  Future<XFile?> _pickImageWithChoice() async {
    final source = await _chooseImageSource();
    if (source == null) return null;
    try {
      return await _picker.pickImage(
        source: source,
        imageQuality: _imgQuality,
        maxWidth: _imgMaxW,
        maxHeight: _imgMaxH,
      );
    } catch (e) {
      _snack("${tr("upload_failed")}: $e");
      return null;
    }
  }




  Future<void> _bootstrap() async {
    try {
      final int? id = widget.customerId ?? widget.customer?['id'];
      if (id != null) {
        await _fetchCustomerById(id);      // << always fetch fresh
      } else {
        _fetchedCustomer = widget.customer; // fallback
      }
      _fillControllersFromCustomer();
      await _loadAttachments();
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }


  Future<void> _fetchCustomerById(int id) async {
    //
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "res.partner",
        "fields": kCustomerFields,           // <<< added
        "domain": [
          ["id", "=", id]
        ],
        "sudo": 1,
        "limit": 1,
      },
    };

    final res = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
        if(AppGlobals.includeApiKey)
         "apikey": AppGlobals.apiKey
      },
      body: jsonEncode(body),
    );

    final data = jsonDecode(res.body);
    if (data["result"]?["status"] == 200) {
      final list = (data["result"]["response"] as List?) ?? [];
      if (list.isNotEmpty) {
        _fetchedCustomer = Map<String, dynamic>.from(list.first);

      } else {
        throw Exception("Customer not found");
      }
    } else {
      throw Exception("Fetch failed");
    }
  }

  void _fillControllersFromCustomer() {
    if (cust.isEmpty) return;

    regionSa = asNullableString(cust['region_sa']);
    nationalAddressAdditionalCtrl.text = asString(cust['national_address_additional_number']);

    streetCtrl.text         = asString(cust['street']);
    districtCtrl.text       = asString(cust['street2']);
    zipCtrl.text            = asString(cust['zip']);
    buildingNumberCtrl.text = asString(cust['l10n_sa_edi_building_number']);

    commercialNameCtrl.text = asString(cust['commercial_name']);
    vatCtrl.text            = asString(cust['vat']);
    ownerNameCtrl.text      = asString(cust['owner_name']);
    ownerMobileCtrl.text    = asString(cust['owner_mobile']);

    // KYC
    kycMissingFields        = asString(cust['kyc_missing_fields']);
    kycMissingFields_ar        = asString(cust['kyc_missing_fields_ar']);

    // Decode base64 attachments if present
    String? s(dynamic v) => (v == null || v == false) ? null : v.toString().trim().isEmpty ? null : v.toString();
    Uint8List? b64(String? s) { if (s == null) return null; try { return base64Decode(s); } catch (_) { return null; } }

    vatAttachmentBytes        = b64(s(cust['vat_attachment']));
    vatAttachmentName         = s(cust['vat_attachment_filename']);

    ctAttachmentBytes         = b64(s(cust['ct_attachment']));
    ctAttachmentName          = s(cust['ct_attachment_filename']);

    naAttachmentBytes         = b64(s(cust['national_address_attachment']));
    naAttachmentName          = s(cust['national_address_attachment_filename']);

    municipalAttachmentBytes  = b64(s(cust['municipal_license_attachment']));
    municipalAttachmentName   = s(cust['municipal_license_attachment_filename']);

    ownerIdAttachmentBytes    = b64(s(cust['owner_id_document_attachment']));
    ownerIdAttachmentName     = s(cust['owner_id_document_attachment_filename']);
  }

  Future<void> _loadAttachments() async {
    if (cust.isEmpty) return;
    try {
      final result = await OdooService().getCustomerAttachments(cust['id']);
      setState(() => attachments = result);
    } catch (_) {}
  }

  // Quick getters
  String get name => cust['name'] ?? tr("customer");
  String get group => (cust['group_id'] is List) ? cust['group_id'][1] : '-';
  String? get emailStr => asNullableString(cust['email']);
  String get email => emailStr ?? tr("not_provided");
  String? get mobileStr => asNullableString(cust['mobile']);
  String get mobile => mobileStr ?? tr("not_provided");
  double? get latitude =>
      cust['latitude'] is num ? (cust['latitude'] as num).toDouble() : null;
  double? get longitude =>
      cust['longitude'] is num ? (cust['longitude'] as num).toDouble() : null;

  // Actions
  void _openMap() {
    if (latitude == null || longitude == null) {
      _snack(tr("location_not_available"));
      return;
    }
    final url = "https://www.google.com/maps?q=$latitude,$longitude";
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  void _call() async {
    if (mobileStr == null) {
      _snack(tr("mobile_not_available"));
      return;
    }
    final uri = Uri.parse("tel:$mobileStr");
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _email() async {
    if (emailStr == null) {
      _snack(tr("email_not_available"));
      return;
    }
    final uri = Uri.parse("mailto:$emailStr");
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _saveEdits() async {
    if (!_formKey.currentState!.validate() || cust.isEmpty) return;

    final payload = _buildChangedFieldsPayload();
    if (payload.isEmpty) {
      setState(() => editMode = false);
      Navigator.of(context).pop(false); // nothing changed
      return;
    }

    setState(() => _isSaving = true);
    try {
      await OdooService().updateCustomer(cust['id'], payload);

      // Close fast; parent can refresh on result == true
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack("${tr("save_failed")}: $e");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }


  Future<void> _pickAttachment(void Function(Uint8List?, String?) assign) async {
    final XFile? file = await _pickImageWithChoice();
    if (file == null) return;
    final bytes = await file.readAsBytes();
    assign(bytes, file.name);
    setState(() {});
  }


  bool _isImageByName(String? name) {
    final n = (name ?? '').toLowerCase();
    return n.endsWith('.png') || n.endsWith('.jpg') || n.endsWith('.jpeg') ||
        n.endsWith('.gif') || n.endsWith('.webp');
  }

  Future<void> _openBase64Attachment(Uint8List bytes, {required String fallbackName}) async {
    if (_isImageByName(fallbackName)) {
      showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.black,
          child: InteractiveViewer(child: Image.memory(bytes)),
        ),
      );
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fallbackName');
      await file.writeAsBytes(bytes, flush: true);
      await OpenFilex.open(file.path);
    } catch (e) {
      _snack("${tr("upload_failed")}: $e");
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // UI bits
  Widget _sectionTitle(String key) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(tr(key), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
  );

  Widget _infoRow(String labelKey, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Text("${tr(labelKey)}: ", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        Expanded(child: Text(value)),
      ],
    ),
  );

  Widget _attachmentTile({
    required String titleKey,
    required Uint8List? bytes,
    required String? filename,
    required VoidCallback onPick,
    required VoidCallback onClear,
    VoidCallback? onOpen,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        title: Text(tr(titleKey)),
        subtitle: Text(filename ?? tr("no_file_selected")),
        trailing: Wrap(spacing: 8, children: [
          if (bytes != null) TextButton(onPressed: onOpen, child: Text(tr("open"))),
          TextButton.icon(
            onPressed: editMode ? onPick : null,
            icon: const Icon(Icons.attach_file),
            label: Text(tr("pick_attachment")),
          ),
          if (bytes != null || filename != null)
            IconButton(onPressed: editMode ? onClear : null, icon: const Icon(Icons.clear)),
        ]),
      ),
    );
  }

  Widget _buildAttachmentGallery() {
    return SizedBox(
      height: 110,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final attachment = attachments[index];
          final isImage = (attachment['mimetype'] as String).startsWith('image/');
          final url = "${OdooService().odooUrl}${attachment['url']}";

          if (isImage) {
            return FutureBuilder<Uint8List>(
              future: _imageCache.containsKey(url)
                  ? Future.value(_imageCache[url])
                  : OdooService().fetchImageBytes(url).then((b) {
                _imageCache[url] = b;
                return b;
              }),
              builder: (_, snap) {
                if (!snap.hasData) {
                  return const SizedBox(
                    width: 100, height: 100, child: Center(child: CircularProgressIndicator()),
                  );
                }
                final images = attachments.where((a) => (a['mimetype'] as String).startsWith('image/')).toList();
                final imageIndex = images.indexWhere((a) => a['id'] == attachment['id']);
                return GestureDetector(
                  onTap: () => _showImageViewer(imageIndex < 0 ? 0 : imageIndex),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(snap.data!, height: 100, width: 100, fit: BoxFit.cover),
                  ),
                );
              },
            );
          }

          return GestureDetector(
            onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            child: Container(
              width: 100, height: 100,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.insert_drive_file, size: 32),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      attachment['name'],
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showImageViewer(int startIndex) {
    final images = attachments.where((a) => (a['mimetype'] as String).startsWith('image/')).toList();
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: PageView.builder(
          itemCount: images.length,
          controller: PageController(initialPage: startIndex),
          itemBuilder: (_, index) {
            final image = images[index];
            final url = "${OdooService().odooUrl}${image['url']}";
            return FutureBuilder<Uint8List>(
              future: _imageCache.containsKey(url)
                  ? Future.value(_imageCache[url])
                  : OdooService().fetchImageBytes(url).then((b) {
                _imageCache[url] = b;
                return b;
              }),
              builder: (_, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator(color: Colors.white));
                }
                return InteractiveViewer(child: Center(child: Image.memory(snap.data!)));
              },
            );
          },
        ),
      ),
    );
  }

  // Header
  Widget _header() {
    return Column(
      children: [
        const SizedBox(height: 8),
        _avatarWidget(),
        const SizedBox(height: 12),
        Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(group, style: const TextStyle(color: Colors.black54)),

        const SizedBox(height: 6),
        _coachBadge(_coachApproved),


      ],
    );
  }


  // Quick actions
  Widget _quickActions() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            icon: const Icon(Icons.call),
            label: Text(tr("call")),
            onPressed: mobileStr != null ? _call : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ElevatedButton.icon(
            icon: const Icon(Icons.email),
            label: Text(tr("email")),
            onPressed: emailStr != null ? _email : null,
          ),
        ),
      ],
    );
  }

  // Sections
  Widget _contactSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle("contact"),
      _infoRow("email", email),
      _infoRow("mobile", mobile),
    ],
  );

  Widget _kycSection() {
    // if( GlobalUser.getLocalePrefix(context).tolower.contains("ar"))
    String missing = kycMissingFields.trim();

      if (AppGlobals.getLocalePrefix(context).toLowerCase().contains("ar")) {
        missing = kycMissingFields_ar.trim();
      }


    // final missing = kycMissingFields.trim();
    final isOk = missing.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle("kyc_status"),
        Card(
          color: isOk ? Colors.green[50] : Colors.orange[50],
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(isOk ? Icons.check_circle : Icons.warning_amber_rounded,
                    color: isOk ? Colors.green : Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isOk ? tr("kyc_complete") : "${tr("kyc_missing")}: $missing",
                    style: TextStyle(
                      color: isOk ? Colors.green[800] : Colors.orange[800],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _ownerSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle("owner_information"),
      TextFormField(
        controller: ownerNameCtrl,
        enabled: editMode,
        decoration: InputDecoration(labelText: tr("owner_name"), border: const OutlineInputBorder()),
      ),

      const SizedBox(height: 10),



      const SizedBox(height: 10),
      TextFormField(
        controller: ownerMobileCtrl,
        enabled: editMode,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(labelText: tr("owner_mobile"), border: const OutlineInputBorder()),
      ),

      const SizedBox(height: 10),

      TextFormField(
        controller: vatCtrl,
        enabled: editMode,
        decoration: InputDecoration(
          labelText: tr("vat_number"),
          border: const OutlineInputBorder(),
        ),
      ),
    ],
  );

  Widget _addressSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle("address"),
      TextFormField(
        controller: streetCtrl,
        enabled: editMode,
        decoration: InputDecoration(labelText: tr("street"), border: const OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: districtCtrl,
        enabled: editMode,
        decoration: InputDecoration(labelText: tr("district"), border: const OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: zipCtrl,
        enabled: editMode,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: tr("postal_code"), border: const OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: buildingNumberCtrl,
        enabled: editMode,
        decoration: InputDecoration(labelText: tr("building_number"), border: const OutlineInputBorder()),
      ),

      const SizedBox(height: 10),
      TextFormField(
        controller: nationalAddressAdditionalCtrl,
        enabled: editMode,
        decoration: InputDecoration(
          labelText: tr("national_address_additional_number"),
          border: const OutlineInputBorder(),
        ),
      ),

      const SizedBox(height: 10),

      TextFormField(
        controller: commercialNameCtrl,
        enabled: editMode,
        decoration: InputDecoration(labelText: tr("commercial_name"), border: const OutlineInputBorder()),
      ),
      const SizedBox(height: 10),





      //if ( cust['allowChangeGps']  )//customerDetails!.allowChangeGps
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton.icon(
            onPressed: () async {
              bool confirmed =
              await showConfirmationDialog_gps(context);
              if (confirmed) {
                await _updateCustomerLocationAndVisit();
              }
            },
            icon: Icon(Icons.my_location),
            label: Text(
              context.tr("update_to_my_location"),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              textStyle: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),


      const SizedBox(height: 10),







    ],
  );

  Widget _complianceSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // _sectionTitle("saudi_compliance"),
      DropdownButtonFormField<String>(
        value: regionSa,
        items: saRegions,
        onChanged: editMode ? (v) => setState(() => regionSa = v) : null,
        decoration: InputDecoration(labelText: tr("region_sa"), border: const OutlineInputBorder()),
      ),

    ],
  );

  Widget _attachmentsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle("attachments"),
      _attachmentTile(
        titleKey: "vat_attachment",
        bytes: vatAttachmentBytes,
        filename: vatAttachmentName,
        onOpen: (vatAttachmentBytes == null) ? null : () =>
            _openBase64Attachment(vatAttachmentBytes!, fallbackName: vatAttachmentName ?? 'vat_attachment.bin'),
        onPick: () => _pickAttachment((b, n) { vatAttachmentBytes = b; vatAttachmentName = n; }),
        onClear: () => setState(() { vatAttachmentBytes = null; vatAttachmentName = null; }),
      ),
      _attachmentTile(
        titleKey: "ct_attachment",
        bytes: ctAttachmentBytes,
        filename: ctAttachmentName,
        onOpen: (ctAttachmentBytes == null) ? null : () =>
            _openBase64Attachment(ctAttachmentBytes!, fallbackName: ctAttachmentName ?? 'ct_attachment.bin'),
        onPick: () => _pickAttachment((b, n) { ctAttachmentBytes = b; ctAttachmentName = n; }),
        onClear: () => setState(() { ctAttachmentBytes = null; ctAttachmentName = null; }),
      ),
      _attachmentTile(
        titleKey: "national_address_attachment",
        bytes: naAttachmentBytes,
        filename: naAttachmentName,
        onOpen: (naAttachmentBytes == null) ? null : () =>
            _openBase64Attachment(naAttachmentBytes!, fallbackName: naAttachmentName ?? 'national_address.bin'),
        onPick: () => _pickAttachment((b, n) { naAttachmentBytes = b; naAttachmentName = n; }),
        onClear: () => setState(() { naAttachmentBytes = null; naAttachmentName = null; }),
      ),
      _attachmentTile(
        titleKey: "municipal_license_attachment",
        bytes: municipalAttachmentBytes,
        filename: municipalAttachmentName,
        onOpen: (municipalAttachmentBytes == null) ? null : () =>
            _openBase64Attachment(municipalAttachmentBytes!, fallbackName: municipalAttachmentName ?? 'municipal_license.bin'),
        onPick: () => _pickAttachment((b, n) { municipalAttachmentBytes = b; municipalAttachmentName = n; }),
        onClear: () => setState(() { municipalAttachmentBytes = null; municipalAttachmentName = null; }),
      ),
      _attachmentTile(
        titleKey: "owner_id_document_attachment",
        bytes: ownerIdAttachmentBytes,
        filename: ownerIdAttachmentName,
        onOpen: (ownerIdAttachmentBytes == null) ? null : () =>
            _openBase64Attachment(ownerIdAttachmentBytes!, fallbackName: ownerIdAttachmentName ?? 'owner_id.bin'),
        onPick: () => _pickAttachment((b, n) { ownerIdAttachmentBytes = b; ownerIdAttachmentName = n; }),
        onClear: () => setState(() { ownerIdAttachmentBytes = null; ownerIdAttachmentName = null; }),
      ),
      const SizedBox(height: 8),
      _buildAttachmentGallery(), // optional gallery for server-hosted files
    ],
  );

  Widget _relatedSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle("related"),
      Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: cust.isEmpty ? null : () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => MyInventoryGridScreen(customerId: cust['id'])),
                );
              },
              child: Text(tr("open_my_inventory")),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ElevatedButton(
              onPressed: cust.isEmpty ? null : () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CustomerStatementScreen(
                      customerId: cust['id'],
                      customerName: cust['name'] ?? tr("customer"),
                    ),
                  ),
                );
              },
              child: Text(tr("transactions")),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      ElevatedButton.icon(
        onPressed: cust.isEmpty ? null : () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CustomerPaymentScreen(
                customer_id: cust['id'],
                customer_name: cust['name'],
                amount: 0,
                memo: "",
                useSoPayController: AppGlobals.useSoPayController ,
              ),
            ),
          );
        },
        icon: const Icon(Icons.receipt),
        label: Text(tr("create_payment")),
        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
      ),

      const SizedBox(height: 8),
      ElevatedButton.icon(
        onPressed: cust.isEmpty ? null : () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SalesOrderListScreen(
                filterType: 'customer',
                filterId: cust['id'],
                // visit: widget.visit,
              ),
            ),
          );
        },
        icon: const Icon(Icons.receipt),
        label: Text(context.tr("all_sales")),

        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final canMap = latitude != null && longitude != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(name, style: const TextStyle(color: Colors.white)),
        backgroundColor: AppGlobals.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [

          if (_isSupervisor && !_coachApproved)
            IconButton(
              tooltip: tr("approve"),
              icon: const Icon(Icons.verified),
              onPressed: _approveByCoach,
            ),



          if (canMap) IconButton(icon: const Icon(Icons.map), onPressed: _openMap),



          IconButton(
            tooltip: tr("changes"),
            icon: const Icon(Icons.history),
            onPressed: () {
              if (cust.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CustomerChangesScreen(
                    customerId: cust['id'],
                    customerName: name,
                  ),
                ),
              );
            },
          ),

          IconButton(
            icon: Icon(editMode ? Icons.save : Icons.edit),
            onPressed: () => editMode ? _saveEdits() : setState(() => editMode = true),
            tooltip: editMode ? tr("save") : tr("edit"),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : cust.isEmpty
          ? Center(child: Text(tr("no_data")))
          : Stack(
          children: [
      isLoading
      ? const Center(child: CircularProgressIndicator())
        :
    SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(),
                const SizedBox(height: 16),
                _quickActions(),
                const Divider(height: 32),
                _kycSection(),
                _contactSection(),
                _ownerSection(),
                _addressSection(),
                _complianceSection(),
                _attachmentsSection(),
                _relatedSection(),
                const SizedBox(height: 24),
              ],
            ),
                    ),
                  ),

            if (_isSaving)
              Positioned.fill(
                child: Container(
                  color: Colors.black45,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(tr("saving") , style: const TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
          ],



          ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppGlobals.primaryColor,
        onPressed: cust.isEmpty ? null : () async {
          final XFile? file = await _pickImageWithChoice();
          if (file == null) return;
          setState(() => _isSaving = true);
          try {
            await OdooService().uploadImageAttachment_Customer(
              cust['id'], file.name, await file.readAsBytes(),
            );
            _snack(tr("image_uploaded"));
            await _loadAttachments();
          } catch (e) {
            _snack("${tr("upload_failed")}: $e");
          } finally {
            if (mounted) setState(() => _isSaving = false);
          }
        },
        child: const Icon(Icons.add_a_photo, color: Colors.white),

      ),
    );
  }


  Map<String, dynamic> _buildChangedFieldsPayload() {
    final p = <String, dynamic>{};
    void addIfChanged(String k, dynamic v) {
      final old = cust[k];
      if ((old ?? '') != (v ?? '')) p[k] = v;
    }

    addIfChanged('region_sa', regionSa);
    addIfChanged('national_address_additional_number', nationalAddressAdditionalCtrl.text);
    addIfChanged('street', streetCtrl.text);
    addIfChanged('street2', districtCtrl.text);
    addIfChanged('zip', zipCtrl.text);
    addIfChanged('l10n_sa_edi_building_number', buildingNumberCtrl.text);
    addIfChanged('commercial_name', commercialNameCtrl.text);
    addIfChanged('owner_name', ownerNameCtrl.text);
    addIfChanged('owner_mobile', ownerMobileCtrl.text);
    addIfChanged('vat', vatCtrl.text);

    // Attachments: include only when newly set (bytes not null)
    if (vatAttachmentBytes != null)        { p['vat_attachment'] = base64Encode(vatAttachmentBytes!); p['vat_attachment_filename'] = vatAttachmentName; }
    if (ctAttachmentBytes != null)         { p['ct_attachment'] = base64Encode(ctAttachmentBytes!); p['ct_attachment_filename'] = ctAttachmentName; }
    if (naAttachmentBytes != null)         { p['national_address_attachment'] = base64Encode(naAttachmentBytes!); p['national_address_attachment_filename'] = naAttachmentName; }
    if (municipalAttachmentBytes != null)  { p['municipal_license_attachment'] = base64Encode(municipalAttachmentBytes!); p['municipal_license_attachment_filename'] = municipalAttachmentName; }
    if (ownerIdAttachmentBytes != null)    { p['owner_id_document_attachment'] = base64Encode(ownerIdAttachmentBytes!); p['owner_id_document_attachment_filename'] = ownerIdAttachmentName; }

    // Avatar if you added it earlier:
    if (_newAvatarBytes != null) p['image_1920'] = base64Encode(_newAvatarBytes!);

    return p;
  }

  Widget _avatarWidget() {
    // Prefer the newly picked avatar preview if any
    ImageProvider? imgProvider;

    if (_newAvatarBytes != null) {
      imgProvider = MemoryImage(_newAvatarBytes!);
    } else {
      final avatarBase64 = cust['avatar_128'];
      if (avatarBase64 is String && avatarBase64.isNotEmpty) {
        try { imgProvider = MemoryImage(base64Decode(avatarBase64)); } catch (_) {}
      }
    }

    final image = CircleAvatar(
      radius: 40,
      backgroundImage: imgProvider,
      child: imgProvider == null ? const Icon(Icons.person, size: 40) : null,
    );

    // Tap:
    // - if editMode: pick a new avatar (camera/gallery)
    // - else: view current avatar full-screen if present
    return GestureDetector(
      onTap: () {
        if (editMode) {
          _changeAvatar();
        } else if (imgProvider is MemoryImage) {
          showDialog(
            context: context,
            builder: (_) => Dialog(
              backgroundColor: Colors.black,
              child: InteractiveViewer(child: Image.memory((imgProvider as MemoryImage).bytes)),
            ),
          );
        }
      },
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          image,
          if (editMode)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.edit, size: 16, color: Colors.white),
            ),
        ],
      ),
    );
  }







  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  final CustomerService _customerService =
  CustomerService(); // Create an instance of the service


  Future<void> _updateCustomerLocationAndVisit() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnackBar("Location services are disabled.", Colors.red);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showSnackBar("Location permissions are denied", Colors.red);
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showSnackBar("Location permissions are permanently denied", Colors.red);
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final int? id = widget.customerId ?? widget.customer?['id'];

      // final int customerId = widget.visit["customer_id"][0];
      // final int visitId = widget.visit["id"];
      final double latitude = position.latitude;
      final double longitude = position.longitude;
      final String googleMapsUrl =
          "https://www.google.com/maps?q=$latitude,$longitude";

      final success = await _customerService.updateCustomerLocation(
        id!,
        latitude,
        longitude,
        context,
      );
    } catch (e) {
      _showSnackBar("Error getting location: $e", Colors.red);
    }
  }





  bool get _isSupervisor => GlobalUser.is_supervisor == true;
  bool get _coachApproved => cust['approved_by_coach'] == true;

  Future<void> _approveByCoach() async {
    if (cust.isEmpty) return;
    setState(() => _isSaving = true);
    try {
      await OdooService().updateCustomer(cust['id'], {'approved_by_coach': true});
      setState(() {
        (_fetchedCustomer ??= {})['approved_by_coach'] = true;
      });
      _snack(tr("saved_successfully"));
    } catch (e) {
      _snack("${tr("save_failed")}: $e");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _coachBadge(bool approved) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: approved ? Colors.green.withOpacity(0.12) : Colors.orange.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: approved ? Colors.green : Colors.orange, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(approved ? Icons.check_circle : Icons.pending, size: 14),
          const SizedBox(width: 4),
          Text(
            approved ? tr("approved_by_coach") : tr("pending_coach"),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

}

