// Hardened models for Odoo responses (handle false/null/strings for numbers & m2o)

class _JsonSafe {
  static double d(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    if (v is bool) return v ? 1.0 : 0.0; // Odoo false -> 0.0
    return 0.0;
  }

  static int i(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    if (v is bool) return v ? 1 : 0;
    return 0;
  }

  static int? iOrNull(dynamic v) {
    if (v == null || v == false) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    if (v is bool) return v ? 1 : 0;
    return null;
  }

  static String s(dynamic v) {
    if (v == null || v == false) return '';
    return v.toString();
  }

  // Many2one: [id, name] | false | null
  static int? m2oId(dynamic v) {
    if (v == null || v == false) return null;
    if (v is List && v.isNotEmpty) {
      final x = v.first;
      if (x is int) return x;
      if (x is num) return x.toInt();
      if (x is String) return int.tryParse(x);
    }
    return null;
  }

  static String? m2oName(dynamic v) {
    if (v == null || v == false) return null;
    if (v is List && v.length >= 2) {
      final n = v[1];
      return (n == null || n == false) ? null : n.toString();
    }
    return null;
  }
}

class SaleOrder {
  final int id;
  final String name;
  final String state;
  final String dateOrder;
  final String validityDate;
  final String expectedDate;
  final double amountTotal;
  final double amountUntaxed;
  final double amountTax;
  final double amountToInvoice;
  final double amountInvoiced;
  final double amountPaid;
  final double amountUnpaid;
  final String invoiceStatus;
  final String pickingPolicy;
  final String termsType;
  final String countryCode;
  final double currencyRate;
  final double prepaymentPercent;
  final String companyPriceInclude;
  final String note;

  final int? userId;
  final int? partnerId;
  final String? partnerName;
  final int? partnerInvoiceId;
  final int? partnerShippingId;
  final int? pricelistId;
  final int? teamId;
  final int? paymentTermId;
  final int? currencyId;
  final int? companyId;
  final int? warehouseId;

  //final String taxCalculationRoundingMethod;

  final List<OrderLine> orderLines;

  SaleOrder({
    required this.id,
    required this.name,
    required this.state,
    required this.dateOrder,
    required this.validityDate,
    required this.expectedDate,
    required this.amountTotal,
    required this.amountUntaxed,
    required this.amountTax,
    required this.amountToInvoice,
    required this.amountInvoiced,
    required this.amountPaid,
    required this.amountUnpaid,
    required this.invoiceStatus,
    required this.pickingPolicy,
    required this.termsType,
    required this.countryCode,
    required this.currencyRate,
    required this.prepaymentPercent,
    required this.companyPriceInclude,
    required this.note,
    this.userId,
    this.partnerId,
    this.partnerName,
    this.partnerInvoiceId,
    this.partnerShippingId,
    this.pricelistId,
    this.teamId,
    this.paymentTermId,
    this.currencyId,
    this.companyId,
    this.warehouseId,
    //required this.taxCalculationRoundingMethod,
    required this.orderLines,
  });

// ========================================================
// SaleOrder (SAFE) — do NOT parse order_line when it’s IDs
// ========================================================
  factory SaleOrder.fromJson(Map<String, dynamic> json) {
    // order_line can be: [ids] or [ {line}, {line} ]
    final rawLines = json['order_line'];
    List<OrderLine> lines = const [];

    if (rawLines is List && rawLines.isNotEmpty && rawLines.first is Map<String, dynamic>) {
      // only map to OrderLine when server already expanded lines
      lines = rawLines.whereType<Map<String, dynamic>>().map((e) => OrderLine.fromJson(e)).toList();
    } else {
      // when it's a list of ints, leave empty; the screen lazy-loads them
      lines = const [];
    }

    return SaleOrder(
      id: _i(json['id']),
      name: _s(json['name']),
      state: _s(json['state']),
      dateOrder: _s(json['date_order']),
      validityDate: _s(json['validity_date']),
      expectedDate: _s(json['expected_date']),
      amountTotal: _d(json['amount_total']),
      amountUntaxed: _d(json['amount_untaxed']),
      amountTax: _d(json['amount_tax']),
      amountToInvoice: _d(json['amount_to_invoice']),
      amountInvoiced: _d(json['amount_invoiced']),
      amountPaid: _d(json['amount_paid']),
      amountUnpaid: _d(json['vs_amount_unpaid']),
      invoiceStatus: _s(json['invoice_status']),
      pickingPolicy: _s(json['picking_policy']),
      termsType: _s(json['terms_type']),
      countryCode: _s(json['country_code']),
      currencyRate: _d(json['currency_rate']),
      prepaymentPercent: _d(json['prepayment_percent']),
      companyPriceInclude: _s(json['company_price_include']),
      note: _s(json['note']),
      userId: _m2oId(json['user_id']),
      partnerId: _m2oId(json['partner_id']),
      partnerName: (_s(json['partner_id']).isNotEmpty && json['partner_id'] is List && (json['partner_id'] as List).length >= 2)
          ? (json['partner_id'][1] as dynamic)?.toString()
          : null,
      partnerInvoiceId: _m2oId(json['partner_invoice_id']),
      partnerShippingId: _m2oId(json['partner_shipping_id']),
      pricelistId: _m2oId(json['pricelist_id']),
      teamId: _m2oId(json['team_id']),
      paymentTermId: _m2oId(json['payment_term_id']),
      currencyId: _m2oId(json['currency_id']),
      companyId: _m2oId(json['company_id']),
      warehouseId: _m2oId(json['warehouse_id']),
      //taxCalculationRoundingMethod: _s(json['tax_calculation_rounding_method']),
      orderLines: lines,
    );
  }
}


// ---------- safe helpers ----------
double _d(dynamic v) {
  if (v == null) return 0.0;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0.0;
  if (v is bool) return v ? 1.0 : 0.0; // Odoo false -> 0.0
  return 0.0;
}

int _i(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  if (v is bool) return v ? 1 : 0;
  return 0;
}

String _s(dynamic v) {
  if (v == null || v == false) return '';
  return v.toString();
}

int? _m2oId(dynamic v) {
  if (v == null || v == false) return null;
  if (v is List && v.isNotEmpty) {
    final x = v.first;
    if (x is int) return x;
    if (x is num) return x.toInt();
    if (x is String) return int.tryParse(x);
  }
  return null;
}








class OrderLine {
  final int id;
  final String name;
  final String state;
  final double price_unit;
  final double price_subtotal;
  final double price_total;
  final double price_tax;
  final double discount;
  final double product_uom_qty;
  final double qty_delivered;
  final double qty_to_deliver;
  final double qty_invoiced;
  final double amount_to_invoice;
  final double amount_invoiced;
  final String invoice_status;
  final String? tax_calculation_rounding_method;
  final String? product_type;
  final String? scheduled_date;
  final String? company_price_include;

  final int? product_id;
  final int? product_uom;
  final int? currency_id;
  final int? order_id;
  final int? company_id;
  final int? warehouse_id;

  OrderLine({
    required this.id,
    required this.name,
    required this.state,
    required this.price_unit,
    required this.price_subtotal,
    required this.price_total,
    required this.price_tax,
    required this.discount,
    required this.product_uom_qty,
    required this.qty_delivered,
    required this.qty_to_deliver,
    required this.qty_invoiced,
    required this.amount_to_invoice,
    required this.amount_invoiced,
    required this.invoice_status,
    this.tax_calculation_rounding_method,
    this.product_type,
    this.scheduled_date,
    this.company_price_include,
    this.product_id,
    this.product_uom,
    this.currency_id,
    this.order_id,
    this.company_id,
    this.warehouse_id,
  });

  // factory OrderLine.fromJson(Map<String, dynamic> json) {
  //   return OrderLine(
  //     id: _JsonSafe.i(json['id']),
  //     name: _JsonSafe.s(json['name']),
  //     state: _JsonSafe.s(json['state']),
  //     price_unit: _JsonSafe.d(json['price_unit']),
  //     price_subtotal: _JsonSafe.d(json['price_subtotal']),
  //     price_total: _JsonSafe.d(json['price_total']),
  //     price_tax: _JsonSafe.d(json['price_tax']),
  //     discount: _JsonSafe.d(json['discount']),
  //     product_uom_qty: _JsonSafe.d(json['product_uom_qty']),
  //     qty_delivered: _JsonSafe.d(json['qty_delivered']),
  //     qty_to_deliver: _JsonSafe.d(json['qty_to_deliver']),
  //     qty_invoiced: _JsonSafe.d(json['qty_invoiced']),
  //     amount_to_invoice: _JsonSafe.d(json['amount_to_invoice']),
  //     amount_invoiced: _JsonSafe.d(json['amount_invoiced']),
  //     invoice_status: _JsonSafe.s(json['invoice_status']),
  //     tax_calculation_rounding_method: _JsonSafe.s(json['tax_calculation_rounding_method']).isEmpty
  //         ? null
  //         : _JsonSafe.s(json['tax_calculation_rounding_method']),
  //     product_type: _JsonSafe.s(json['product_type']).isEmpty ? null : _JsonSafe.s(json['product_type']),
  //     scheduled_date: _JsonSafe.s(json['scheduled_date']).isEmpty ? null : _JsonSafe.s(json['scheduled_date']),
  //     company_price_include:
  //     _JsonSafe.s(json['company_price_include']).isEmpty ? null : _JsonSafe.s(json['company_price_include']),
  //     product_id: _JsonSafe.m2oId(json['product_id']),
  //     product_uom: _JsonSafe.m2oId(json['product_uom']),
  //     currency_id: _JsonSafe.m2oId(json['currency_id']),
  //     order_id: _JsonSafe.m2oId(json['order_id']),
  //     company_id: _JsonSafe.m2oId(json['company_id']),
  //     warehouse_id: _JsonSafe.m2oId(json['warehouse_id']),
  //   );
  // }


// ========================================================
// OrderLine (SAFE) — every numeric field passes through _d
// ========================================================
  factory OrderLine.fromJson(Map<String, dynamic> json) {
    return OrderLine(
      id: _i(json['id']),
      name: _s(json['name']),
      state: _s(json['state']),
      price_unit: _d(json['price_unit']),
      price_subtotal: _d(json['price_subtotal']),
      price_total: _d(json['price_total']),
      price_tax: _d(json['price_tax']),
      discount: _d(json['discount']),
      product_uom_qty: _d(json['product_uom_qty']),
      qty_delivered: _d(json['qty_delivered']),
      qty_to_deliver: _d(json['qty_to_deliver']),
      qty_invoiced: _d(json['qty_invoiced']),
      amount_to_invoice: _d(json['amount_to_invoice']),
      amount_invoiced: _d(json['amount_invoiced']),
      invoice_status: _s(json['invoice_status']),
      tax_calculation_rounding_method: _s(json['tax_calculation_rounding_method']).isEmpty
          ? null
          : _s(json['tax_calculation_rounding_method']),
      product_type: _s(json['product_type']).isEmpty ? null : _s(json['product_type']),
      scheduled_date: _s(json['scheduled_date']).isEmpty ? null : _s(json['scheduled_date']),
      company_price_include: _s(json['company_price_include']).isEmpty ? null : _s(json['company_price_include']),
      product_id: _m2oId(json['product_id']),
      product_uom: _m2oId(json['product_uom']),
      currency_id: _m2oId(json['currency_id']),
      order_id: _m2oId(json['order_id']),
      company_id: _m2oId(json['company_id']),
      warehouse_id: _m2oId(json['warehouse_id']),
    );
  }
}
