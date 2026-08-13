enum PaymentMethod {
  cash,
  upi,
  split;

  String get dbValue {
    switch (this) {
      case PaymentMethod.cash:
        return 'cash';
      case PaymentMethod.upi:
        return 'upi';
      case PaymentMethod.split:
        return 'split';
    }
  }

  String get label {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.upi:
        return 'UPI / QR';
      case PaymentMethod.split:
        return 'Split Payment';
    }
  }

  static PaymentMethod fromString(String? val) {
    if (val == null) return PaymentMethod.cash;
    switch (val.toLowerCase().trim()) {
      case 'upi':
      case 'upi/qr':
        return PaymentMethod.upi;
      case 'split':
        return PaymentMethod.split;
      default:
        return PaymentMethod.cash;
    }
  }
}
