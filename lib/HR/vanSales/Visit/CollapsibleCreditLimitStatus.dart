import 'package:xvanFieldOpt/HR/api/Customer_service.dart';
import 'package:xvanFieldOpt/HR/vanSales/Visit/service/CustomerService.dart';
import 'package:xvanFieldOpt/HR/vanSales/models/CustomerDetails.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class CollapsibleCreditLimitStatus extends StatefulWidget {
  final CustomerDetails customerDetails;
  final Map visit;
  final Function(CustomerDetails) onCustomerDetailsUpdated;

  const CollapsibleCreditLimitStatus({
    super.key,
    required this.customerDetails,
    required this.visit,
    required this.onCustomerDetailsUpdated,
  });

  @override
  State<CollapsibleCreditLimitStatus> createState() => _CollapsibleCreditLimitStatusState();
}

class _CollapsibleCreditLimitStatusState extends State<CollapsibleCreditLimitStatus> {
  bool _isExpanded = false;
  late CustomerDetails _customerDetails;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _customerDetails = widget.customerDetails;
  }

  @override
  Widget build(BuildContext context) {
    String message = "";
    Color bgColor = Colors.green.shade100;
    Color textColor = Colors.green.shade800;
    double usageRatio = 0.0;

    if (_customerDetails.creditLimit > 0) {
      usageRatio = _customerDetails.totalDebit / (_customerDetails.creditLimit + _customerDetails.totalPaid);
      if (usageRatio > 1) usageRatio = 1;
    }

    final int overdueInvoices = _customerDetails.due_unpaid_invoice_count ?? 0;
    final int unpaidInvoices = _customerDetails.unpaid_invoice_count ?? 0;
    final int maxUnpaidInvoices = _customerDetails.max_unpaid_invoice_count ?? 0;
    final double remainingCredit = _customerDetails.remainingCreditLimit ?? 0;

    if (overdueInvoices > 0) {
      message = "${context.tr('overdue_invoices_exist')} ($overdueInvoices)";
      bgColor = Colors.red.shade100;
      textColor = Colors.red.shade900;
    } else if (maxUnpaidInvoices > 0 && unpaidInvoices > maxUnpaidInvoices) {
      message = "${context.tr('max_unpaid_invoices_exceeded')} ($unpaidInvoices / $maxUnpaidInvoices)";
      bgColor = Colors.orange.shade100;
      textColor = Colors.orange.shade900;
    } else if (_customerDetails.creditLimit > 0 && remainingCredit < 0) {
      message = context.tr('credit_limit_exceeded');
      bgColor = Colors.red.shade100;
      textColor = Colors.red.shade900;
    } else if (_customerDetails.creditLimit > 0 && remainingCredit < _customerDetails.creditLimit * 0.25) {
      message = context.tr('low_credit_remaining');
      bgColor = Colors.orange.shade100;
      textColor = Colors.orange.shade900;
    } else {
      message = context.tr('credit_good_standing');
    }

    if (_customerDetails.allow_skip_limit_once) {
      message += " 💫💫💫";
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: textColor.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Icon(Icons.info_outline, color: textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: _isRefreshing
                    ? SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(textColor),
                  ),
                )
                    : Icon(Icons.refresh, color: textColor),
                tooltip: _isRefreshing
                    ? context.tr('refreshing')
                    : context.tr('refresh_credit_info'),
                onPressed: _isRefreshing
                    ? null
                    : () async {
                  setState(() {
                    _isRefreshing = true;
                  });
                  await _GEtCustDetails_checkGpsPermission(widget.visit["customer_id"][0]);
                  setState(() {
                    _isRefreshing = false;
                  });
                  _showSnackbar(context.tr('credit_info_refreshed'));
                },
              ),
              IconButton(
                icon: Icon(
                  _isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: textColor,
                ),
                onPressed: () {
                  setState(() {
                    _isExpanded = !_isExpanded;
                  });
                },
              ),
            ],
          ),

          // Details Section
          AnimatedCrossFade(
            crossFadeState: _isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 300),
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Text(
                  "${context.tr('max_allowed_unpaid_due_invoices')}: ${_customerDetails.max_unpaid_invoice_count}",
                  style: TextStyle(color: textColor, fontSize: 14),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "${context.tr('unpaid_invoices')}: ${_customerDetails.unpaid_invoice_count}",
                        style: TextStyle(color: textColor, fontSize: 14),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        "${context.tr('due')}: ${_customerDetails.due_unpaid_invoice_count}",
                        style: TextStyle(color: textColor, fontSize: 14),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        "${context.tr('non_due')}: ${_customerDetails.non_due_unpaid_invoice_count}",
                        style: TextStyle(color: textColor, fontSize: 14),
                      ),
                    ),
                  ],
                ),
                if (_customerDetails.creditLimit > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    "${context.tr('remaining_credit')}: ${_customerDetails.remainingCreditLimit.toStringAsFixed(2)} SAR",
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: usageRatio,
                      minHeight: 10,
                      backgroundColor: Colors.grey.shade300,
                      color: usageRatio >= 1
                          ? Colors.red
                          : usageRatio >= 0.75
                          ? Colors.orange
                          : Colors.green,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "${context.tr('used')}: ${_customerDetails.totalDebit.toStringAsFixed(2)} / ${(_customerDetails.creditLimit + _customerDetails.totalPaid).toStringAsFixed(2)} SAR",
                    style: TextStyle(color: textColor, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

    Future<void>  _GEtCustDetails_checkGpsPermission(int customerId) async {
    await CustomerService_statistics.action_force_compute_sales_data(customerId , context);
    final datax = await CustomerService.getCustomerDetails(customerId);
    if (datax == null) return;
    final details = CustomerDetails.fromJson(datax);
    setState(() {
      _customerDetails = details;
    });

    widget.onCustomerDetailsUpdated(details);
  }


  void _showSnackbar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
