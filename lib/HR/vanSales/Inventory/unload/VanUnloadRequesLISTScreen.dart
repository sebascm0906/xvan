
import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xvanFieldOpt/HR/vanSales/Inventory/refill/VanRefillEditScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/Inventory/unload/VanUnloadRequestScreen.dart';


class UnloadRequestHistoryScreen extends StatefulWidget {
  final String mode;
  const UnloadRequestHistoryScreen({super.key, this.mode = 'salesperson'});

  @override
  State<UnloadRequestHistoryScreen> createState() =>
      _UnloadRequestHistoryScreenState();
}

class _UnloadRequestHistoryScreenState
    extends State<UnloadRequestHistoryScreen> {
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
    'draft': tr("draft"),
    'approved_by_supervisor': tr("approved_by_supervisor"),
    'approved_by_inventory': tr("approved_by_inventory"),
    'received_by_salesperson': tr("received_by_salesperson"),
  };

  @override
  void initState() {
    super.initState();
    if (widget.mode == 'supervisor') {
      _selectedStatus = 'draft';
      _fetchBySupervisor(GlobalUser.employeeId);
    } else if (widget.mode == 'inventadmin') {
      _selectedStatus = 'approved_by_supervisor';
      _fetchBySupervisor(GlobalUser.employeeId);
    } else {
      _selectedStatus = 'draft';
      _fetchRequests();
    }
  }

  void _showError(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      setState(() => _isLoading = false);
    });
  }

  Future<void> _fetchRequests() async {
    if (GlobalUser.warehouse_id == null) {
      _showError(tr("warehouse_id_missing"));
      return;
    }

    setState(() => _isLoading = true);

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.unload.request",
        "fieldsx": [
          "id",
          "name",
          "destination_warehouse_id",
          "state",
          "approved_date",
          "create_date",
          "request_date",
        ],
        "many": ["line_ids"],
        "domain": [
          ["source_warehouse_id.id", "=", GlobalUser.warehouse_id],
          ["destination_warehouse_id.id", "=", GlobalUser.default_source_warehouse_id],
          ["state", "=", _selectedStatus],
        ],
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
      final list = List<Map<String, dynamic>>.from(data['result']['response']);
      list.sort((a, b) {
        final aDate = DateTime.tryParse(a['request_date'] ?? '') ?? DateTime(2000);
        final bDate = DateTime.tryParse(b['request_date'] ?? '') ?? DateTime(2000);
        return bDate.compareTo(aDate);
      });
      setState(() {
        _requests = list;
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchBySupervisor(int? supervisorId) async {
    if (supervisorId == null) {
      _showError('Supervisor ID is missing');
      return;
    }

    setState(() => _isLoading = true);

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.unload.request",
        "fields": [
          "id",
          "name",
          "destination_warehouse_id",
          "state",
          "approved_date",
          "create_date",
          "request_date",
        ],
        "many": ["line_ids"],
        "domain": [
          ["supervisor_id", "=", supervisorId],
          ["state", "=", _selectedStatus],
        ],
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
      final list = List<Map<String, dynamic>>.from(data['result']['response']);
      list.sort((a, b) {
        final aDate = DateTime.tryParse(a['request_date'] ?? '') ?? DateTime(2000);
        final bDate = DateTime.tryParse(b['request_date'] ?? '') ?? DateTime(2000);
        return bDate.compareTo(aDate);
      });
      setState(() {
        _requests = list;
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteRequest(int id) async {
    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.unload.request",
        "domain": [["id", "=", id]],
        "method": "delete",
      },
    };

    final response = await http.post(
      Uri.parse(AppGlobals.apiUrlCreateUpdate),
      headers: {
        "Content-Type": "application/json",
        "api_key": AppGlobals.apiKey,
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      setState(() => _requests.removeWhere((r) => r['id'] == id));
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr("request_deleted"))),
      );
    } else {
      _showError(tr("delete_failed"));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.mode == 'supervisor'
            ? tr("supervisor_unload_requests")
            : tr("my_unload_requests")),





        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _statusOptions.map((status) {
                final isSelected = _selectedStatus == status;
                return ChoiceChip(
                  label: Text(_statusLabels[status] ?? status),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _selectedStatus = status);
                      widget.mode == 'supervisor'
                          ? _fetchBySupervisor(GlobalUser.employeeId)
                          : _fetchRequests();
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
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
              onRefresh: widget.mode == 'supervisor'
                  ? () => _fetchBySupervisor(GlobalUser.employeeId)
                  : _fetchRequests,
              child: _requests.isEmpty
                  ? const Center(child: Text('No unload requests found.'))
                  : ListView.builder(
                itemCount: _requests.length,
                padding: const EdgeInsets.all(12),
                itemBuilder: (context, index) {
                  final req = _requests[index];
                  final lines = List<Map<String, dynamic>>.from(req['line_ids'] ?? []);
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ExpansionTile(
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              "#${req['id']} - ${req['name'] ?? tr("unnamed")}",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          _buildRequestTypeBadge(req['_source']),
                        ],
                      ),

                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("${tr("warehouse")}: ${req['destination_warehouse_id']?[1] ?? "-"}"),
                          Text("${tr("state")}: ${req['state']}"),
                          Text("${tr("request_date")}: ${req['request_date'] ?? "-"}"),
                        ],
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          if (req['state'] == 'draft') ...[
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteRequest(req['id']),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () async {
                                final refreshed = await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (_) => VanRefillEditScreen(
                                      request: req,
                                      employeeId: GlobalUser.employeeId!, model: "van.unload.request",
                                    ),
                                  ),
                                );
                                if (refreshed == true) _fetchRequests();
                              },
                            ),
                          ]
                        ],
                      ),
                      children: lines.map((line) {
                        final product = line['product_id']?[1] ?? 'Unknown';
                        final quantity = line['quantity'] ?? 0;
                        return ListTile(
                          title: Text(product),
                          trailing: Text("${tr("qty")}: $quantity"),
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
        label:   Text(tr("new_unload_request")),
      ),
    );
  }


  Future<void> _navigateAndRefresh() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const VanUnloadRequestScreen()),
    );

    if (widget.mode == 'supervisor') {
      _fetchRequestsBySupervisor(GlobalUser.employeeId);
    } else {
      _fetchRequests();
    }
  }


  Future<void> _fetchRequestsBySupervisor(int? supervisorId) async {
    if (supervisorId == null) {
      _showError(tr("supervisor_id_not_set"));
      return;
    }

    setState(() => _isLoading = true);

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "van.unload.request",
        "fields": [
          "id",
          "name",
          "destination_warehouse_id",
          "state",
          "approved_date",
          "create_date",
          "request_date",
        ],
        "many": ["line_ids"],
        "domain": [
          ["supervisor_id", "=", supervisorId],
          ["state", "=", _selectedStatus],
        ],
        "sudo": 1,
        "limit": 200,
      },
    };

    try {
      final response = await http.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (data['result'] != null && data['result']['status'] == 200) {
        final rawList = List<Map<String, dynamic>>.from(
          data['result']['response'],
        );

        rawList.sort((a, b) {
          final dateA =
              DateTime.tryParse(a['request_date'] ?? '') ?? DateTime(2000);
          final dateB =
              DateTime.tryParse(b['request_date'] ?? '') ?? DateTime(2000);
          return dateB.compareTo(dateA);
        });

        setState(() {
          _requests = rawList;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      _showError('${tr("error_fetching_requests")}: $e');
    }
  }

  Widget _buildRequestTypeBadge(String? type) {
    final isRefill = type == 'refill';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isRefill ? Colors.blue : Colors.orange,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        isRefill ? tr("refill") : tr("unload"),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}



