import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:xvanFieldOpt/Constants.dart';

class ApprovalDetailScreen extends StatelessWidget {
  final Map<String, dynamic> data;
  const ApprovalDetailScreen({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('approval_details')),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: AppGlobals.whiteColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _detailRow(tr('subject'), _safeString(data['name'])),
            _detailRow(tr('category'), _safeList(data['category_id'])),
            _detailRow(tr('amount'), _safeString(data['amount']?.toString())),
            _htmlRow(tr('reason'), data['reason']),
            _detailRow(tr('status'), tr(data['request_status'])),
            _detailRow(tr('create_date'), _safeString(data['create_date'])),
          ],
        ),
      ),
    );
  }

  String _safeString(dynamic value) {
    if (value == null || value == false) return '-';
    return value.toString();
  }

  String _safeList(dynamic value) {
    if (value is List && value.length > 1) {
      return value[1]?.toString() ?? '-';
    }
    return '-';
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _htmlRow(String label, dynamic htmlContent) {
    final content = htmlContent?.toString() ?? '-';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label:', style: const TextStyle(fontWeight: FontWeight.bold)),
          Html(data: content),
        ],
      ),
    );
  }
}
