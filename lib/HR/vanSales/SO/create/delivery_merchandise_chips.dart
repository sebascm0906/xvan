import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';

class DeliveryMerchandiseChips extends StatelessWidget {
  final bool isCreateDelivery;
  final bool isRequireDelivery; // ❌ commented
  final bool isMerchandising;   // ❌ commented
  final bool isDirectInvoice;
  final bool isQuotation;       // should be false by default
  final bool showUnavailable;   // ✅ controls the check state

  final bool isLoading; // NEW

  final void Function(bool) onRequireDeliveryChanged; // ❌ commented
  final void Function(bool) onCreateDeliveryChanged;
  final void Function(bool) onMerchandisingChanged;   // ❌ commented
  final void Function(bool) onDirectInvoiceChanged;
  final void Function(bool) onIsQuotationChanged;
  final void Function(bool) onShowUnavailableChanged; // ✅ parent must setState

  /// Parent should call fetchProducts(includeZero: v) ONLY from show_unavailable.
  final void Function(bool includeZero)? onFetchProducts;

  const DeliveryMerchandiseChips({
    super.key,
    required this.isCreateDelivery,
    required this.isRequireDelivery,
    required this.isMerchandising,
    required this.isDirectInvoice,
    required this.isQuotation,
    required this.showUnavailable,
    required this.onRequireDeliveryChanged,
    required this.onCreateDeliveryChanged,
    required this.onMerchandisingChanged,
    required this.onDirectInvoiceChanged,
    required this.onIsQuotationChanged,
    required this.onShowUnavailableChanged,
    this.onFetchProducts,
    required this.isLoading, // NEW
  });

  Widget _buildChip({
    required String label,
    required bool selected,
    required void Function(bool) onSelected,
  }) {
    return ChoiceChip(
      label: Text(tr(label)),
      selected: selected,
      onSelected: isLoading ? null : onSelected,   // disable while loading
      selectedColor: AppGlobals.primaryColor,
      backgroundColor: Colors.grey[200],
      showCheckmark: true,
      labelStyle: TextStyle(color: selected ? Colors.white : Colors.black),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 20,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        // ❌ Require Delivery (commented)
        // if (GlobalUser.can_request_delivery ?? false)
        //   _buildChip(
        //     label: "require_delivery",
        //     selected: isRequireDelivery,
        //     onSelected: onRequireDeliveryChanged,
        //   ),

        if (GlobalUser.allow_sales_direct_delivery ?? false)
          _buildChip(
            label: "create_delivery",
            selected: isCreateDelivery,
            onSelected: onCreateDeliveryChanged,
          ),

        // ❌ Merchandising (commented)
        // if (GlobalUser.can_request_merchandising ?? false)
        //   _buildChip(
        //     label: "require_merchandising",
        //     selected: isMerchandising,
        //     onSelected: onMerchandisingChanged,
        //   ),

        if (GlobalUser.allow_sales_direct_invoice ?? false)
          _buildChip(
            label: "direct_invoice",
            selected: isDirectInvoice,
            onSelected: onDirectInvoiceChanged,
          ),

        // Quotation (no fetching here)
        _buildChip(
          label: "isQuotation",
          selected: isQuotation,
          onSelected: (v) {
            if (v == true) {
              if (isCreateDelivery) onCreateDeliveryChanged(false);
              if (isDirectInvoice) onDirectInvoiceChanged(false);
            } else {
              // If quotation OFF, also hide "show unavailable"
              if (showUnavailable) {
                onShowUnavailableChanged(false);
                // No fetch here by your request
              }
            }
            onIsQuotationChanged(v); // state only
          },
        ),

        // ✅ Show unavailable (only when quotation is ON) — triggers fetching
        if (isQuotation)
          _buildChip(
            label: "show_unavailable",
            selected: showUnavailable,
            onSelected: (v) {
              onShowUnavailableChanged(v);  // parent must setState(() => showUnavailable = v)
              onFetchProducts?.call(v);     // includeZero == v
            },
          ),
      ],
    );
  }
}
