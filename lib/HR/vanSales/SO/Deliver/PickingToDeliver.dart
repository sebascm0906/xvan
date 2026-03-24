
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'package:xvanFieldOpt/HR/util/ImagePreviewScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/service/SalesOrderService.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderDet/SalesOrderDetailScreen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

class PickingToDeliver extends StatefulWidget {
  const PickingToDeliver({super.key});

  @override
  _PickingToDeliverState createState() => _PickingToDeliverState();
}

class _PickingToDeliverState extends State<PickingToDeliver> {

  final OdooService _odooService = OdooService();

  List<dynamic> pickings = [];
  List<dynamic> filteredPickings = [];
  bool isLoading = true;
  String? errorMessage;
  String searchQuery = '';

  Map<int, List<Map<String, dynamic>>> pickingAttachments = {};

  Future<void> loadAttachments(int pickingId) async {
    try {
      final result = await _odooService.getPickingAttachments(pickingId);
      setState(() {
        pickingAttachments[pickingId] = result;
      });
    } catch (e) {
      print("Error loading attachments: $e");
    }
  }


  Future<void> fetchPickings() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AppGlobals.apiKey}',
        },
        body: json.encode({
          "jsonrpc": "2.0",
          "params": {
            "model": "stock.picking",
            "domain": [
              "&",
              ["is_sale_and_deliverable", "=", true],
              ["delivery_employee_id", "in", [1, false]]
            ],
            "sudo": 1,
            "limit": 20000,
            "many": ["move_ids_without_package"]
          }
        }),
      );

      final data = json.decode(response.body);
      if (response.statusCode == 200 && data['result'] != null) {
        setState(() {
          pickings = (data['result']['response'] ?? []).toList();
          pickings.sort((a, b) => (b['id'] ?? 0).compareTo(a['id'] ?? 0));
          filteredPickings = pickings;
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = data['error']?['message'] ?? 'Unknown error';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  void filterPickings(String query) {
    final filtered = pickings.where((picking) {
      final name = picking['name']?.toString().toLowerCase() ?? '';
      return name.contains(query.toLowerCase());
    }).toList();
    setState(() {
      searchQuery = query;
      filteredPickings = filtered;
    });
  }

  Color getStateColor(String? state) {
    switch (state) {
      case 'waiting':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'assigned':
        return Colors.green;
      case 'done':
        return Colors.green.shade700;
      case 'cancel':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> confirmDelivery(int pickingId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title:   Text(tr("are_you_sure_confirm_delivery")),
        content: Text('${tr("are_you_sure_confirm_delivery")}:  #$pickingId?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child:   Text(tr("cancel")),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child:   Text(tr("confirm")),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AppGlobals.apiKey}',
        },
        body: json.encode({
          "jsonrpc": "2.0",
          "params": {
            "model": "stock.picking",
            "sudo": 1,
            "method": "function",
            "ids": [pickingId],
            "function": "button_validate",
            // "function": "action_confirm",
            "dict": {},
          }
        }),
      );

      final data = json.decode(response.body);
      if (response.statusCode == 200 && data['result']?['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text( '${tr("delivery_confirmed")} #$pickingId ')),
        );
        fetchPickings();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr("failed_to_confirm_delivery"))),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr("error")}: $e')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    fetchPickings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppGlobals.primaryColor,
        title: TextField(
          onChanged: filterPickings,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: tr("search_pickings"),
            hintStyle: TextStyle(color: Colors.white70),
            border: InputBorder.none,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: fetchPickings,
        child: isLoading
            ? ListView.builder(
          itemCount: 6,
          itemBuilder: (context, index) => ShimmerCard(),
        )
            : errorMessage != null
            ? Center(child: Text(errorMessage ?? tr('error')))
            : filteredPickings.isEmpty
            ? Center(child: Text(tr("no_pickings_found")))
            : ListView.builder(
          padding: const EdgeInsets.all(8.0),
          itemCount: filteredPickings.length,
          itemBuilder: (context, index) {
            final picking = filteredPickings[index];
            final moves = picking['move_ids_without_package'] ?? [];
            final pickingId = picking['id'];

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 8),
              elevation: 6,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ExpansionTile(
                onExpansionChanged: (expanded) {
                  if (expanded && !pickingAttachments.containsKey(pickingId)) {
                    loadAttachments(pickingId);
                  }
                },
                leading: CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: Text('$pickingId', style: const TextStyle(color: Colors.white, fontSize: 10)),
                ),
                title: Text(
                  "${(picking['is_sale_fully_paid'] == true) ? '🟢' : '🔴'} ${picking['customer_name'] ?? 'No Name'}",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: getStateColor(picking['state']),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tr(picking['state']) ?? 'Unknown',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                trailing: const Icon(Icons.keyboard_arrow_down),
                children: [
                  if (picking['sale_id'] != null && picking['sale_id'] != false)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Text("${tr("sale")} #${picking['sale_id'][0]}", style: TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  if (picking['partner_google_maps_url'] != null && picking['partner_google_maps_url'] != false)
                    Padding(
                      padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 8),
                      child: Row(
                        children: [
                          Icon(Icons.location_on, color: Colors.redAccent),
                          const SizedBox(width: 8),
                          Text(tr("view_on_map"), style: TextStyle(fontWeight: FontWeight.w600)),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.map, color: AppGlobals.primaryColor),
                            tooltip: tr("open_in_google_maps"),
                            onPressed: () {
                              final url = picking['partner_google_maps_url'];
                              if (url != null) _openInMaps(url);
                            },
                          ),
                        ],
                      ),
                    ),
                  if (picking['partner_group_id'] != null && picking['partner_group_id'] != false)
                    ListTile(
                      leading: const Icon(Icons.group, color: Colors.blueAccent),
                      title: Text(tr("customer_group")),
                      subtitle: Text(picking['partner_group_id']?[1] ?? 'Unknown Group'),
                    ),
                  if (moves.isEmpty)
                    Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Text(tr("no_move_lines"), style: TextStyle(color: Colors.grey)),
                    )
                  else
                    ...moves.map<Widget>((move) => ListTile(
                      title: Text(
                        (move['description_picking'] == false || move['description_picking'] == null)
                            ? tr("no_description")
                            : move['description_picking'].toString(),
                      ),
                      subtitle: Text('${tr("product")}: ${move['product_id']?[1] ?? 'Unknown'}'),
                      trailing: Text('${tr("qty")}: ${move['product_uom_qty'] ?? 0}'),
                    )),
                  if (pickingAttachments[pickingId] != null)
                    ...pickingAttachments[pickingId]!.map((att) => ListTile(
                      leading: Icon(Icons.attach_file),
                      title: Text(att['name']),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [

                          IconButton(
                            icon: Icon(Icons.upload_file),
                            onPressed: () async {

                              // final result = await FilePicker.platform.pickFiles(type: FileType.image);
                              final ImagePicker picker = ImagePicker();

                              final XFile? file = await picker.pickImage(source: ImageSource.gallery);
                              if (file == null) return;
                              final bytes = await file.readAsBytes();
                              final fileName = file.name;


                              // if (result != null && result.files.single.path != null)
                              {
                                //final file = result.files.single;
                                try {
                                  if (_odooService.sessionId == null) {
                                    _odooService.login_and_get_session();
                                  }
                                  //)uploadPickingAttachment(
                                  await _odooService.uploadImageAnyModelAttachment(picking['id'], fileName, bytes,"stock.picking");


                                  await loadAttachments(picking['id']); // refresh
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(tr("upload_success"))),
                                  );
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(tr("upload_failed"))),
                                  );
                                }
                              }
                            },
                          ),



                          if ((att['mimetype'] ?? '').startsWith('image/'))
                            IconButton(
                              icon: Icon(Icons.remove_red_eye),
                              onPressed: () {



                                if(_odooService.sessionId==null) {
                                  _odooService.login_and_get_session();
                                }
                                // os.private_odooUrl

                                final imageUrl = "${_odooService.private_odooUrl}${att['url']}";

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ImagePreviewScreen(
                                      imageUrl: imageUrl,
                                      title: att['name'],
                                      sessionId: _odooService.sessionId!, // pass your stored session
                                    ),
                                  ),
                                );
                              },
                            ),
                          IconButton(
                            icon: Icon(Icons.download),
                            onPressed: () {
                              final url = "${_odooService.private_odooUrl}${att['download_url']}";
                              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                            },
                          ),
                        ],
                      ),

                    )),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => confirmDelivery(pickingId),
                            icon: const Icon(Icons.check),
                            label: Text(tr("confirm_delivery")),
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              backgroundColor: AppGlobals.primaryColor,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final orderObject = await SalesOrderService.fetchOrderById(
                                  int.parse(picking['sale_id'][0].toString()));
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SalesOrderDetailScreen(order: orderObject),
                                ),
                              );
                            },
                            icon: const Icon(Icons.receipt_long),
                            label: Text(tr('order_details')),
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }



  void _openInMaps(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }
}

class ShimmerCard extends StatelessWidget {
  const ShimmerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 80,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        borderRadius: BorderRadius.circular(16),
      ),
    );
  }
}
