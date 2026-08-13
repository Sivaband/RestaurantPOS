import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/billing/models/cart_item_model.dart'
    as billing_cart;
import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';
import '../models/payment_entry.dart';
import '../models/payment_method.dart';
import '../services/payment_service.dart';

class CheckoutState {
  final bool isExpanded;
  final PaymentMethod selectedMethod;
  final List<billing_cart.CartItem> items;
  final double cashReceived;
  final double splitCash;
  final double splitUpi;

  CheckoutState({
    this.isExpanded = false,
    this.selectedMethod = PaymentMethod.cash,
    required this.items,
    this.cashReceived = 0.0,
    this.splitCash = 0.0,
    this.splitUpi = 0.0,
  });

  // Backward compatibility getter
  String get selectedPaymentMethod => selectedMethod.label;

  double get totalAmount =>
      items.fold(0, (sum, item) => sum + (item.price * item.quantity));

  double get totalPaid {
    switch (selectedMethod) {
      case PaymentMethod.cash:
        return cashReceived;
      case PaymentMethod.upi:
        return totalAmount;
      case PaymentMethod.split:
        return splitCash + splitUpi;
    }
  }

  double get remaining => PaymentService.calculateRemaining(
        invoiceTotal: totalAmount,
        totalPaid: totalPaid,
      );

  double get change => PaymentService.calculateChange(
        invoiceTotal: totalAmount,
        method: selectedMethod,
        cashReceived: cashReceived,
        splitCash: splitCash,
        splitUpi: splitUpi,
      );

  bool get isPaymentValid => PaymentService.isValidPayment(
        invoiceTotal: totalAmount,
        method: selectedMethod,
        cashReceived: cashReceived,
        splitCash: splitCash,
        splitUpi: splitUpi,
      );

  double get effectiveUpiAmount => PaymentService.getEffectiveUpiAmount(
        method: selectedMethod,
        invoiceTotal: totalAmount,
        splitUpi: splitUpi,
      );

  Map<String, dynamic> get paymentDetailsJson =>
      PaymentService.buildPaymentDetailsJson(
        method: selectedMethod,
        invoiceTotal: totalAmount,
        cashReceived: cashReceived,
        splitCash: splitCash,
        splitUpi: splitUpi,
      );

  SplitPayment get splitPaymentModel =>
      SplitPayment.fromJson(paymentDetailsJson);

  CheckoutState copyWith({
    bool? isExpanded,
    PaymentMethod? selectedMethod,
    List<billing_cart.CartItem>? items,
    double? cashReceived,
    double? splitCash,
    double? splitUpi,
  }) {
    return CheckoutState(
      isExpanded: isExpanded ?? this.isExpanded,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      items: items ?? this.items,
      cashReceived: cashReceived ?? this.cashReceived,
      splitCash: splitCash ?? this.splitCash,
      splitUpi: splitUpi ?? this.splitUpi,
    );
  }
}

class CheckoutViewModel extends StateNotifier<CheckoutState> {
  final Ref _ref;

  CheckoutViewModel(this._ref)
      : super(CheckoutState(items: _ref.read(cartProvider))) {
    _ref.listen<List<billing_cart.CartItem>>(cartProvider, (_, next) {
      Future.microtask(() {
        state = state.copyWith(items: next);
      });
    });
  }

  void toggleExpanded() =>
      state = state.copyWith(isExpanded: !state.isExpanded);

  void selectPaymentMethod(PaymentMethod method) {
    state = state.copyWith(
      selectedMethod: method,
      cashReceived: method == PaymentMethod.cash ? state.totalAmount : 0.0,
      splitCash: 0.0,
      splitUpi: 0.0,
    );
  }

  // Compatibility overload for string selection
  void selectPaymentMethodByString(String methodLabel) {
    final method = PaymentMethod.fromString(methodLabel);
    selectPaymentMethod(method);
  }

  void updateCashReceived(double val) {
    state = state.copyWith(cashReceived: val);
  }

  void updateSplitCash(double val) {
    state = state.copyWith(splitCash: val);
  }

  void updateSplitUpi(double val) {
    state = state.copyWith(splitUpi: val);
  }

  void resetAmounts() {
    state = state.copyWith(
      cashReceived: 0.0,
      splitCash: 0.0,
      splitUpi: 0.0,
    );
  }

  Map<String, dynamic> getCashResult(String input) {
    if (input.isEmpty) return {};

    double totalBill = state.totalAmount;
    double enteredAmount = double.tryParse(input) ?? 0.0;

    if (enteredAmount > totalBill) {
      return {
        "message":
            "Change to return: ₹${(enteredAmount - totalBill).toStringAsFixed(2)}",
        "color": const Color(0xFF2E7D32),
      };
    } else if (enteredAmount < totalBill) {
      return {
        "message":
            "Insufficient funds! ₹${(totalBill - enteredAmount).toStringAsFixed(2)} more needed.",
        "color": const Color(0xFFC62828),
      };
    } else {
      return {
        "message": "Exact amount received!",
        "color": const Color(0xFF1565C0),
      };
    }
  }
}
