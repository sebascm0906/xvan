class CustomerPayment {
  final int id;
  final double amount;
  final String state;
  final String date;
  final String displayName;
  final String paymentMethod;
  final String journal;

  CustomerPayment({
    required this.id,
    required this.amount,
    required this.state,
    required this.date,
    required this.displayName,
    required this.paymentMethod,
    required this.journal,
  });

  factory CustomerPayment.fromJson(Map<String, dynamic> json) {
    return CustomerPayment(
      id: json['id'],
      amount: (json['amount'] ?? 0).toDouble(),
      state: json['state'] ?? '',
      date: json['date'] ?? '',
      displayName: json['display_name'] ?? '',
      paymentMethod: (json['payment_method_line_id'] as List?)?[1] ?? 'Manual',
      journal: (json['journal_id'] as List?)?[1] ?? 'Unknown',
    );
  }
}
