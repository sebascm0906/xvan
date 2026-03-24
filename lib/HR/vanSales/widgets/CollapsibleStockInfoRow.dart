import 'package:xvanFieldOpt/HR/vanSales/widgets/CollapsibleStockInfo.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class CollapsibleStockInfoRow extends StatelessWidget {
  final double stockCurrent;
  final double stockLimit;
  final double cashCurrent;
  final double cashLimit;

  const CollapsibleStockInfoRow({
    super.key,
    required this.stockCurrent,
    required this.stockLimit,
    required this.cashCurrent,
    required this.cashLimit,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          CollapsibleStockInfo(
            currentValue: stockCurrent,
            limitValue: stockLimit,
            title: "${tr("stock_value")}: ${(stockCurrent)}",
            currentLabel: tr("current_stock_value"),
            limitLabel: tr("stock_value_limit"),
          ),
          CollapsibleStockInfo(
            currentValue: cashCurrent,
            limitValue: cashLimit,
            title: "${tr("cash_in_hand")}: ${(cashCurrent)}",
            currentLabel: tr("current"),
            limitLabel: tr("max_limit"),
          ),
        ],
      ),
    );
  }


  String formatCash(double amount) {
    if (amount >= 1000) {
      double value = amount / 1000;
      return value % 1 == 0
          ? "${value.toStringAsFixed(0)}K"
          : "${value.toStringAsFixed(1)}K";
    } else {
      return amount % 1 == 0
          ? amount.toStringAsFixed(0)
          : amount.toStringAsFixed(2);
    }
  }


}
