import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/ImageFileServices/Odoo_service.dart';
import 'ApprovalRequestScreen.dart';
import 'ApprovalDetailScreen.dart';

class ApprovalListScreen extends StatefulWidget {
  const ApprovalListScreen({super.key});

  @override
  State<ApprovalListScreen> createState() => _ApprovalListScreenState();
}

class _ApprovalListScreenState extends State<ApprovalListScreen> {
  final _odoo = OdooService();
  bool _loading = false;
  List<Map<String, dynamic>> _approvals = [];

  @override
  void initState() {
    super.initState();
    _fetchApprovals();
  }

  Future<void> _fetchApprovals() async {
    setState(() => _loading = true);
    try {
      await _odoo.login_and_get_session();
      final response = await _odoo.client.post(
        Uri.parse(AppGlobals.baseUrlGetRecords18),
        headers: {'Content-Type': 'application/json', 'X-API-KEY': AppGlobals.apiKey},
        body: jsonEncode({
          "jsonrpc": "2.0",
          "params": {
            "model": "approval.request",
            "fields": [
              "id",
              "name",
              "request_status",
              "amount",
              "create_date",
              "category_id",
              "reason"
            ],
            "sort": "create_date desc",
            "limit": 100,
            "sudo": 1,
            "lang": AppGlobals.getLocalePrefix(context),
            "domain": [["id", "=", 13246]],
          }
        }),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        setState(() {
          _approvals = List<Map<String, dynamic>>.from(result["result"]["response"]);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("${tr('error')}: $e"),
        backgroundColor: Colors.red,
      ));
    } finally {
      setState(() => _loading = false);
    }
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    switch (status) {
      case 'new':
        color = Colors.blue;
        break;
      case 'approved':
        color = Colors.green;
        break;
      case 'refused':
        color = Colors.red;
        break;
      default:
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        tr(status),
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('approval_requests')),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _fetchApprovals,
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _approvals.length,
          itemBuilder: (context, index) {
            final item = _approvals[index];
            return Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                title: Text(item['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item['category_id'] != null)
                      Text('${tr('category')}: ${item['category_id'][1]}'),
                    if (item['amount'] != null && item['amount'] != false)
                      Text('${tr('amount')}: ${item['amount']}'),
                    if (item['reason'] != null && item['reason'] != false)
                      Text('${tr('reason')}: ${item['reason']}'),
                    const SizedBox(height: 6),
                    if (item['request_status'] != null && item['request_status'] != false)
                      _buildStatusBadge(item['request_status']),
                  ],
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ApprovalDetailScreen(data: item),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ApprovalRequestScreen()),
          );
          _fetchApprovals(); // refresh after return
        },
        icon: const Icon(Icons.add),
        label: Text(tr("new_request")),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
      ),
    );
  }
}
