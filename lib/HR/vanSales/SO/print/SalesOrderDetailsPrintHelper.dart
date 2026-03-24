import 'dart:convert';
import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:pdf/pdf.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/Customer_Group_service.dart';
import 'package:xvanFieldOpt/HR/api/Customer_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateAndPrintInvoice.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/print/GenerateZatcaQrCode.dart';
import 'package:xvanFieldOpt/HR/vanSales/models/CustomerDetails.dart';
import 'package:http/http.dart' as http;

class SalesOrderDetailsPrinter {

  CustomerDetails? customerDetails;
  final int salesOrderId;
  final int customerId;
  final PdfPageFormat pageFormat;

  SalesOrderDetailsPrinter(this.pageFormat, {
    required this.salesOrderId,
    required this.customerId,
    // required PdfPageFormat pageFormat,
  });

  Future<void> printSalesOrderDetails_WHATASAPP() async {
    final orderData = await fetchOrderDetails();
    if (orderData != null) {
      generatePdf(orderData, "whatsapp");
    } else {
      print("Order not found or error fetching data.");
    }
  }

  Future<void> printSalesOrderDetails() async {
    final orderData = await fetchOrderDetails();
    if (orderData != null) {
      generatePdf(orderData);
    } else {
      print("Order not found or error fetching data.");
    }
  }

  Future<Map<String, dynamic>?> fetchOrderDetails() async {
    final url = Uri.parse(AppGlobals.baseUrlGetRecords18);
    final headers = {
      'Content-Type': 'application/json',
      'api_key': AppGlobals.apiKey,
    };
    final body = jsonEncode({
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": [
          ["id", "=", salesOrderId],
        ],
        "sudo": 1,
        "limit": 4,
        "many": ["order_line"],
        "file": "url",
      },
    });

    try {
      final response = await http.post(url, headers: headers, body: body);
      final data = jsonDecode(response.body);

      if (data['result']?['status'] == 200 && data['result']?['count'] > 0) {
        return data['result']['response'][0];
      } else {
        throw Exception("Order not found");
      }
    } catch (e) {
      print("Error fetching order: $e");
      return null;
    }
  }

  Future<void> generatePdf(
    Map<String, dynamic> orderData, [
    String? direction,
  ]) async {
    final orderLines =
        (orderData['order_line'] as List)
            .map<Map<String, dynamic>>(
              (line) => {
                "product_name": line["name"],
                "quantity": line["product_uom_qty"] ?? 1,
                "price": line["price_unit"] ?? 0,
                "discount": line["discount"] ?? 0,
              },
            )
            .toList();

    final total = orderData['amount_untaxed']?.toDouble() ?? 0;
    final vat = orderData['amount_tax']?.toDouble() ?? 0;
    await _loadCustomerDetails(orderData['partner_id'][0]);

    File file = await generateInvoicePdf(
      order: orderData,
      orderLines: orderLines,
      total: total,
      vat: vat,
      invoiceNumber: orderData['name'],
      customerName: orderData['partner_id'][1],
      customerVatNumber:  customerDetails?.vat == null ? "" : customerDetails!.vat,
      propertyPaymentTermIdName: orderData['payment_term_id'] != false ? orderData['payment_term_id'][1] : '',
      customerPhoneNumber: customerDetails!.mobile, // WhatsApp number
      pageFormat:  pageFormat//  PdfPageFormat.roll80, // or PdfPageFormat.roll80   a4
    );

    if (direction == "whatsapp") {
      // 👉 Share via WhatsApp or any app
      await shareInvoiceFileWithCustomer(phoneNumber: customerDetails!.mobile, file: file);
    } else {
      // Open it if needed
      await OpenFilex.open(file.path);
    }
  }

  Future<void> fetchCustomerGroupOnLoad() async {
    // For now we assume the group ID is always 1, you can modify this logic
    // const int groupId = 1;
    if (customerDetails!.groupId != null) {
      final group = await fetchCustomerGroup(customerDetails!.groupId!);
      if (group != null) {
        // setState(() {
        //   customerGroup = group;
        // });
        //print("Customer Group Loaded: ${group.name}");

      }

      else {
        print("Failed to load customer group.");
      }
    }
  }



  Future<void> _loadCustomerDetails(int custId) async {
    final data = await CustomerService.getCustomerDetails(custId);
    final details = CustomerDetails.fromJson(data!);
    // setState(() {
    customerDetails = details;
    fetchCustomerGroupOnLoad();
  
  }
}

