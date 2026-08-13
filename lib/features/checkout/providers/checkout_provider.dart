import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../view_models/checkout_view_model.dart';

// The provider for the state
final checkoutStateProvider =
    StateNotifierProvider<CheckoutViewModel, CheckoutState>((ref) {
      return CheckoutViewModel(ref);
    });

// Optional: A specific provider just for the expanded state if you want to optimize rebuilds
final isItemsExpandedProvider = Provider<bool>((ref) {
  return ref.watch(checkoutStateProvider).isExpanded;
});
