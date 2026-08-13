import '../models/payment_entry.dart';
import '../models/payment_method.dart';

class PaymentService {
  /// Calculates change to return. Change is calculated STRICTLY from the Cash portion.
  static double calculateChange({
    required double invoiceTotal,
    required PaymentMethod method,
    required double cashReceived,
    required double splitCash,
    required double splitUpi,
  }) {
    if (method == PaymentMethod.cash) {
      return cashReceived > invoiceTotal ? (cashReceived - invoiceTotal) : 0.0;
    }

    if (method == PaymentMethod.split) {
      final totalPaid = splitCash + splitUpi;
      if (totalPaid > invoiceTotal && splitCash > 0) {
        final excess = totalPaid - invoiceTotal;
        // Cap change to the cash portion paid
        return excess > splitCash ? splitCash : excess;
      }
    }

    return 0.0;
  }

  /// Calculates remaining balance needed to reach invoice total.
  static double calculateRemaining({
    required double invoiceTotal,
    required double totalPaid,
  }) {
    final rem = invoiceTotal - totalPaid;
    return rem < 0 ? 0.0 : rem;
  }

  /// Validates whether the payment covers the full invoice total.
  static bool isValidPayment({
    required double invoiceTotal,
    required PaymentMethod method,
    required double cashReceived,
    required double splitCash,
    required double splitUpi,
  }) {
    if (invoiceTotal <= 0) return false;

    switch (method) {
      case PaymentMethod.cash:
        // Cash payment valid if received amount covers invoice (or equal to invoice)
        return cashReceived >= invoiceTotal;

      case PaymentMethod.upi:
        // Digital UPI payment is validated upon customer scan
        return true;

      case PaymentMethod.split:
        // Split payment valid when Total Paid >= Invoice Total
        return (splitCash + splitUpi) >= invoiceTotal;
    }
  }

  /// Returns the effective UPI amount for QR generation.
  static double getEffectiveUpiAmount({
    required PaymentMethod method,
    required double invoiceTotal,
    required double splitUpi,
  }) {
    switch (method) {
      case PaymentMethod.upi:
        return invoiceTotal;

      case PaymentMethod.split:
        return splitUpi > 0 ? splitUpi : 0.0;

      case PaymentMethod.cash:
        return 0.0;
    }
  }

  /// Builds a structured JSON object for database order storage.
  static Map<String, dynamic> buildPaymentDetailsJson({
    required PaymentMethod method,
    required double invoiceTotal,
    required double cashReceived,
    required double splitCash,
    required double splitUpi,
  }) {
    List<PaymentEntry> entries = [];

    switch (method) {
      case PaymentMethod.cash:
        entries.add(PaymentEntry(
          method: PaymentMethod.cash,
          amount: invoiceTotal,
        ));
        break;

      case PaymentMethod.upi:
        entries.add(PaymentEntry(
          method: PaymentMethod.upi,
          amount: invoiceTotal,
        ));
        break;

      case PaymentMethod.split:
        if (splitCash > 0) {
          entries.add(PaymentEntry(
            method: PaymentMethod.cash,
            amount: splitCash,
          ));
        }
        if (splitUpi > 0) {
          entries.add(PaymentEntry(
            method: PaymentMethod.upi,
            amount: splitUpi,
          ));
        }
        break;
    }

    final splitModel = SplitPayment(payments: entries);
    return splitModel.toJson();
  }
}
