import 'payment_method.dart';

class PaymentEntry {
  final PaymentMethod method;
  final double amount;

  const PaymentEntry({
    required this.method,
    required this.amount,
  });

  Map<String, dynamic> toJson() => {
        'method': method.dbValue,
        'amount': amount,
      };

  factory PaymentEntry.fromJson(Map<String, dynamic> json) {
    return PaymentEntry(
      method: PaymentMethod.fromString(json['method']?.toString()),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class SplitPayment {
  final List<PaymentEntry> payments;

  const SplitPayment({this.payments = const []});

  double get total => payments.fold(0.0, (sum, e) => sum + e.amount);

  double get cashAmount => payments
      .where((e) => e.method == PaymentMethod.cash)
      .fold(0.0, (sum, e) => sum + e.amount);

  double get upiAmount => payments
      .where((e) => e.method == PaymentMethod.upi)
      .fold(0.0, (sum, e) => sum + e.amount);

  Map<String, dynamic> toJson() => {
        'payments': payments.map((e) => e.toJson()).toList(),
      };

  factory SplitPayment.fromJson(Map<String, dynamic> json) {
    final list = json['payments'] as List?;
    if (list == null) return const SplitPayment();
    return SplitPayment(
      payments: list
          .map((e) => PaymentEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
