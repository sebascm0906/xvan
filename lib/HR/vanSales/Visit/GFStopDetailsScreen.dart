import 'dart:convert';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/app_theme.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/service/VisitPlans.dart';

class GFStopDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> visit;

  const GFStopDetailsScreen({super.key, required this.visit});

  @override
  State<GFStopDetailsScreen> createState() => _GFStopDetailsScreenState();
}

class _GFStopDetailsScreenState extends State<GFStopDetailsScreen> {
  static const List<String> _nonDeliveryStatuses = [
    "not_visited",
    "no_stock",
    "rejected",
    "closed",
  ];

  late Map<String, dynamic> visit;
  Position? currentPosition;
  bool isBusy = false;
  List<Map<String, dynamic>> notVisitedReasons = const [];
  List<Map<String, dynamic>> stopLines = const [];
  List<Map<String, dynamic>> incidentCatalog = const [];
  List<Map<String, dynamic>> stopImages = const [];

  @override
  void initState() {
    super.initState();
    visit = Map<String, dynamic>.from(widget.visit);
    _ensureCurrentPosition();
    _loadReasons();
    _loadStopLines();
    _loadIncidentCatalog();
    _loadStopImages();
  }

  Future<void> _ensureCurrentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return;
        }
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (!mounted) return;
      setState(() => currentPosition = pos);
    } catch (_) {
      // ignore gps failures here
    }
  }

  Future<void> _loadReasons() async {
    final result = await VisitPlanService.fetchNotVisitedReasons();
    if (!mounted || result["success"] != true) return;
    setState(() {
      notVisitedReasons = List<Map<String, dynamic>>.from(
        (result["data"] as List? ?? const []).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
    });
  }

  Future<void> _loadStopLines() async {
    final result = await VisitPlanService.fetchStopLines(
      stopId: visit["id"] as int,
    );
    if (!mounted || result["success"] != true) return;
    setState(() {
      stopLines = List<Map<String, dynamic>>.from(
        (result["lines"] as List? ?? const []).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
    });
  }

  Future<void> _loadIncidentCatalog() async {
    final result = await VisitPlanService.fetchIncidentCatalog();
    if (!mounted || result["success"] != true) return;
    setState(() {
      incidentCatalog = List<Map<String, dynamic>>.from(
        (result["data"] as List? ?? const []).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
    });
  }

  Future<void> _loadStopImages() async {
    final result = await VisitPlanService.fetchStopImages(
      stopId: visit["id"] as int,
    );
    if (!mounted || result["success"] != true) return;
    setState(() {
      stopImages = List<Map<String, dynamic>>.from(
        (result["data"] as List? ?? const []).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
    });
  }

  int? get _planId {
    final raw = visit["visit_plan_id"];
    if (raw is List && raw.isNotEmpty) {
      return raw.first as int?;
    }
    return null;
  }

  double? get _customerLat => _asDouble(visit["customer_latitude"]);
  double? get _customerLon => _asDouble(visit["customer_longitude"]);
  List<Map<String, dynamic>> get _deliveryLines =>
      stopLines
          .where((line) => (line["line_type"] ?? "delivery") == "delivery")
          .toList();
  List<Map<String, dynamic>> get _returnLines =>
      stopLines.where((line) => line["line_type"] == "return").toList();
  List<Map<String, dynamic>> get _scrapLines =>
      stopLines.where((line) => line["line_type"] == "scrap").toList();

  double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  double? get _distanceMeters {
    if (currentPosition == null ||
        _customerLat == null ||
        _customerLon == null) {
      return null;
    }
    return _calculateDistance(
      currentPosition!.latitude,
      currentPosition!.longitude,
      _customerLat!,
      _customerLon!,
    );
  }

  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const radius = 6371000.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return radius * c;
  }

  Future<void> _refreshStop() async {
    final planId = _planId;
    if (planId == null) return;
    setState(() => isBusy = true);
    final result = await VisitPlanService.refreshGFStop(
      stopId: visit["id"] as int,
      planId: planId,
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (result["success"] == true) {
      setState(() {
        visit = Map<String, dynamic>.from(
          result["stop"] as Map<String, dynamic>,
        );
      });
      await _loadStopLines();
      await _loadStopImages();
      return;
    }
    _showSnack(
      result["message"]?.toString() ?? "No se pudo refrescar la parada",
    );
  }

  Future<void> _startStop() async {
    setState(() => isBusy = true);
    final result = await VisitPlanService.startStopCheckin(visit["id"] as int);
    if (!mounted) return;
    setState(() => isBusy = false);
    if (result["success"] == true) {
      await _refreshStop();
      _showSnack("Check-in registrado");
      return;
    }
    _showSnack(result["message"]?.toString() ?? "No se pudo iniciar la parada");
  }

  Future<void> _persistLines(List<Map<String, dynamic>> lines) async {
    setState(() => isBusy = true);
    final payload =
        lines
            .map(
              (line) => {
                if (line["id"] != null) "id": line["id"],
                "product_id": line["product_id"],
                "product_uom_id": line["product_uom_id"],
                "quantity": line["quantity"],
                "line_type": line["line_type"] ?? "delivery",
                "reason": line["reason"] ?? "",
              },
            )
            .toList();
    final result = await VisitPlanService.replaceStopLines(
      stopId: visit["id"] as int,
      lines: payload,
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (result["success"] == true) {
      setState(() {
        stopLines = List<Map<String, dynamic>>.from(
          (result["lines"] as List? ?? const []).map(
            (item) => Map<String, dynamic>.from(item as Map),
          ),
        );
      });
      return;
    }
    _showSnack(
      result["message"]?.toString() ?? "No se pudieron guardar las líneas",
    );
  }

  Future<void> _removeLine(Map<String, dynamic> line) async {
    final updated =
        stopLines
            .where((item) => item["id"] != line["id"])
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
    await _persistLines(updated);
  }

  Future<void> _saveIncidents(List<int> incidentIds) async {
    setState(() => isBusy = true);
    final result = await VisitPlanService.updateStopIncidents(
      stopId: visit["id"] as int,
      incidentIds: incidentIds,
      comments: (visit["agent_notes"] ?? visit["comments"] ?? "").toString(),
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (result["success"] == true) {
      await _refreshStop();
      _showSnack("Incidencias actualizadas");
      return;
    }
    _showSnack(
      result["message"]?.toString() ?? "No se pudieron guardar las incidencias",
    );
  }

  Future<void> _showIncidentsDialog() async {
    final selected = <int>{
      for (final raw in (visit["incident_ids"] as List? ?? const []))
        if (raw is int) raw,
    };

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Incidencias"),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children:
                        incidentCatalog
                            .map(
                              (incident) => CheckboxListTile(
                                value: selected.contains(incident["id"]),
                                title: Text(
                                  (incident["name"] ?? "").toString(),
                                ),
                                subtitle: Text(
                                  "${incident["incident_type"] ?? ""} • ${incident["severity"] ?? ""}",
                                ),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                onChanged: (checked) {
                                  setDialogState(() {
                                    if (checked == true) {
                                      selected.add(incident["id"] as int);
                                    } else {
                                      selected.remove(incident["id"] as int);
                                    }
                                  });
                                },
                              ),
                            )
                            .toList(),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(tr("cancel")),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(dialogContext);
                    await _saveIncidents(selected.toList()..sort());
                  },
                  child: Text(tr("confirm")),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _captureEvidence() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 60,
      maxWidth: 1024,
      maxHeight: 1024,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (pickedFile == null) return;

    setState(() => isBusy = true);
    final compressedBytes = await FlutterImageCompress.compressWithFile(
      pickedFile.path,
      minWidth: 800,
      minHeight: 800,
      quality: 70,
      format: CompressFormat.jpeg,
    );
    if (compressedBytes == null) {
      if (mounted) setState(() => isBusy = false);
      _showSnack("No se pudo comprimir la evidencia");
      return;
    }

    final result = await VisitPlanService.uploadStopImage(
      stopId: visit["id"] as int,
      name: pickedFile.name,
      base64Image: base64Encode(compressedBytes),
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (result["success"] == true) {
      await _loadStopImages();
      await _refreshStop();
      _showSnack("Evidencia cargada");
      return;
    }
    _showSnack(
      result["message"]?.toString() ?? "No se pudo subir la evidencia",
    );
  }

  void _openEvidence(Map<String, dynamic> imageData) {
    final encoded = (imageData["image"] ?? "").toString();
    if (encoded.isEmpty) return;
    final bytes = base64Decode(encoded);
    showDialog<void>(
      context: context,
      builder:
          (_) => Dialog(child: InteractiveViewer(child: Image.memory(bytes))),
    );
  }

  Future<void> _showAddOrEditLineDialog({
    Map<String, dynamic>? existingLine,
    String initialLineType = "delivery",
  }) async {
    String selectedLineType =
        (existingLine?["line_type"] ?? initialLineType).toString();
    final searchController = TextEditingController(
      text: (existingLine?["product_name"] ?? "").toString(),
    );
    final quantityController = TextEditingController(
      text: (existingLine?["quantity"] ?? 1).toString(),
    );
    final reasonController = TextEditingController(
      text: (existingLine?["reason"] ?? "").toString(),
    );
    final initialProductsResult = await VisitPlanService.fetchProducts(
      query: (existingLine?["product_name"] ?? "").toString(),
    );
    List<Map<String, dynamic>> products = List<Map<String, dynamic>>.from(
      (initialProductsResult["data"] as List? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    Map<String, dynamic>? selectedProduct;
    if (existingLine != null) {
      selectedProduct = products.cast<Map<String, dynamic>?>().firstWhere(
        (item) => item?["id"] == existingLine["product_id"],
        orElse: () => null,
      );
    }
    bool dialogLoading = false;
    if (!mounted) return;

    Future<void> loadProducts(
      StateSetter setDialogState, {
      String query = "",
    }) async {
      setDialogState(() => dialogLoading = true);
      final result = await VisitPlanService.fetchProducts(query: query);
      if (!mounted) return;
      setDialogState(() {
        dialogLoading = false;
        products = List<Map<String, dynamic>>.from(
          (result["data"] as List? ?? const []).map(
            (item) => Map<String, dynamic>.from(item as Map),
          ),
        );
        if (existingLine != null && selectedProduct == null) {
          selectedProduct = products.cast<Map<String, dynamic>?>().firstWhere(
            (item) => item?["id"] == existingLine["product_id"],
            orElse: () => null,
          );
        }
      });
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existingLine == null ? "Agregar línea" : "Editar línea",
              ),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          labelText: "Buscar producto",
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.search),
                            onPressed:
                                () => loadProducts(
                                  setDialogState,
                                  query: searchController.text.trim(),
                                ),
                          ),
                        ),
                        onSubmitted:
                            (value) => loadProducts(
                              setDialogState,
                              query: value.trim(),
                            ),
                      ),
                      const SizedBox(height: 12),
                      if (dialogLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: CircularProgressIndicator(),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 220),
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: products.length,
                            itemBuilder: (context, index) {
                              final product = products[index];
                              final isSelected =
                                  selectedProduct?["id"] == product["id"];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  (product["display_name"] ??
                                          product["name"] ??
                                          "")
                                      .toString(),
                                ),
                                subtitle: Text(
                                  "Stock: ${(product["qty_available"] ?? 0).toString()}",
                                ),
                                trailing:
                                    isSelected
                                        ? const Icon(Icons.check_circle)
                                        : null,
                                onTap: () {
                                  setDialogState(
                                    () => selectedProduct = product,
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: quantityController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: "Cantidad",
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedLineType,
                        decoration: const InputDecoration(
                          labelText: "Tipo de línea",
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: "delivery",
                            child: Text("Entrega"),
                          ),
                          DropdownMenuItem(
                            value: "return",
                            child: Text("Devolución"),
                          ),
                          DropdownMenuItem(
                            value: "scrap",
                            child: Text("Merma / scrap"),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() => selectedLineType = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: reasonController,
                        decoration: const InputDecoration(
                          labelText: "Motivo / nota",
                        ),
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(tr("cancel")),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final product = selectedProduct;
                    final quantity = double.tryParse(
                      quantityController.text.trim(),
                    );
                    if (product == null) {
                      _showSnack("Selecciona un producto");
                      return;
                    }
                    if (quantity == null || quantity <= 0) {
                      _showSnack("Captura una cantidad válida");
                      return;
                    }
                    final updated =
                        stopLines
                            .map((item) => Map<String, dynamic>.from(item))
                            .toList();
                    final newLine = {
                      if (existingLine?["id"] != null)
                        "id": existingLine?["id"],
                      "product_id": product["id"],
                      "product_name":
                          product["display_name"] ?? product["name"] ?? "",
                      "product_uom_id":
                          (() {
                            final raw = product["uom_id"];
                            if (raw is List && raw.isNotEmpty) {
                              return raw.first;
                            }
                            return existingLine?["product_uom_id"];
                          })(),
                      "product_uom_name":
                          (() {
                            final raw = product["uom_id"];
                            if (raw is List && raw.length > 1) {
                              return raw[1];
                            }
                            return existingLine?["product_uom_name"] ?? "";
                          })(),
                      "quantity": quantity,
                      "line_type": selectedLineType,
                      "reason": reasonController.text.trim(),
                    };
                    if (existingLine == null) {
                      updated.add(newLine);
                    } else {
                      final index = updated.indexWhere(
                        (item) => item["id"] == existingLine["id"],
                      );
                      if (index >= 0) {
                        updated[index] = newLine;
                      }
                    }
                    Navigator.pop(dialogContext);
                    await _persistLines(updated);
                  },
                  child: Text(tr("confirm")),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _lineSection(
    String title,
    List<Map<String, dynamic>> lines, {
    required String lineType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: context.appPrimaryText,
              ),
            ),
            ElevatedButton.icon(
              onPressed:
                  isBusy
                      ? null
                      : () =>
                          _showAddOrEditLineDialog(initialLineType: lineType),
              icon: const Icon(Icons.add),
              label: const Text("Agregar"),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (lines.isEmpty)
          Text(
            "Sin líneas capturadas.",
            style: TextStyle(color: context.appSecondaryText),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: lines.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final line = lines[index];
              final reason = (line["reason"] ?? "").toString().trim();
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text((line["product_name"] ?? "").toString()),
                textColor: context.appPrimaryText,
                subtitle: Text(
                  "${line["quantity"]} ${line["product_uom_name"] ?? ""}${reason.isEmpty ? "" : " • $reason"}",
                  style: TextStyle(color: context.appSecondaryText),
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      onPressed:
                          isBusy
                              ? null
                              : () =>
                                  _showAddOrEditLineDialog(existingLine: line),
                      icon: const Icon(Icons.edit),
                    ),
                    IconButton(
                      onPressed: isBusy ? null : () => _removeLine(line),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _showCheckoutDialog() async {
    String selectedStatus =
        _deliveryLines.isNotEmpty
            ? "delivered_full"
            : _nonDeliveryStatuses.first;
    int? selectedReasonId;
    final commentsController = TextEditingController(
      text: (visit["agent_notes"] ?? visit["comments"] ?? "").toString(),
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Cerrar parada GF"),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              final requiresReason =
                  selectedStatus == "not_visited" ||
                  selectedStatus == "no_stock" ||
                  selectedStatus == "closed";
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedStatus,
                      decoration: const InputDecoration(labelText: "Resultado"),
                      items: const [
                        DropdownMenuItem(
                          value: "delivered_full",
                          child: Text("Entrega completa"),
                        ),
                        DropdownMenuItem(
                          value: "delivered_partial",
                          child: Text("Entrega parcial"),
                        ),
                        DropdownMenuItem(
                          value: "not_visited",
                          child: Text("No visitado"),
                        ),
                        DropdownMenuItem(
                          value: "no_stock",
                          child: Text("Sin stock"),
                        ),
                        DropdownMenuItem(
                          value: "rejected",
                          child: Text("Rechazado"),
                        ),
                        DropdownMenuItem(
                          value: "closed",
                          child: Text("Cerrado"),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          selectedStatus = value;
                          if (!requiresReason) {
                            selectedReasonId = null;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (requiresReason)
                      DropdownButtonFormField<int>(
                        initialValue: selectedReasonId,
                        decoration: const InputDecoration(labelText: "Motivo"),
                        items:
                            notVisitedReasons
                                .map(
                                  (reason) => DropdownMenuItem<int>(
                                    value: reason["id"] as int,
                                    child: Text(
                                      (reason["display_name"] ??
                                              reason["name"] ??
                                              "")
                                          .toString(),
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) {
                          setDialogState(() => selectedReasonId = value);
                        },
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: commentsController,
                      decoration: const InputDecoration(
                        labelText: "Comentarios",
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      selectedStatus.startsWith("delivered")
                          ? "Este cierre usará las líneas de entrega capturadas abajo. Las devoluciones y mermas se guardan aparte."
                          : "Para resultados no entregados, captura motivo y comentarios si aplica.",
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appSecondaryText,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr("cancel")),
            ),
            ElevatedButton(
              onPressed: () async {
                final requiresReason =
                    selectedStatus == "not_visited" ||
                    selectedStatus == "no_stock" ||
                    selectedStatus == "closed";
                if (requiresReason && selectedReasonId == null) {
                  _showSnack("Selecciona un motivo");
                  return;
                }
                if (selectedStatus.startsWith("delivered") &&
                    _deliveryLines.isEmpty) {
                  _showSnack("Agrega al menos una línea de entrega");
                  return;
                }
                Navigator.pop(dialogContext);
                await _checkoutStop(
                  selectedStatus,
                  notVisitedReasonId: selectedReasonId,
                  comments: commentsController.text.trim(),
                );
              },
              child: Text(tr("confirm")),
            ),
          ],
        );
      },
    );
  }

  Future<void> _checkoutStop(
    String status, {
    int? notVisitedReasonId,
    String? comments,
  }) async {
    setState(() => isBusy = true);
    final result = await VisitPlanService.checkoutStop(
      stopId: visit["id"] as int,
      resultStatus: status,
      notVisitedReasonId: notVisitedReasonId,
      comments: comments,
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (result["success"] == true) {
      await _refreshStop();
      _showSnack("Parada cerrada");
      return;
    }
    _showSnack(result["message"]?.toString() ?? "No se pudo cerrar la parada");
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openMap() async {
    final url = (visit["google_maps_url"] ?? "").toString();
    if (url.isEmpty) {
      _showSnack("La parada no tiene coordenadas");
      return;
    }
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
      return;
    }
    _showSnack("No se pudo abrir el mapa");
  }

  Widget _infoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: context.appSecondaryText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? "-" : value,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: context.appPrimaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = (visit["state"] ?? "").toString();
    final distanceMeters = _distanceMeters;
    final isDark = context.isDarkMode;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "GF Stop #${visit["id"]}",
              style: const TextStyle(fontSize: 13),
            ),
            Text(
              (visit["customer_name"] ?? "").toString(),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: isBusy ? null : _refreshStop,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _refreshStop,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: context.appSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                (visit["customer_name"] ?? "").toString(),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: context.appPrimaryText,
                                ),
                              ),
                            ),
                            Chip(label: Text(status)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _infoTile(
                          "Cliente",
                          (visit["customer_ref"] ?? "").toString(),
                        ),
                        _infoTile(
                          "Dirección",
                          (visit["customer_street"] ?? "").toString(),
                        ),
                        _infoTile(
                          "Teléfono",
                          (visit["customer_phone"] ??
                                  visit["customer_mobile"] ??
                                  "")
                              .toString(),
                        ),
                        _infoTile(
                          "Motivo de inclusión",
                          (visit["summary_string"] ?? "").toString(),
                        ),
                        _infoTile(
                          "Secuencia",
                          (visit["route_sequence"] ?? "").toString(),
                        ),
                        _infoTile(
                          "Distancia",
                          distanceMeters == null
                              ? "-"
                              : "${distanceMeters.toStringAsFixed(0)} m",
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _openMap,
                      icon: const Icon(Icons.map),
                      label: const Text("Abrir mapa"),
                    ),
                    if (status == "pending")
                      ElevatedButton.icon(
                        onPressed: isBusy ? null : _startStop,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(tr("start_visit")),
                      ),
                    if (status == "in_progress")
                      ElevatedButton.icon(
                        onPressed: isBusy ? null : _showCheckoutDialog,
                        icon: const Icon(Icons.check_circle),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                        label: const Text("Cerrar parada"),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: context.appSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _lineSection(
                          "Líneas de entrega",
                          _deliveryLines,
                          lineType: "delivery",
                        ),
                        const SizedBox(height: 16),
                        _lineSection(
                          "Líneas de devolución",
                          _returnLines,
                          lineType: "return",
                        ),
                        const SizedBox(height: 16),
                        _lineSection(
                          "Líneas de merma",
                          _scrapLines,
                          lineType: "scrap",
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "Las líneas se guardan directamente en GF Logistics con su tipo correspondiente.",
                          style: TextStyle(color: context.appSecondaryText),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: context.appSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Incidencias",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: context.appPrimaryText,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: isBusy ? null : _showIncidentsDialog,
                              icon: const Icon(Icons.warning_amber),
                              label: const Text("Editar"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if ((visit["incident_names"] as List? ?? const [])
                            .isEmpty)
                          Text(
                            "Sin incidencias registradas.",
                            style: TextStyle(color: context.appSecondaryText),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final raw
                                  in (visit["incident_names"] as List? ??
                                      const []))
                                Chip(label: Text(raw.toString())),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: context.appSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Evidencias",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: context.appPrimaryText,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: isBusy ? null : _captureEvidence,
                              icon: const Icon(Icons.camera_alt),
                              label: const Text("Capturar"),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (stopImages.isEmpty)
                          Text(
                            "Sin evidencias registradas.",
                            style: TextStyle(color: context.appSecondaryText),
                          )
                        else
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: stopImages.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                ),
                            itemBuilder: (context, index) {
                              final imageData = stopImages[index];
                              final encoded =
                                  (imageData["image"] ?? "").toString();
                              if (encoded.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final bytes = base64Decode(encoded);
                              return GestureDetector(
                                onTap: () => _openEvidence(imageData),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(bytes, fit: BoxFit.cover),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isBusy)
            Positioned.fill(
              child: ColoredBox(
                color:
                    isDark ? const Color(0x88101115) : const Color(0x66000000),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}
