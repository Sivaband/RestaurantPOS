import 'package:pos_bill/features/billing/models/cart_item_model.dart';


class CartRepository {
  // This is your in-memory cart storage.
  // If you ever want to save the cart to a database (like Hive or SQLite) later, you do it here.
  final List<CartItem> _cartItems = [];
  String? _cartShopId;

  String? get cartShopId => _cartShopId;

  // Ensure cart is scoped to one active shop at a time.
  void bindToShop(String? shopId) {
    if (_cartShopId == shopId) return;
    _cartItems.clear();
    _cartShopId = shopId;
  }

  // Get the current cart list
  List<CartItem> getCart() {
    return _cartItems;
  }

  // Add an item (or increase quantity if it's already there)
  void addItem(CartItem item) {
    final index = _cartItems.indexWhere((element) => element.id == item.id);

    if (index != -1) {
      // Item already exists, just bump the quantity
      _cartItems[index] = _cartItems[index].copyWith(
        quantity: _cartItems[index].quantity + 1,
      );
    } else {
      // New item, add to list
      _cartItems.add(item);
    }
  }

  // Remove an item completely
  void removeItem(String id) {
    _cartItems.removeWhere((item) => item.id == id);
  }

  // Increase quantity (+)
  void increaseQty(String id) {
    final index = _cartItems.indexWhere((item) => item.id == id);
    if (index != -1) {
      _cartItems[index] = _cartItems[index].copyWith(
        quantity: _cartItems[index].quantity + 1,
      );
    }
  }

  // Decrease quantity (-)
  void decreaseQty(String id) {
    final index = _cartItems.indexWhere((item) => item.id == id);
    if (index != -1) {
      if (_cartItems[index].quantity > 1) {
        // Decrease by 1
        _cartItems[index] = _cartItems[index].copyWith(
          quantity: _cartItems[index].quantity - 1,
        );
      } else {
        // If it's at 1 and they press '-', remove it from the cart entirely
        removeItem(id);
      }
    }
  }

  // Empty the entire cart
  void clearCart() {
    _cartItems.clear();
  }

  // Calculate the total price
  double total() {
    return _cartItems.fold(
        0, (sum, item) => sum + (item.price * item.quantity));
  }
}
