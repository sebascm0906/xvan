import 'dart:convert';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/refill/VanRefillEditScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/refill/VanRefillRequestScreen.dart';

class RefillRequestHistoryScreen extends StatefulWidget {
  final String mode; // 'salesperson' or 'supervisor' or inventory

  const RefillRequestHistoryScreen({super.key, this.mode = 'salesperson'});

  @override
  State<RefillRequestHistoryScreen> createState() =>
      _RefillRequestHistoryScreenState();
}

class _RefillRequestHistoryScreenState
    extends State<RefillRequestHistoryScreen> {
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  String _selectedStatus = 'approved';
  final List<String> _statusOptions = [
    'draft',
    'approved_by_supervisor',
    'approved_by_inventory',
    'received_by_salesperson',
  ];

  final Map<String, String> _statusLabels = {
    'draft': tr('draft'),
    'approved_by_supervisor': tr("approved_by_supervisor") ,//'Approved by Supervisor',
    'approved_by_inventory': tr("approved_by_inventory") ,//'Approved by Inventory',
    'received_by_salesperson': tr("received_by_salesperson") ,//'Received by Salesperson',
  };

  @override
  void initState() {
    super.initState();

    if (widget.mode == 'supervisor') {
      _selectedStatus = 'draft';
      if (GlobalUser.employeeId != null) {
        _fetchRequestsBySupervisor(GlobalUser.employeeId!);
      } else {
        _showError('Supervisor ID is missing');
      }
    }
    if (widget.mode == 'inventadmin') {
      _selectedStatus = 'approved_by_supervisor';
      if (GlobalUser.employeeId != null) {
        _fetchRequestsBySupervisor(GlobalUser.employeeId!);
      } else {
        _showError('Supervisor ID is missing');
      }
    } else {
      _selectedStatus = 'draft';
      if (GlobalUser.warehouse_id != null) {
        _fetchRequests();
      } else {
        _showError('Warehouse ID is missing');
      }
    }
  }

  void _showError(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      setState(() => _isLoading = false);
    });
  }

  Future<List<Map<String, dynamic>>> _fetchModelRequests({
    required String model,
    required List<List<dynamic>> domain,
  }) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": model,
        "fields": [
          "id",
          "name",
          "source_warehouse_id",
          "responsible_inv_employee_id",
          "destination_warehouse_id",
          "state",
          "approved_date",
          "create_date",
          "request_date",
        ],
        "many": ["line_ids"],
        "domain": domain,
        "sudo": 1,
        "limit": 200,
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(body),
    );

    final data = jsonDecode(response.body);
    if (data['result'] != null && data['result']['status'] == 200) {
      return List<Map<String, dynamic>>.from(data['result']['response']);
    }
    return [];
  }

  Future<void> _fetchRequests() async {
    if (GlobalUser.warehouse_id == null) {
      _showError('Warehouse ID is not set');
      return;
    }

    setState(() => _isLoading = true);

    final domain = [
      ["state", "=", _selectedStatus],
    ];
    if (widget.mode == "salesperson") {
      domain.add([
        "destination_warehouse_id.id",
        "=",
        GlobalUser.warehouse_id.toString(),
      ]);
    }
    if (widget.mode == "inventadmin") {
      domain.add([
        "responsible_inv_employee_id.id",
        "=",
        GlobalUser.employeeId.toString(),
      ]);
    }

    if (widget.mode == "supervisor") {
      domain.add(["supervisor_id.id", "=", GlobalUser.employeeId.toString()]);
    }

    final refillRequests = await _fetchModelRequests(
      model: "van.refill.request",
      domain: domain,
    );
    for (var e in refillRequests) {
      e['_source'] = 'refill';
    } // ← ADD HERE

    final unloadRequests = await _fetchModelRequests(
      model: "van.unload.request",
      domain: domain,
    );
    for (var e in unloadRequests) {
      e['_source'] = 'unload';
    } // ← ADD HERE

    final combined = [...refillRequests, ...unloadRequests];

    combined.sort((a, b) {
      final dateA =
          DateTime.tryParse(a['request_date'] ?? '') ?? DateTime(2000);
      final dateB =
          DateTime.tryParse(b['request_date'] ?? '') ?? DateTime(2000);
      return dateB.compareTo(dateA);
    });

    setState(() {
      _requests = combined;
      _isLoading = false;
    });
  }

  Future<void> _fetchRequestsBySupervisor(int? supervisorId) async {
    if (supervisorId == null) {
      _showError('Supervisor ID is not set');
      return;
    }

    setState(() => _isLoading = true);

    final domain = [
      ["supervisor_id", "=", supervisorId],
      ["state", "=", _selectedStatus],
    ];
    final refillRequests = await _fetchModelRequests(
      model: "van.refill.request",
      domain: domain,
    );
    for (var e in refillRequests) {
      e['_source'] = 'refill';
    } // ← ADD HERE

    final unloadRequests = await _fetchModelRequests(
      model: "van.unload.request",
      domain: domain,
    );
    for (var e in unloadRequests) {
      e['_source'] = 'unload';
    } // ← ADD HERE

    final combined = [...refillRequests, ...unloadRequests];

    combined.sort((a, b) {
      final dateA =
          DateTime.tryParse(a['request_date'] ?? '') ?? DateTime(2000);
      final dateB =
          DateTime.tryParse(b['request_date'] ?? '') ?? DateTime(2000);
      return dateB.compareTo(dateA);
    });

    setState(() {
      _requests = combined;
      _isLoading = false;
    });
  }

  Future<void> _deleteRequest(int id) async {
    final deleteBody = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.refill.request",
        "domain": [
          ["id", "=", id],
        ],
        "method": "delete",
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {
        "Content-Type": "application/json",
        "api_key": AppGlobals.apiKey,
      },
      body: jsonEncode(deleteBody),
    );

    if (response.statusCode == 200) {
      setState(() => _requests.removeWhere((req) => req['id'] == id));
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr("request_deleted_successfully"))),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to delete request')));
    }
  }

  Future<void> _navigateAndRefresh() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const VanRefillRequestScreen()),
    );

    if (widget.mode == 'supervisor') {
      _fetchRequestsBySupervisor(GlobalUser.employeeId);
    } else {
      _fetchRequests();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: AppGlobals.primaryColor,
        title: Text(
          widget.mode == 'supervisor'
              ? '${tr("supervisor_refill_requests")}  ${tr(widget.mode)}'
              : '${tr("my_refill_requests")} - ${tr(widget.mode)}',
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),

            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text(
                    tr("filter_by_status"),
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children:
                        _statusOptions.map((status) {
                          final isSelected = _selectedStatus == status;
                          return ChoiceChip(
                            label: Text(_statusLabels[status] ?? status),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() => _selectedStatus = status);
                                if (widget.mode == 'supervisor') {
                                  _fetchRequestsBySupervisor(
                                    GlobalUser.employeeId,
                                  );
                                } else {
                                  _fetchRequests();
                                }
                              }
                            },
                            selectedColor: AppGlobals.primaryColor,
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : Colors.black,
                            ),
                            backgroundColor: Colors.grey[200],
                          );
                        }).toList(),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                      onRefresh:
                          widget.mode == 'supervisor'
                              ? () => _fetchRequestsBySupervisor(
                                GlobalUser.employeeId,
                              )
                              : _fetchRequests,
                      child:
                          _requests.isEmpty
                              ?   Center(
                                child: Text(
                                  tr("no_refill_requests_found"),
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              )
                              : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: _requests.length,
                                itemBuilder: (context, index) {
                                  final req = _requests[index];
                                  final lines = List<Map<String, dynamic>>.from(
                                    req['line_ids'] ?? [],
                                  );
                                  return Card(
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    elevation: 4,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ExpansionTile(
                                      title: Text(
                                        "#${req['id']} - ${req['name'] ?? 'Unnamed'}",
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 4),
                                          Text(
                                           '${tr("warehouse")}: ${req['destination_warehouse_id']?[1] ?? "-"}',
                                            style: const TextStyle(
                                              color: Colors.black87,
                                            ),
                                          ),
                                          Text(
                                            '${tr("state")}: ${tr(req['state'])}',
                                            style: const TextStyle(
                                              color: Colors.black54,
                                            ),
                                          ),
                                          Text(
                                            '${tr("request_date")}: ${req['request_date'] ?? "-"}',
                                            style: const TextStyle(
                                              color: Colors.black54,
                                            ),
                                          ),


                                          if (req['source_warehouse_id'] is! bool)
                                          // if (req['source_warehouse_id'])
                                            Text(
                                              '${tr("source_warehouse_id")}: ${req['source_warehouse_id'][1] ?? "-"}',
                                              style: const TextStyle(
                                                color: Colors.black54,
                                              ),
                                            ),
                                          Text(
                                            '${tr("destination_warehouse_id")}: ${req['destination_warehouse_id'][1] ?? "-"}',
                                            style: const TextStyle(
                                              color: Colors.black54,
                                            ),
                                          ),

                                          // "responsible_inv_employee_id",
                                        ],
                                      ),

                                      trailing: Wrap(
                                        spacing: 4,
                                        children: [
                                          if ((req['state'] ==
                                                  'approved_by_inventory') &&
                                              widget.mode == 'salesperson') ...[
                                            IconButton(
                                              icon: const Icon(
                                                Icons.download_done,
                                                color: Colors.orange,
                                              ),
                                              tooltip:  tr("mark_as_received")  ,
                                              onPressed:
                                                  () =>
                                                      _receiveRequestBySalesperson(
                                                        req['id'],
                                                      ),
                                            ),
                                            buildEditButton(req),
                                          ],
                                          if ((req['state'] == 'draft') &&
                                              widget.mode == 'supervisor') ...[
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete,
                                                color: Colors.red,
                                              ),
                                              onPressed:
                                                  () =>
                                                      _deleteRequest(req['id']),
                                            ),

                                            IconButton(
                                              icon: const Icon(
                                                Icons.check_circle,
                                                color: Colors.green,
                                              ),
                                              tooltip: tr("approve"),
                                              onPressed:
                                                  () =>
                                                      _approveRequest_supervisor(
                                                        req['id'],
                                                      ),
                                            ),

                                            buildEditButton(req),
                                          ],

                                          ...[
                                            if ((req['state'] ==
                                                    'approved_by_supervisor') &&
                                                widget.mode ==
                                                    'inventadmin') ...[
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.check_circle,
                                                  color: Colors.green,
                                                ),
                                                tooltip: tr('approve'),
                                                onPressed:
                                                    () =>
                                                        _approveRequest_inventadmin(
                                                          req['id'],
                                                        ),
                                              ),
                                              buildEditButton(req),
                                            ],
                                          ],
                                          ...[
                                            if (req['state'] == 'draft' &&
                                                widget.mode ==
                                                    'salesperson') ...[
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete,
                                                  color: Colors.red,
                                                ),
                                                onPressed:
                                                    () => _deleteRequest(
                                                      req['id'],
                                                    ),
                                              ),
                                              buildEditButton(req),
                                            ],
                                          ],
                                        ],
                                      ),

                                      children:
                                          lines.map((line) {
                                            final product =
                                                line['product_id']?[1] ??
                                                'Unknown';
                                            final quantity =
                                                line['quantity'] ?? 0;
                                            return ListTile(
                                              title: Text(product),
                                              trailing: Text(
                                               '${tr("qty")}: $quantity',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                    ),
                                  );
                                },
                              ),
                    ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateAndRefresh,
        icon: const Icon(Icons.add),
        label:  Text(tr("new_refill_request")),
      ),
    );
  }

  Future<void> _approveRequest_supervisor(int requestId) async {
    if (GlobalUser.employeeId == null) {
      _showError('Employee ID is missing');
      return;
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.refill.request",
        "method": "function",
        "ids": [requestId],
        "function": "action_supervisor_approve",
        "dict": {"supervisor_approved_by_emp_id": GlobalUser.employeeId},
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {
          "Content-Type": "application/json",
          "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final success = data['result']?['success'] ?? false;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text(tr("request_approved_successfully"))),
        );
        _fetchRequestsBySupervisor(GlobalUser.employeeId); // refresh
      } else {
        _showError(tr("approval_failed"));
      }
    } catch (e) {
      _showError('Error during approval: $e');
    }
  }

  Future<void> _approveRequest_inventadmin(int requestId) async {
    if (GlobalUser.employeeId == null) {
      _showError('Employee ID is missing');
      return;
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.refill.request",
        "method": "function",
        "ids": [requestId],
        "function": "action_inventadmin_approve",
        "dict": {"inventadmin_approved_by_emp_id": GlobalUser.employeeId},
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {
          "Content-Type": "application/json",
          "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final success = data['result']?['success'] ?? false;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text( tr("request_approved_successfully") )),
        );
        _fetchRequestsBySupervisor(GlobalUser.employeeId); // refresh
      } else {
        _showError(tr("approval_failed"));
      }
    } catch (e) {
      _showError( '${tr("error_during_approval")}: $e');
    }
  }

  Future<void> _receiveRequestBySalesperson(int requestId) async {
    if (GlobalUser.employeeId == null) {
      _showError('Employee ID is missing');
      return;
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.refill.request",
        "method": "function",
        "ids": [requestId],
        "function": "action_salesperson_receive",
        "dict": {"received_by_sales_emp_id": GlobalUser.employeeId},
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.apiUrlCreateUpdate),
        headers: {
          "Content-Type": "application/json",
          "api_key": AppGlobals.apiKey,
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      final success = data['result']?['success'] ?? false;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text(tr("request_marked_as_received"))),
        );
        _fetchRequests(); // Refresh
      } else {
        _showError(tr('receiving_failed'));
      }
    } catch (e) {
      _showError('${tr('error_during_receiving')}: $e');
    }
  }

  Widget buildEditButton(Map<String, dynamic> req) {
    return IconButton(
      icon: const Icon(Icons.edit, color: Colors.blue),
      tooltip: tr("edit_request"),
      onPressed: () async {
        final refreshed = await Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) => VanRefillEditScreen(
                  request: req,
                  employeeId: GlobalUser.employeeId!,
                ),
          ),
        );
        if (refreshed == true) _fetchRequests();
      },
    );
  }
}
