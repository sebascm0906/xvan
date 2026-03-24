import 'dart:convert';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:http/http.dart' as http;



Future<CustomerGroup?> fetchCustomerGroup(int groupId) async {
  final uri = Uri.parse(AppGlobals.baseUrlGetRecords18);

  final body = {
    "jsonrpc": "2.0",
    "params": {
      "model": "res.partner.group",
      "domain": [
        ["id", "=", groupId]
      ],
      "sudo": 1,
      "limit": 20
    }
  };

  try {
    final response = await http.post(
      uri,
      headers: {
        "Content-Type": "application/json",
        "api_key": AppGlobals.apiKey,
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final result = json['result'];

      if (result?['status'] == 200 && result?['count'] > 0) {
        final Map<String, dynamic> data = result['response'][0];
        return CustomerGroup.fromJson(data);
      }
    }
  } catch (e) {
    print("Error: $e");
  }
  return null;
}






class CustomerGroup {
  final int id;
  final String? name;
  final String? emoji;
  final String? displayName;
  final String? description;
  final bool? directInvoiceSalesOrder;
  final bool? directPostInvoiceSalesOrder;
  final int? maxUnpaidInvoiceCount;
  final int? maxDraftSoCount;
  final List<int>? partnerIds;
  final List<dynamic>? createUid;
  final String? createDate;
  final List<dynamic>? writeUid;
  final String? writeDate;
  final List<dynamic>? pricelistId;

  CustomerGroup({
    required this.id,
    this.name,
    this.emoji,
    this.displayName,
    this.description,
    this.directInvoiceSalesOrder,
    this.directPostInvoiceSalesOrder,
    this.maxUnpaidInvoiceCount,
    this.maxDraftSoCount,
    this.partnerIds,
    this.createUid,
    this.createDate,
    this.writeUid,
    this.writeDate,
    this.pricelistId,
  });




  factory CustomerGroup.fromJson(Map<String, dynamic> json) {
    return CustomerGroup(
      id: json['id'],
      name: safeCast<String>(json['name']),
      emoji: safeCast<String>(json['emoji']),
      displayName: safeCast<String>(json['display_name']),
      description: safeCast<String>(json['description']),
      directInvoiceSalesOrder: safeCast<bool>(json['direct_invoice_sales_order']),
      directPostInvoiceSalesOrder: safeCast<bool>(json['direct_post_invoice_sales_order']),
      maxUnpaidInvoiceCount: safeCast<int>(json['max_unpaid_invoice_count']),
      maxDraftSoCount: safeCast<int>(json['max_draft_so_count']),
      partnerIds: safeCast<List>(json['partner_ids'])?.cast<int>(),
      createUid: safeCast<List>(json['create_uid']),
      createDate: safeCast<String>(json['create_date']),
      writeUid: safeCast<List>(json['write_uid']),
      writeDate: safeCast<String>(json['write_date']),
      pricelistId: safeCast<List>(json['pricelist_id']),
    );
  }

}
T? safeCast<T>(dynamic value) {
  if (value == false) return null;
  if (value is T) return value;
  return null;
}

