import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/billing/models/cart_item_model.dart'; // Import the model
import 'package:pos_bill/features/billing/models/product_model.dart';
import 'package:pos_bill/features/billing/data/repositories/cart_repository.dart';

final CartRepository repo = CartRepository();

// class CartNotifier extends Notifier<List<CartItem>> {
//   @override
//   List<CartItem> build() {
//     return [...repo.getCart()];
//   }

//   void addToCart(String name, double price) {
//     final item = CartItem(
//       id: DateTime.now().toString(),
//       productId: product.id,
//       name: product.name,
//       price: product.price,
//       quantity: 1,
//     );
//     repo.addItem(item);
//     state = [...repo.getCart()];
//   }

//   void increaseQty(String id) {
//     repo.increaseQty(id);
//     state = [...repo.getCart()];
//   }

//   void decreaseQty(String id) {
//     repo.decreaseQty(id);
//     state = [...repo.getCart()];
//   }

//   void removeItem(String id) {
//     repo.removeItem(id);
//     state = [...repo.getCart()];
//   }

//   void clearCart() {
//     repo.clearCart();
//     state = [];
//   }

//   void setCart(List<CartItem> items) {
//     repo.clearCart();
//     for (final item in items) {
//       repo.addItem(item.copyWith());
//     }
//     state = [...repo.getCart()];
//   }

//   void addCustomItem(String name, double price) {
//     final item = CartItem(
//       name: name,
//       price: price,
//       quantity: 1,
//       id: DateTime.now().toString(),
//     );

//     repo.addItem(item);
//     state = [...repo.getCart()];
//   }

//   double get total {
//     return state.fold(0, (sum, item) => sum + (item.price * item.quantity));
//   }

//   void addProduct(ProductModel productModel) {
//     final item = CartItem(
//       id: productModel.id,
//       name: productModel.name,
//       price: productModel.price,
//       quantity: productModel.quantity,
//     );

//     repo.addItem(item);
//     state = [...repo.getCart()];
//   }
// }
class CartNotifier extends Notifier<List<CartItem>> {
  @override
  List<CartItem> build() {
    return [...repo.getCart()];
  }

  void bindToShop(String? shopId) {
    repo.bindToShop(shopId);
    state = [...repo.getCart()];
  }

  void addProduct(ProductModel product) {
    final existingIndex = state.indexWhere((e) => e.productId == product.id);

    if (existingIndex != -1) {
      repo.increaseQty(state[existingIndex].id);
    } else {
      final item = CartItem(
        id: DateTime.now().toString(), // cart row id
        productId: product.id, // ⭐ IMPORTANT
        name: product.name,
        price: product.price,
        quantity: 1,
      );

      repo.addItem(item);
    }

    state = [...repo.getCart()];
  }

  void increaseQty(String cartItemId) {
    repo.increaseQty(cartItemId);
    state = [...repo.getCart()];
  }

  void decreaseQty(String cartItemId) {
    repo.decreaseQty(cartItemId);
    state = [...repo.getCart()];
  }

  void removeItem(String cartItemId) {
    repo.removeItem(cartItemId);
    state = [...repo.getCart()];
  }

  void clearCart() {
    repo.clearCart();
    state = [];
  }

  void setCart(List<CartItem> items) {
    repo.clearCart();
    for (final item in items) {
      repo.addItem(item);
    }
    state = [...repo.getCart()];
  }

  double get total {
    return state.fold(0, (sum, item) => sum + (item.price * item.quantity));
  }
}

final cartProvider = NotifierProvider<CartNotifier, List<CartItem>>(() {
  return CartNotifier();
});
