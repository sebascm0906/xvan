import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/Customer_Group_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/create_sales_order_controller.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/delivery_merchandise_chips.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/order_lines_list.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/payment_term_dropdown.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/sticky_total_bar.dart';

class CreateSalesOrderScreen extends StatefulWidget {
  final Map<String, dynamic>? visit;
  final int? customerId;
  final String? customerName;
  final int? warehouseId;
  final String? propertyPaymentTermIdName;
  final int? property_payment_term_id;
  final String? vat;
  final int? visit_plan_id;
  final int? visit_line_id;

  const CreateSalesOrderScreen({
    super.key,
    this.visit,
    this.customerId,
    this.customerName,
    this.warehouseId,
    this.propertyPaymentTermIdName,
    this.property_payment_term_id,
    this.vat,
    this.visit_plan_id,
    this.visit_line_id,
    CustomerGroup? customerGroup, // <-- Constructor assignment
  });

  @override
  State<CreateSalesOrderScreen> createState() => _CreateSalesOrderScreenState();
}

class _CreateSalesOrderScreenState extends State<CreateSalesOrderScreen>
    with CreateSalesOrderController {
  @override
  void initState() {
    super.initState();
    initController(widget);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "${tr("order_for")} $customerName",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
        backgroundColor: AppGlobals.primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
        actions: [
          TextButton.icon(
            onPressed: open_show_all_products,
            icon: const Icon(Icons.all_out, color: Colors.white),
            label: Text(
              tr("all_products"),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyTotalBar(
        orderLines: orderLines, // ✅ ahora sí coincide con el constructor
        isSaved: false,
        isSaving: isSavingOrder,
        savedOrderId: null,
        onSave: () {
          saveSalesOrder(
            context: context,
            widget: widget,
            createDelivery: createDelivery,
          );
        },
        onPrint: null,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 180),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.propertyPaymentTermIdName?.isNotEmpty ?? false)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    "${tr("payment_term_colon")} ${widget.propertyPaymentTermIdName}",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppGlobals.primaryColor,
                    ),
                  ),
                ),

              PaymentTermDropdown(
                paymentTerms: paymentTerms,
                selectedTerm: selectedPaymentTerm,
                onTermChanged: onPaymentTermChanged,
              ),
              const SizedBox(height: 10),

              DeliveryMerchandiseChips(
                isRequireDelivery: isRequireDelivery,
                isMerchandising: isRequireMerchandising,
                isDirectInvoice: isDirectInvoice,
                isQuotation: isQuotation,
                isCreateDelivery: createDelivery,
                showUnavailable: isShowUnAvailable,
                isLoading: isFetchingProducts, // ← NEW

                onRequireDeliveryChanged: setRequireDelivery,
                onMerchandisingChanged: setRequireMerchandising,
                onDirectInvoiceChanged: setDirectInvoice,
                onCreateDeliveryChanged: setCreateDelivery,
                onIsQuotationChanged: setQuotation,
                onShowUnavailableChanged: setShowUnavailable,
                onFetchProducts: (v) => fetchProducts(includeZero: v),
              ),

              const SizedBox(height: 8),
              if (isFetchingProducts)
                const LinearProgressIndicator(minHeight: 3), // slim top loader

              const SizedBox(height: 10),
              if (products.isNotEmpty && !isFetchingProducts)
                ElevatedButton.icon(
                  onPressed: showProductSelectionFlow,
                  icon: const Icon(Icons.add),
                  label: Text(tr("add_product")),
                ),
              if (products.isEmpty && isFetchingProducts)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),

              // const SizedBox(height: 10),
              // if (products.isNotEmpty)
              //   ElevatedButton.icon(
              //     onPressed: showProductSelectionFlow,
              //     icon: const Icon(Icons.add),
              //     label: Text(tr("add_product")),
              //   ),
              OrderLinesList(
                orderLines: orderLines,
                onRemove: removeOrderLine,
                onQuantityChanged: updateOrderLineQuantity,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
