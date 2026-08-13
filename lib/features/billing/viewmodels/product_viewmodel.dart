import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/features/domain/product_model.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';
import 'package:pos_bill/features/items/services/item_service.dart';

final productViewModelProvider =
    StateNotifierProvider.autoDispose<ProductViewModel, List<ProductModel>>(
        (ref) {
  return ProductViewModel(ref);
});

class ProductViewModel extends StateNotifier<List<ProductModel>> {
  final Ref ref;
  Timer? _timer;

  ProductViewModel(this.ref) : super([]) {
    loadProducts();
    _startShiftDetectionTimer();
  }

  String _searchQuery = "";
  String _statusFilter = "All"; // "All", "Active", "Inactive"
  bool _isLoading = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startShiftDetectionTimer() {
    _timer = Timer.periodic(const Duration(seconds: 30), (timer) {
      ref.read(settingsProvider.notifier).checkAndAutoDetectShift();
    });
  }

  String? getAutoDetectedShiftId() {
    return ref.read(settingsProvider.notifier).getAutoDetectedShiftId();
  }

  bool get isLoading => _isLoading;
  String get statusFilter => _statusFilter;

  String? get _activeShopId =>
      EmployeeSession.shopId ?? ShopSession.selectedShopId;

  List<ProductModel> get activeProducts =>
      state.where((p) => p.isActive).toList();
  List<ProductModel> get inactiveProducts =>
      state.where((p) => !p.isActive).toList();

  /// Billing screen products - strictly active items only across all modes.
  List<ProductModel> get billingProducts => filteredProducts;

  List<ProductModel> get filteredProducts {
    final settings = ref.read(settingsProvider);
    // Rule: Inactive items must NOT appear in Billing Screen
    List<ProductModel> list =
        state.where((product) => product.isActive).toList();

    if (settings.businessType == 'restaurant' && settings.enableShiftMenu) {
      final activeShiftId = settings.manualShiftOverride
          ? settings.currentActiveShiftId
          : getAutoDetectedShiftId();

      if (activeShiftId != null && activeShiftId.isNotEmpty) {
        list = list.where((product) {
          return product.availableAllDay ||
              product.shiftIds.contains(activeShiftId);
        }).toList();
      }
    }

    if (_searchQuery.isNotEmpty) {
      final searchLower = _searchQuery.toLowerCase();
      list = list.where((product) {
        return product.name.toLowerCase().contains(searchLower) ||
            product.id.toLowerCase().contains(searchLower) ||
            product.barcode.toLowerCase().contains(searchLower) ||
            product.category.toLowerCase().contains(searchLower);
      }).toList();
    }

    if (settings.businessType == 'restaurant') {
      list.sort((a, b) {
        final catCompare =
            a.category.toLowerCase().compareTo(b.category.toLowerCase());
        if (catCompare != 0) return catCompare;

        final orderCompare = a.displayOrder.compareTo(b.displayOrder);
        if (orderCompare != 0) return orderCompare;

        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } else {
      list.sort((a, b) {
        final catCompare =
            a.category.toLowerCase().compareTo(b.category.toLowerCase());
        if (catCompare != 0) return catCompare;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }

    return list;
  }

  /// Products screen items management view - displays both Active and Inactive items.
  List<ProductModel> get managementProducts => allManagementProducts;

  List<ProductModel> get allManagementProducts {
    List<ProductModel> list = state;

    if (_statusFilter == 'Active') {
      list = list.where((p) => p.isActive).toList();
    } else if (_statusFilter == 'Inactive') {
      list = list.where((p) => !p.isActive).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final searchLower = _searchQuery.toLowerCase();
      list = list.where((product) {
        return product.name.toLowerCase().contains(searchLower) ||
            product.id.toLowerCase().contains(searchLower) ||
            product.barcode.toLowerCase().contains(searchLower) ||
            product.category.toLowerCase().contains(searchLower);
      }).toList();
    }

    final settings = ref.read(settingsProvider);
    if (settings.businessType == 'restaurant') {
      list.sort((a, b) {
        final catCompare =
            a.category.toLowerCase().compareTo(b.category.toLowerCase());
        if (catCompare != 0) return catCompare;

        final orderCompare = a.displayOrder.compareTo(b.displayOrder);
        if (orderCompare != 0) return orderCompare;

        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    } else {
      list.sort((a, b) {
        final catCompare =
            a.category.toLowerCase().compareTo(b.category.toLowerCase());
        if (catCompare != 0) return catCompare;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }

    return list;
  }

  void updateSearchQuery(String query) {
    _searchQuery = query;
    state = [...state];
  }

  void setStatusFilter(String filter) {
    _statusFilter = filter;
    state = [...state];
  }

  Future<bool> toggleItemStatus(String productId, bool isActive) async {
    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) return false;

    final newStatus = isActive ? 'Active' : 'Inactive';

    // Optimistic local state update
    state = [
      for (final p in state)
        if (p.id == productId)
          p.copyWith(isActive: isActive, status: newStatus)
        else
          p,
    ];

    try {
      await ref.read(itemServiceProvider).updateItemStatus(
            shopId: shopId,
            itemId: productId,
            isActive: isActive,
          );
      return true;
    } catch (_) {
      // Revert optimistic update on failure
      state = [
        for (final p in state)
          if (p.id == productId)
            p.copyWith(
                isActive: !isActive, status: !isActive ? 'Active' : 'Inactive')
          else
            p,
      ];
      return false;
    }
  }

  void decrementStock(String productId) {
    state = [
      for (final p in state)
        if (p.id == productId)
          p.copyWith(stock: p.stock > 0 ? p.stock - 1 : 0)
        else
          p,
    ];
  }

  void incrementStock(String productId) {
    state = [
      for (final p in state)
        if (p.id == productId) p.copyWith(stock: p.stock + 1) else p,
    ];
  }

  void incrementStockBy(String productId, int quantity) {
    if (quantity <= 0) return;
    state = [
      for (final p in state)
        if (p.id == productId) p.copyWith(stock: p.stock + quantity) else p,
    ];
  }

  Future<void> addProduct(ProductModel product) async {
    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) {
      throw Exception('No shop selected.');
    }
    await ref
        .read(itemServiceProvider)
        .saveProduct(shopId: shopId, product: product, isEditMode: false);
    await loadProducts();
  }

  void deleteProduct(String id) {
    if (EmployeeSession.isActive) {
      return;
    }

    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) return;

    ProductModel? product;
    try {
      product = state.firstWhere((p) => p.id == id);
    } catch (_) {}

    ref
        .read(itemServiceProvider)
        .deleteProduct(shopId: shopId, productId: id, imageUrl: product?.image)
        .then((_) {
      state = state.where((p) => p.id != id).toList();
      loadProducts();
    });
  }

  Future<void> updateProduct(ProductModel updated) async {
    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) return;
    final saved = await ref.read(itemServiceProvider).saveProduct(
          shopId: shopId,
          product: updated,
          isEditMode: true,
        );
    state = [
      for (final p in state)
        if (p.id == saved.id) saved else p
    ];
    await loadProducts();
  }

  Future<void> saveEditedProduct(ProductModel updated) async {
    await updateProduct(updated);
  }

  Future<void> importProducts(List<ProductModel> newProducts) async {
    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) return;
    for (final product in newProducts) {
      await ref
          .read(itemServiceProvider)
          .saveProduct(shopId: shopId, product: product, isEditMode: false);
    }
    await loadProducts();
  }

  Future<void> loadProducts() async {
    final shopId = _activeShopId;
    _isLoading = true;
    state = [...state];

    if (shopId == null || shopId.isEmpty) {
      state = [];
      _isLoading = false;
      state = [...state];
      return;
    }

    try {
      final products =
          await ref.read(itemServiceProvider).fetchProductsForShop(shopId);
      state = products;
    } catch (_) {
      state = [];
    } finally {
      _isLoading = false;
      state = [...state];
    }
  }
}
