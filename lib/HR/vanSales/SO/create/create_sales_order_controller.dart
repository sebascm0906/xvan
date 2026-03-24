import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:uuid/uuid.dart';
import 'package:xvanFieldOpt/Constants.dart';
import 'package:xvanFieldOpt/HR/api/ProductService.dart';
import 'package:xvanFieldOpt/HR/loginSteps/hr_login_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Payments/payment_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/create/CreateSalesOrderScreen.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/service/SalesOrderService.dart';
import 'package:xvanFieldOpt/HR/vanSales/SO/ProductSearchPage.dart';

mixin CreateSalesOrderController<T extends StatefulWidget> on State<T> {
  bool isFetchingProducts = false;
  bool isSavingOrder = false;
  String? _pendingSaveRequestKey;

  // ---------- helpers (precio neto) ----------
  double _d(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  double _lineNet(Map<String, dynamic> line) {
    final qty = _d(line["quantity"]);
    final base = _d(line["defaultPrice"] ?? line["price"]);
    final disc = _d(line["discount"]);
    final factor = (100.0 - disc) / 100.0;
    return qty * base * factor;
  }

  Future<void> fetchProducts({bool includeZero = false}) async {
    if (!mounted) return;
    setState(() => isFetchingProducts = true);
    try {
      final result = await ProductService.fetchProductsWithLots(
        warehouseId: GlobalUser.warehouse_id!,
        customerId: customerId,
        includeZero: includeZero,
      );

      products =
          (result ?? [])
              .map(
                (p) => {
                  'default_code': p.default_code,
                  'full_category_path': p.fullCategoryPath,
                  'lot_name': p.lot_name,
                  'lot_id': p.lot_id,
                  'product_id': p.productId,
                  'lot_quantity': p.lot_quantity,
                  'product_name': p.productName,

                  // OJO: aquí estás guardando customer_price con lo que tengas.
                  // Si tu model ya trae customer_price real, úsalo ahí.
                  'customer_price': p.originalPrice,
                  'discountPercent': p.discountPercent,

                  'customer_price_with_tax': p.customer_price_with_tax,
                  'lots':
                      p.lots
                          .map(
                            (l) => {
                              'lot_id': l.lotId,
                              'lot_name': l.lotName,
                              'quantity': l.quantity,
                            },
                          )
                          .toList(),
                },
              )
              .toList();
    } finally {
      if (mounted) setState(() => isFetchingProducts = false);
    }
  }

  void setQuotation(bool value) {
    if (isQuotation == value) return;
    _invalidateSaveRequestKey();
    setState(() {
      isQuotation = value;
      if (!value) isShowUnAvailable = false;
    });
    fetchProducts(includeZero: value && isShowUnAvailable);
  }

  late int customerId;
  late String customerName;
  late GlobalKey<FormState> formKey;
  List<Map<String, dynamic>> paymentTerms = [];
  int? selectedPaymentTerm;
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> allProducts = [];
  List<Map<String, dynamic>> orderLines = [];
  bool isRequireDelivery = false;
  bool createDelivery = true;
  bool isRequireMerchandising = false;

  bool isDirectInvoice = false;
  bool isQuotation = false;
  bool isShowUnAvailable = false;

  int partnerPaymentAllowedDays = 0;

  void _invalidateSaveRequestKey() {
    _pendingSaveRequestKey = null;
  }

  void setRequireDelivery(bool value) {
    if (isRequireDelivery == value) return;
    _invalidateSaveRequestKey();
    setState(() => isRequireDelivery = value);
  }

  void setCreateDelivery(bool value) {
    if (createDelivery == value) return;
    _invalidateSaveRequestKey();
    setState(() => createDelivery = value);
  }

  void setRequireMerchandising(bool value) {
    if (isRequireMerchandising == value) return;
    _invalidateSaveRequestKey();
    setState(() => isRequireMerchandising = value);
  }

  void setDirectInvoice(bool value) {
    if (isDirectInvoice == value) return;
    _invalidateSaveRequestKey();
    setState(() => isDirectInvoice = value);
  }

  void setShowUnavailable(bool value) {
    if (isShowUnAvailable == value) return;
    _invalidateSaveRequestKey();
    setState(() => isShowUnAvailable = value);
  }

  void initController(CreateSalesOrderScreen widget) {
    formKey = GlobalKey<FormState>();
    customerId =
        widget.visit != null
            ? widget.visit!["customer_id"][0]
            : widget.customerId!;
    customerName =
        widget.visit != null
            ? widget.visit!["customer_id"][1]
            : widget.customerName!;
    isDirectInvoice = GlobalUser.allow_sales_direct_invoice ?? false;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadPaymentTerms(widget);
      fetchProducts(includeZero: (isQuotation && isShowUnAvailable));
      fetchAllProductsx(customerId);
    });
  }

  Future<void> loadPaymentTerms(CreateSalesOrderScreen widget) async {
    final data = await PaymentService.fetchPaymentTerms(context);
    paymentTerms = data;
    if (widget.property_payment_term_id == -1) return;

    final term = getPaymentTermById(widget.property_payment_term_id!);
    selectedPaymentTerm = term?["id"];
    partnerPaymentAllowedDays = term?["min_days"] ?? 0;

    paymentTerms =
        data
            .where(
              (e) => (e["min_days"]) == 0 || selectedPaymentTerm == e["id"],
            )
            .toList();

    setState(() {});
  }

  Map<String, dynamic>? getPaymentTermById(int termId) {
    return paymentTerms.firstWhere((e) => e["id"] == termId, orElse: () => {});
  }

  void onPaymentTermChanged(int? value) {
    if (value == null) return;
    final term = paymentTerms.firstWhere((e) => e["id"] == value);
    final int newDays = term["min_days"] ?? 0;

    if (partnerPaymentAllowedDays < newDays) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr("this_payment_term_requires_more_days_than_allowed"),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    _invalidateSaveRequestKey();
    setState(() => selectedPaymentTerm = value);
  }

  void fetchAllProductsx(int customerIdNotUsed) async {
    final result = await ProductService.fetchProducts_allx(customerIdNotUsed);
    allProducts = result ?? [];
    if (mounted) setState(() {});
  }

  void open_show_all_products() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ProductSearchPage(
              products: allProducts,
              customerId: customerId,
              is_qoutation: isQuotation,
            ),
      ),
    );
  }

  // ✅ Ahora guardamos base + neto consistente
  void addOrderLine(
    Map<String, dynamic> product,
    double quantity,
    double customerPrice, // neto (ej 11.50)
    double basePrice, // base (ej 18.00)
    double discountPercent, // 36.11
  ) {
    _invalidateSaveRequestKey();
    final index = orderLines.indexWhere(
      (line) => line["product_id"] == product["product_id"],
    );

    if (index != -1) {
      orderLines[index]["quantity"] += quantity;
      orderLines[index]["defaultPrice"] = basePrice;
      orderLines[index]["discount"] = discountPercent;
      orderLines[index]["price"] = customerPrice; // por si UI lo usa directo
    } else {
      orderLines.add({
        "product_id": product["product_id"],
        "product_name": product["product_name"],
        "quantity": quantity,

        // guardamos ambas
        "defaultPrice": basePrice,
        "discount": discountPercent,
        "price": customerPrice,

        "image_bytes": product["image_bytes"],
        "lot_id": product["lot_id"],
        "lot_name": product["lot_name"],
      });
    }

    setState(() {});
  }

  void removeOrderLine(int index) {
    _invalidateSaveRequestKey();
    orderLines.removeAt(index);
    setState(() {});
  }

  void updateOrderLineQuantity(int index, double newQty) {
    if (newQty > 0) {
      _invalidateSaveRequestKey();
      orderLines[index]["quantity"] = newQty;
      setState(() {});
    }
  }

  // ✅ FIX: total neto usando base+discount (no “price” pelón)
  double getTotalOrderAmount() {
    return orderLines.fold(0.0, (sum, item) => sum + _lineNet(item));
  }

  void showProductSelectionFlow() async {
    final selected = await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ProductSearchPage(
              products: products,
              customerId: customerId,
              is_qoutation: isQuotation,
            ),
      ),
    );

    if (selected is List) {
      for (final product in selected) {
        final qty = _d(product["qty"] ?? 1);

        // Tu backend ya manda estos campos así :contentReference[oaicite:4]{index=4}
        final base = _d(
          product["default_sales_price"] ??
              product["original_price"] ??
              product["defaultPrice"] ??
              product["price"],
        );

        final cust = _d(product["customer_price"] ?? product["price"]);

        final disc = _d(
          product["discountPercent"] ??
              product["discount_percent"] ??
              product["discount"],
        );

        // Si no venía el %, lo calculamos
        final discountPct =
            (disc > 0)
                ? disc
                : (base > 0 ? ((1.0 - (cust / base)) * 100.0) : 0.0);

        addOrderLine(product, qty, cust, base, discountPct);
      }
    }
  }

  Future<void> saveSalesOrder({
    required BuildContext context,
    required CreateSalesOrderScreen widget,
    required bool createDelivery,
  }) async {
    if (isSavingOrder) return;

    final term =
        selectedPaymentTerm != null
            ? paymentTerms.firstWhere((e) => e["id"] == selectedPaymentTerm)
            : null;
    final requestKey = _pendingSaveRequestKey ??= const Uuid().v4();

    setState(() => isSavingOrder = true);
    try {
      await SalesOrderService.createSalesOrder_func(
        create_delivery: createDelivery,
        isRequireDelivery: isRequireDelivery,
        is_require_merchandising: isRequireMerchandising,
        isQuotation: isQuotation,
        isDirectInvoice: isDirectInvoice,
        context: context,
        customerId: customerId,
        requestKey: requestKey,
        is_require_delivery: isRequireDelivery,
        visit_plan_id: widget.visit_plan_id,
        visit_line_id: widget.visit_line_id,
        orderLines: orderLines,
        formKey: formKey,
        visit: widget.visit,
        isVisitMode: widget.visit != null,
        term: term,
        payment_term_id_int: selectedPaymentTerm,
        useSoPayController: AppGlobals.useSoPayController,
      );
    } finally {
      if (mounted) {
        setState(() => isSavingOrder = false);
      }
    }
  }
}
