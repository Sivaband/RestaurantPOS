import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/billing/data/repositories/billing_repository.dart';
import 'package:pos_bill/features/billing/models/product_model.dart';

final billingRepositoryProvider = Provider((ref) => BillingRepository());

final billingViewModelProvider =
    StateNotifierProvider<BillingViewModel, List<ProductModel>>((ref) {
  final repo = ref.read(billingRepositoryProvider);

  return BillingViewModel(repo);
});

class BillingViewModel extends StateNotifier<List<ProductModel>> {
  final BillingRepository repo;

  BillingViewModel(this.repo) : super([]) {
    loadProducts();
  }

  void loadProducts() {
    state = repo.fetchProducts();
  }

  void deleteProduct(int index) {
    final updated = [...state];
    updated.removeAt(index);
    state = updated;
  }

  /// ADD PRODUCT
  void addProduct(ProductModel product) {
    state = [...state, product];
    
  }
}
