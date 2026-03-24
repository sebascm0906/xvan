import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/CreateSalesOrderScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesModels.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesOrderDet/SalesOrderDetailScreen.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

const primaryColor = AppGlobals.primaryColor;
const secondaryText = Color(0xFF6B7280);
const cardColor = Color(0xFFF9FAFB);

class SalesOrderListScreen extends StatefulWidget {
  final String filterType;
  final int filterId;
  final Map<String, dynamic>? visit; // ✅ optional now

  const SalesOrderListScreen({
    required this.filterType,
    required this.filterId,
    this.visit, // ✅ optional in constructor
    super.key,
  });

  @override
  State<SalesOrderListScreen> createState() => _SalesOrderListScreenState();
}

class _SalesOrderListScreenState extends State<SalesOrderListScreen> {
  late Future<List<SaleOrder>> futureOrders;
  List<SaleOrder> _allOrders = [];
  List<SaleOrder> _filteredOrders = [];

  String selectedStatus = 'All';
  String searchQuery = '';

  final List<String> statusOptions = ['All', 'draft', 'sale', 'done', 'cancel'];
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    futureOrders = fetchOrders();
  }

  Future<List<SaleOrder>> fetchOrders() async {
    final domainKey = widget.filterType == 'customer'
        ? 'partner_id.id'
        : 'salesman_id.id';

    final domain = [
      [domainKey, "=", widget.filterId]
    ];

    if (selectedStatus != 'All') {
      domain.add(["state", "=", selectedStatus]);
    }

    final body = {
      "jsonrpc": "2.0",
      "params": {
        "model": "sale.order",
        "domain": domain,
        "sudo": 1,
        "limit": 30,
        "file": "url",
        "many": ["order_line"],
      }
    };

    final response = await http.post(
      Uri.parse(AppGlobals.baseUrlGetRecords18),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      final results = decoded['result']['response'] as List;
      final orders = results.map((e) => SaleOrder.fromJson(e)).toList();

      _allOrders = orders;
      _applySearchAndFilter();
      return orders;
    } else {
      throw Exception('Failed to fetch orders');
    }
  }

  void _applySearchAndFilter() {
    setState(() {
      _filteredOrders = _allOrders.where((order) {
        final customer = (order.partnerName ?? '').toLowerCase();
        final cq = searchQuery.toLowerCase();
        final customerMatch = customer.contains(cq);

        final productMatch = order.orderLines.any(
              (line) => line.name.toLowerCase().contains(cq),
        );

        return customerMatch || productMatch;
      }).toList();
    });
  }

  Widget _buildStatusTag(String state) {
    final color = state == 'draft'
        ? Colors.orange
        : state == 'sale'
        ? Colors.blue
        : state == 'done'
        ? Colors.green
        : Colors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        state.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  Future<void> _refreshOrders() async {
    setState(() {
      futureOrders = fetchOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: Text(
          tr("sales_orders"),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppGlobals.primaryColor,
        elevation: 4,
        shadowColor: AppGlobals.accentColor.withOpacity(0.4),
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CreateSalesOrderScreen(
                visit: widget.visit, // ✅ passes null safely when not provided
              ),
            ),
          );
        },
        label: Text(tr("new_order")),
        icon: const Icon(Icons.add),
      ),

      body: Column(
        children: [
          // Filter Dropdown + Search Field
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: selectedStatus,
                  decoration: InputDecoration(
                    labelText: tr("filter_by_status"),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: statusOptions.map((status) {
                    return DropdownMenuItem<String>(
                      value: status,
                      child: Text(tr(status)),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        selectedStatus = value;
                        futureOrders = fetchOrders();
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    labelText: tr("search_by_customer_or_product"),
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (text) {
                    setState(() {
                      searchQuery = text;
                      _applySearchAndFilter();
                    });
                  },
                ),
              ],
            ),
          ),

          // Orders List
          Expanded(
            child: FutureBuilder<List<SaleOrder>>(
              future: futureOrders,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(child: Text("${tr("error_with_colon")} ${snapshot.error}"));
                }

                final orders = _filteredOrders;

                if (orders.isEmpty) {
                  return Center(child: Text(tr("no_matching_orders")));
                }

                return RefreshIndicator(
                  onRefresh: _refreshOrders,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];

                      return Card(
                        color: cardColor,
                        elevation: 3,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: CircleAvatar(
                            radius: 24,
                            backgroundColor: primaryColor.withOpacity(0.1),
                            child: Icon(Icons.receipt_long_outlined, color: primaryColor),
                          ),
                          title: Text(
                            'Order #${order.id} - ${order.partnerName}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildStatusTag(order.state),
                                const SizedBox(height: 4),
                                Text(
                                 '${tr("total")}: ${order.amountTotal.toStringAsFixed(2)} MXN',
                                  style: TextStyle(color: secondaryText),
                                ),
                                Text(
                                 '${tr("date")}: ${order.dateOrder}',
                                  style: TextStyle(color: secondaryText),
                                ),
                              ],
                            ),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SalesOrderDetailScreen(order: order),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
