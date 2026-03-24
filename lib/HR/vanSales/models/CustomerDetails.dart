class CustomerDetails {
  final bool approved_by_coach;
  final bool allowChangeGps;
  final bool allow_skip_limit_once;
  late final double totalDebit;
  late final double totalPaidPosted;
  final double totalPaidDraft;
  late final double totalPaid;
  final String favoriteSummary;
  late final String serial_number;

  late final String phone;
  late final String mobile;
  late final double totalSalesAmount;
  late final double allowedDistance;
  final double creditLimit;

  final double latitude;
  final double longitude;

  final double remainingCreditLimit;
  late final dynamic vat;
  late final int? paymentTermId;
  late final String? paymentTermName;
  final int? groupId;

  late final int? priceListId;
  final int? max_unpaid_invoice_count;
  final int? unpaid_invoice_count;

  final int? non_due_unpaid_invoice_count;
  final int? due_unpaid_invoice_count;
  final int id;


  CustomerDetails({
    required this.approved_by_coach,
    required this.allowChangeGps,
    required this.totalDebit,
    required this.totalPaidPosted,
    required this.totalPaidDraft,
    required this.totalPaid,
    required this.favoriteSummary,
    required this.serial_number,
    required this.phone,
    required this.mobile,
    required this.totalSalesAmount,
    required this.allowedDistance,
    required this.creditLimit,

    required this.latitude,
    required this.longitude,


    required this.remainingCreditLimit,
    required this.vat,
    required this.paymentTermId,
    required this.paymentTermName,
    required this.groupId,
    required this.priceListId,
    required this.max_unpaid_invoice_count,
    required this.unpaid_invoice_count,



    required this.non_due_unpaid_invoice_count,
    required this.due_unpaid_invoice_count,
    required this.allow_skip_limit_once,
    required this.id,

  });

  factory CustomerDetails.fromJson(Map<String, dynamic> json) {
    final double debit = json["total_debit"] ?? 0.0;
    final double paidPosted = json["total_paid_posted"] ?? 0.0;
    final double paidDraft = json["total_paid_draft"] ?? 0.0;
    final double paid = paidPosted + paidDraft;
    final double credit = json["credit_limit"] ?? 0.0;
    final double remainingCredit = credit - debit + paid;

    return CustomerDetails(
      approved_by_coach: json["approved_by_coach"] ?? false,
      allowChangeGps: json["allow_change_gps_location"] ?? false,
      allow_skip_limit_once: json["allow_skip_limit_once"] ?? false,
      totalDebit: debit,
      totalPaidPosted: paidPosted,
      totalPaidDraft: paidDraft,
      totalPaid: paid,
      favoriteSummary: json["favorite_summary"] ?? '',
      serial_number: json["serial_number"] is String ? json["serial_number"] : "",
      phone: json["phone"] is String ? json["phone"] : "",
      mobile: json["mobile"] is String ? json["mobile"] : "",
      totalSalesAmount: json["total_sales_amount"] ?? 0.0,
      allowedDistance: json["allowedDistance"] ?? 0.0,
      creditLimit: credit,
      latitude: json["latitude"] ?? 0.0,
      longitude: json["longitude"] ?? 0.0,
      remainingCreditLimit: remainingCredit,
      vat: json["vat"] is bool ? null : json["vat"],
      // paymentTermId: json["property_payment_term_id"] ?? 0,
      paymentTermId: json["property_payment_term_id"] is List
          ? json["property_payment_term_id"][0]
          : -1,

      paymentTermName: json["property_payment_term_id"] is List
          ? json["property_payment_term_id"][1]
          : null,
      groupId: json["group_id"] is List ? json["group_id"][0] : null,
      priceListId: json["property_product_pricelist"] is List
          ? json["property_product_pricelist"][0]
          : null,
      max_unpaid_invoice_count: json["max_unpaid_invoice_count"] ?? 0,
      unpaid_invoice_count: json["unpaid_invoice_count"] ?? 0,
        non_due_unpaid_invoice_count: json["non_due_unpaid_invoice_count"] ?? 0,
        due_unpaid_invoice_count: json["due_unpaid_invoice_count"] ?? 0,
        id: json["id"] ?? 0,
    );
  }
}
