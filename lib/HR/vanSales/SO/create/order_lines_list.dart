import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class OrderLinesList extends StatelessWidget {
  final List<Map<String, dynamic>> orderLines;
  final void Function(int index) onRemove;
  final void Function(int index, double newQty) onQuantityChanged;
  final void Function(int index, double newDiscount)? onDiscountChanged; // NEW

  const OrderLinesList({
    super.key,
    required this.orderLines,
    required this.onRemove,
    required this.onQuantityChanged,
    this.onDiscountChanged, // NEW
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: orderLines.length,
          itemBuilder: (context, index) {
            final item = orderLines[index];

            final String name = item["product_name"] is Map
                ? (item["product_name"]["en_US"] ??
                item["product_name"]["ar_001"] ??
                '')
                : (item["product_name"] ?? '');

            final double qty = (item["quantity"] ?? 0).toDouble();

            // From API (fallbacks kept)
            final double original = (item["original_price"] ??
                item["default_sales_price"] ??
                item["price"] ??
                0)
                .toDouble();
            final double apiCustomer = (item["customer_price"] ?? 0).toDouble();

            // Allow decimal discount input; prefer item's discount_percent if present
            final double discountPct =
            (item["discount_percent"] ?? item["discount"] ?? 0).toDouble();

            // Price after discount (show it explicitly). Prefer API’s final price if present.
            final double discounted =
            apiCustomer > 0 ? apiCustomer : original * (1 - discountPct / 100);
            final double subtotal = qty * discounted;

            return Dismissible(
              key: ValueKey(item["product_id"]),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => onRemove(index),
              background: Container(
                color: Colors.red,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.delete, color: Colors.white),
              ),
              child: Card(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  isThreeLine: true,
                  leading: item["image_bytes"] != null
                      ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(item["image_bytes"],
                        width: 48, height: 48, fit: BoxFit.cover),
                  )
                      : const Icon(Icons.image, size: 48, color: Colors.grey),
                  title: Text(
                    name,
                    maxLines: 2,              // handle long names
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Qty controls
                      Row(
                        children: [
                          Text(tr("quantity_colon")),
                          IconButton(
                            icon: const Icon(Icons.remove_circle,
                                color: Colors.redAccent),
                            onPressed: () {
                              if (qty > 1) onQuantityChanged(index, qty - 1);
                            },
                          ),
                          Text(qty.toStringAsFixed(
                              qty.truncateToDouble() == qty ? 0 : 2)),
                          IconButton(
                            icon: const Icon(Icons.add_circle, color: Colors.green),
                            onPressed: () => onQuantityChanged(index, qty + 1.0),
                          ),
                        ],
                      ),

                      // Prices (original → after discount)
                      Row(
                        children: [
                          Text(tr("price_colon")),
                          const SizedBox(width: 6),
                          if (original > discounted)
                            Text(
                              original.toStringAsFixed(2),
                              style: const TextStyle(
                                decoration: TextDecoration.lineThrough,
                                color: Colors.grey,
                              ),
                            ),
                          if (original > discounted) const SizedBox(width: 8),
                          Text(
                            discounted.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 4),
                          const Text("MXN"),
                        ],
                      ),

                      // Editable discount (decimals)
                      Row(
                        children: [
                          Text(tr("discount_colon")),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 80,
                            child: TextFormField(
                              readOnly: true,
                              initialValue: discountPct.toStringAsFixed(
                                discountPct % 1 == 0 ? 0 : 2,
                              ),
                              textAlign: TextAlign.center,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                                signed: false,
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                suffixText: '%',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Subtotal with discounted price
                      Text(
                          "${tr("subtotal_colon")} ${subtotal.toStringAsFixed(2)} MXN"),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => onRemove(index),
                  ),
                ),
              ),
            );
          },
        ),


        OrderTotals(orderLines: orderLines), // NEW: totals block
      ],
    );
  }
}










// 1) Add this widget anywhere in your file
class OrderTotals extends StatelessWidget {
  final List<Map<String, dynamic>> orderLines;
  const OrderTotals({super.key, required this.orderLines});

  @override
  Widget build(BuildContext context) {
    double subtotal = 0.0;

    for (final item in orderLines) {
      final double qty = (item["quantity"] ?? 0).toDouble();

      final double original = (item["original_price"] ??
          item["default_sales_price"] ??
          item["price"] ??
          0)
          .toDouble();
      final double discountPct =
      (item["discount_percent"] ?? item["discount"] ?? 0).toDouble();

      final double unit = (item["customer_price"] ??
          (original * (1 - discountPct / 100)))
          .toDouble();

      subtotal += qty * unit;
    }

    final double vatAmount = 0.0;
    final double totalIncl = subtotal;

    Text rowLabel(String s) =>
        Text(s, style: const TextStyle(fontWeight: FontWeight.w500));
    Text rowValue(String s) =>
        Text(s, style: const TextStyle(fontWeight: FontWeight.w700));

    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                rowLabel(tr("subtotal_colon")),
                rowValue(subtotal.toStringAsFixed(2)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                rowLabel(tr("vat_colon")),
                rowValue(vatAmount.toStringAsFixed(2)), // siempre 0
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                rowLabel(tr("total_colon")),
                rowValue(totalIncl.toStringAsFixed(2)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

