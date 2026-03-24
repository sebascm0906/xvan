import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class StickyTotalBar extends StatelessWidget {
  final List<Map<String, dynamic>> orderLines;
  final bool isSaved;
  final bool isSaving;
  final int? savedOrderId;
  final VoidCallback onSave;
  final VoidCallback? onPrint;

  const StickyTotalBar({
    super.key,
    required this.orderLines,
    required this.isSaved,
    required this.isSaving,
    required this.onSave,
    this.onPrint,
    this.savedOrderId,
  });

  double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  double _lineTotal(Map<String, dynamic> line) {
    final qty = _toDouble(line["quantity"]);
    final price = line.containsKey("price") ? _toDouble(line["price"]) : 0.0;

    // Si por alguna razón no viene "price", intentamos reconstruir desde defaultPrice y discount
    if (price > 0) return qty * price;

    final defaultPrice = _toDouble(line["defaultPrice"]);
    final discount = _toDouble(line["discount"]); // % (ej. 36.11)

    final effective =
        (defaultPrice > 0) ? defaultPrice * (1 - (discount / 100.0)) : 0.0;

    return qty * effective;
  }

  double _orderTotal() {
    return orderLines.fold(0.0, (sum, l) => sum + _lineTotal(l));
  }

  @override
  Widget build(BuildContext context) {
    final total = _orderTotal();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Colors.grey)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tr("total"),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                "${total.toStringAsFixed(2)} MXN",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),

          const SizedBox(height: 10),

          isSaved
              ? ElevatedButton.icon(
                onPressed: onPrint,
                icon: const Icon(Icons.print),
                label: Text(tr("print_invoice")),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              )
              : ElevatedButton.icon(
                onPressed: isSaving ? null : onSave,
                icon:
                    isSaving
                        ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.save),
                label: Text(isSaving ? tr("creating_order") : tr("save_order")),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(77),
                ),
              ),
        ],
      ),
    );
  }
}
