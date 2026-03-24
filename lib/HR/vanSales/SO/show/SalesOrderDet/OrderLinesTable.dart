
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/show/SalesModels.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/CustomerPaymentScreen.dart';



class OrderLinesTable extends StatelessWidget {
  final List<OrderLine> orderLines;
  final SaleOrder order;
  final double amountUntaxed;
  final double amountTax;
  final double grandTotal;
  final String memo;

  const OrderLinesTable({
    super.key,
    required this.orderLines,
    required this.amountUntaxed,
    required this.amountTax,
    required this.grandTotal,
    required this.memo,
    required this.order,
  });

  // ultra-safe coercion (handles num/String/bool/null)
  double _d(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    if (v is bool) return v ? 1.0 : 0.0;
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    const cellStyle = TextStyle(color: Colors.black87);

    if (orderLines.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'No lines',
          style: TextStyle(color: Colors.grey[700]),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DataTable(
            headingRowHeight: 36,
            dataRowMinHeight: 36,
            dataRowMaxHeight: 42,
            headingRowColor: WidgetStateProperty.all(const Color(0xFFE3E8F0)),
            dataRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
            columns:   [
              DataColumn(label: Text(tr("table_product"))),
              DataColumn(label: Text(tr("table_qty"))),
              DataColumn(label: Text(tr("table_original_unit"))),
              DataColumn(label: Text(tr("table_discount_pct"))),
              DataColumn(label: Text(tr("table_unit_after"))),
              DataColumn(label: Text(tr("table_subtotal"))),
              DataColumn(label: Text(tr("table_vat"))),
              DataColumn(label: Text(tr("table_total_incl_vat"))),
            ],
            rows: orderLines.map((line) {
              final nameCell = SizedBox(
                width: 220,
                child: Text(
                  line.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: cellStyle,
                ),
              );

              final unitOriginal = _d(line.price_unit);
              final discPct = _d(line.discount); // tolerates null/bool/string
              final unitAfter = unitOriginal * (1 - discPct / 100.0);

              final qty = _d(line.product_uom_qty);
              final subtotal = _d(line.price_subtotal);
              final vat = _d(line.price_tax);
              final total = _d(line.price_total);

              return DataRow(
                cells: [
                  DataCell(nameCell),
                  DataCell(Text(qty.toStringAsFixed(2), style: cellStyle)),
                  DataCell(Text(unitOriginal.toStringAsFixed(2), style: cellStyle)),
                  DataCell(Text(
                    // show 0 / 1 / 1.25 nicely
                    discPct.toStringAsFixed(discPct % 1 == 0 ? 0 : 2),
                    style: cellStyle,
                  )),
                  DataCell(Text(unitAfter.toStringAsFixed(2), style: cellStyle)),
                  DataCell(Text(subtotal.toStringAsFixed(2), style: cellStyle)),
                  DataCell(Text(vat.toStringAsFixed(2), style: cellStyle)),
                  DataCell(Text('${total.toStringAsFixed(2)} SAR', style: cellStyle)),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
// Totals
            Text('${tr("summary_subtotal_excl_vat")}: ${_d(amountUntaxed).toStringAsFixed(2)} ${tr("sar")}'),
    Text('${tr("summary_vat")}: ${_d(amountTax).toStringAsFixed(2)} ${tr("sar")}'),
    Text(
    '${tr("summary_total_incl_vat")}: ${_d(grandTotal).toStringAsFixed(2)} ${tr("sar")}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppGlobals.primaryColor,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class ActionButtonsSection extends StatefulWidget {
  final int customerId;
  final String customerName;
  final double grandTotal;
  final double amountUnpaid;
  final VoidCallback onReturnItems;
  final Future<void> Function()? onPaymentSuccess;
  final String memo;
  final bool isFullyPaid;

  // final dynamic order; // ✅ new parameter
  final SaleOrder order;

  const ActionButtonsSection({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.grandTotal,
    required this.amountUnpaid,
    required this.onReturnItems,
    required this.memo,
    this.onPaymentSuccess,
    required this.order,
    this.isFullyPaid = false, // ✅ default to false
  });

  @override
  State<ActionButtonsSection> createState() => _ActionButtonsSectionState();
}

class _ActionButtonsSectionState extends State<ActionButtonsSection> {
  bool _isPaying = false;

  Future<void> _openPayment() async {
    if (_isPaying || widget.amountUnpaid <= 0) return;
    setState(() => _isPaying = true);
    try {
      final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => CustomerPaymentScreen(
            customer_id: widget.customerId,
            customer_name: widget.customerName,
            amount: widget.amountUnpaid,
            memo: widget.memo,
            saleOrderId: widget.order.id,
            useSoPayController:  AppGlobals.useSoPayController,
          ),
        ),
      );
      if (ok == true) {
        await widget.onPaymentSuccess?.call();
      }
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnpaid = widget.amountUnpaid > 0.0;
    final canPay = hasUnpaid && !_isPaying;

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        ElevatedButton.icon(
          icon: const Icon(Icons.reply_all_outlined),
          label: Text(tr("actions_return_items")),
          onPressed: widget.onReturnItems,
        ),

        // ✅ Show Pay button only if NOT fully paid
        if (!widget.isFullyPaid)
          ElevatedButton.icon(
            icon: _isPaying
                ? const SizedBox(
                width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.payments_outlined),
            label: Text(
              !hasUnpaid
                  ? tr("actions_paid")
                  : _isPaying
                  ? tr("actions_processing")
                  : "${tr("actions_pay_amount"
                   )} : ${widget.amountUnpaid.toStringAsFixed(2)}" ,
            ),
            onPressed: canPay ? _openPayment : null,
          ),
      ],
    );
  }
}



class CollapsibleSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  const CollapsibleSection({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ExpansionTile(
        title: Row(
          children: [
            const Icon(Icons.info_outline, color: AppGlobals.primaryColor, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppGlobals.primaryColor),
            ),
          ],
        ),
        initiallyExpanded: initiallyExpanded,
        childrenPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: children,
      ),
    );
  }
}
