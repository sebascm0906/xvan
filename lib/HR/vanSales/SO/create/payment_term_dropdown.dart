import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class PaymentTermDropdown extends StatelessWidget {
  final List<Map<String, dynamic>> paymentTerms;
  final int? selectedTerm;
  final void Function(int?) onTermChanged;

  const PaymentTermDropdown({
    super.key,
    required this.paymentTerms,
    required this.selectedTerm,
    required this.onTermChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = paymentTerms.firstWhere(
          (e) => e["id"] == selectedTerm,
      orElse: () => {},
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<int>(
          decoration: InputDecoration(labelText: tr("payment_term")),
          value: selectedTerm,
          items: paymentTerms.map((term) {
            return DropdownMenuItem<int>(
              value: term["id"],
              child: Text(term["name"]),
            );
          }).toList(),
          onChanged: onTermChanged,
        ),
        if (selected["min_days"] == 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                tr("warning_cash_payment"),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}
