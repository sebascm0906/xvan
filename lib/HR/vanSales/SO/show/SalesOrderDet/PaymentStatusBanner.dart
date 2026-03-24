// Extracted from SalesOrderDetailScreen
import 'package:flutter/material.dart';

// class PaymentStatusBanner extends StatelessWidget {
//   /// Keep params dynamic to tolerate bool/num/String coming in
//   final dynamic isFullyPaid;
//   final dynamic isPartiallyPaid;
//   final dynamic amountPaid;
//
//   const PaymentStatusBanner({
//     super.key,
//     required this.isFullyPaid,
//     required this.isPartiallyPaid,
//     required this.amountPaid,
//   });
//
//   // --- sanitizers ---
//   static bool _toBool(dynamic v) {
//     if (v is bool) return v;
//     if (v is num) return v != 0;
//     if (v is String) {
//       final s = v.toLowerCase().trim();
//       return s == 'true' || s == '1' || s == 'yes';
//     }
//     return false;
//   }
//
//   static double _toDouble(dynamic v) {
//     if (v == null) return 0.0;
//     if (v is num) return v.toDouble();
//     if (v is String) return double.tryParse(v) ?? 0.0;
//     if (v is bool) return v ? 1.0 : 0.0; // Odoo false -> 0.0
//     return 0.0;
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final fully = _toBool(isFullyPaid);
//     final partial = _toBool(isPartiallyPaid);
//     final paid = _toDouble(amountPaid);
//
//     if (!fully && !partial) return const SizedBox.shrink();
//
//     final color = fully ? Colors.green : Colors.orange;
//     final icon = fully ? Icons.check_circle : Icons.error_outline;
//     final text = fully
//         ? "Fully Paid"
//         : "Partially Paid: ${paid.toStringAsFixed(2)} SAR";
//
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 12),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           Icon(icon, color: color, size: 24),
//           const SizedBox(width: 8),
//           Text(
//             text,
//             style: TextStyle(
//               fontWeight: FontWeight.bold,
//               fontSize: 15,
//               color: color,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }











class PaymentStatusBanner extends StatelessWidget {
  // Accept dynamic to tolerate Odoo values (bool/num/String/null)
  final dynamic isFullyPaid;
  final dynamic isPartiallyPaid;
  final dynamic amountPaid;

  const PaymentStatusBanner({
    super.key,
    required this.isFullyPaid,
    required this.isPartiallyPaid,
    required this.amountPaid,
  });

  // ---- sanitizers ----
  static bool _toBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.trim().toLowerCase();
      return s == 'true' || s == '1' || s == 'yes';
    }
    return false;
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    if (v is bool) return v ? 1.0 : 0.0; // Odoo false -> 0.0
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final fully = _toBool(isFullyPaid);
    final partial = _toBool(isPartiallyPaid);
    final paid = _toDouble(amountPaid);

    if (!fully && !partial) return const SizedBox.shrink();

    final color = fully ? Colors.green : Colors.orange;
    final icon = fully ? Icons.check_circle : Icons.error_outline;
    final text = fully
        ? 'Fully Paid'
        : 'Partially Paid: ${paid.toStringAsFixed(2)} SAR';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
