import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../model/shop_model.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/core/services/onboarding_session.dart';
import 'package:pos_bill/core/services/employee_session.dart';

// ✅ REMOVED .autoDispose so data stays alive for the DemoUserScreen
final shopSetupViewModelProvider =
    ChangeNotifierProvider<ShopSetupViewModel>((ref) {
  return ShopSetupViewModel();
});

class ShopSetupViewModel extends ChangeNotifier {
  final SupabaseRepository _repository = SupabaseRepository();
  final List<ShopModel> _shops = [];
  List<ShopModel> get shops => _shops;
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;
  bool _loadedOnce = false;
  String? _loadedOwnerId;
  int? _maxAllowedShops;
  int? get maxAllowedShops => _maxAllowedShops;
  int get remainingShopSlots {
    final max = _maxAllowedShops;
    if (max == null) return 999;
    final remaining = max - _shops.length;
    return remaining > 0 ? remaining : 0;
  }

  ShopModel? _selectedShop;
  ShopModel? get selectedShop =>
      _selectedShop ?? (_shops.isNotEmpty ? _shops.first : null);

  // You can also add a method to change the active shop
  void selectShop(ShopModel shop) {
    _selectedShop = shop;
    notifyListeners();
  }

  bool get hasShops => _shops.isNotEmpty;

  int? _editingIndex;

  final TextEditingController nameController = TextEditingController();
  final TextEditingController addressController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController gstController = TextEditingController();

  Future<void> ensureLoaded() async {
    final ownerId = _repository.currentUser?.id ?? OnboardingSession.ownerId;

    if (ownerId == null && !EmployeeSession.isActive) {
      if (_shops.isNotEmpty || _loadedOnce) {
        _shops.clear();
        _loadedOnce = false;
        _loadedOwnerId = null;
        _maxAllowedShops = null;
        notifyListeners();
      }
      return;
    }

    if ((_loadedOnce && _loadedOwnerId == (ownerId ?? EmployeeSession.shopId)) || _isLoading) return;
    await loadAccessibleShops();
  }

  Future<void> loadShopsForCurrentOwner() async {
    await loadAccessibleShops();
  }

  Future<void> loadAccessibleShops() async {
    final user = _repository.currentUser;
    final ownerId = user?.id ?? OnboardingSession.ownerId;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final rows = await _repository.fetchAccessibleShops(ownerId: ownerId);
      if (ownerId != null && ownerId.isNotEmpty) {
        _maxAllowedShops = await _repository.fetchUserShopCountLimit(ownerId) ??
            OnboardingSession.targetShopCount;
      }

      _shops
        ..clear()
        ..addAll(rows.map(ShopModel.fromMap));

      _loadedOnce = true;
      _loadedOwnerId = ownerId ?? EmployeeSession.shopId ?? 'accessible';

      if (EmployeeSession.isActive && _shops.isNotEmpty) {
        final assigned = _shops.firstWhere(
          (s) => s.id == EmployeeSession.shopId,
          orElse: () => _shops.first,
        );
        _selectedShop = assigned;
      } else if (_shops.length == 1) {
        _selectedShop = _shops.first;
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void incrementEmployeeCount(int shopIndex) {
    if (shopIndex < 0 || shopIndex >= _shops.length) return;
    _shops[shopIndex].employeeCount++;
    final shopId = _shops[shopIndex].id;
    if (shopId != null) {
      _repository.updateShopEmployeeCount(
        shopId: shopId,
        employeeCount: _shops[shopIndex].employeeCount,
      );
    }
    notifyListeners(); // This will rebuild the UI with the new count
  }

  void prepareAdd() {
    _editingIndex = null;
    nameController.clear();
    addressController.clear();
    phoneController.clear();
    gstController.clear();
  }

  void prepareEdit(int index) {
    _editingIndex = index;
    final shop = _shops[index];
    nameController.text = shop.name;
    addressController.text = shop.address;
    phoneController.text = shop.phone;
    gstController.text = shop.gstNumber ?? '';
  }

  Future<bool> addShop() async {
    if (nameController.text.trim().isEmpty) return false;

    final ownerId = _repository.currentUser?.id ?? OnboardingSession.ownerId;
    if (ownerId == null) {
      _errorMessage = 'No authenticated user found. Please sign in again.';
      notifyListeners();
      return false;
    }

    final max = _maxAllowedShops;
    if (max != null && _shops.length >= max) {
      _errorMessage =
          'You selected $max shop${max == 1 ? '' : 's'}. Please upgrade to add more.';
      notifyListeners();
      return false;
    }

    try {
      final row = await _repository.createShop(
        ownerId: ownerId,
        name: nameController.text.trim(),
        address: addressController.text.trim(),
        phone: phoneController.text.trim(),
        gstNumber: gstController.text.trim().isEmpty
            ? null
            : gstController.text.trim(),
      );
      _loadedOwnerId = ownerId;
      _shops.add(ShopModel.fromMap(row));
      prepareAdd();
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateShop() async {
    if (_editingIndex == null || nameController.text.trim().isEmpty)
      return false;

    final current = _shops[_editingIndex!];
    if (current.id == null) return false;

    try {
      final row = await _repository.updateShop(
        shopId: current.id!,
        name: nameController.text.trim(),
        address: addressController.text.trim(),
        phone: phoneController.text.trim(),
        gstNumber: gstController.text.trim().isEmpty
            ? null
            : gstController.text.trim(),
      );
      _shops[_editingIndex!] = ShopModel.fromMap(row);
      prepareAdd();
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> removeShop(int index) async {
    if (index < 0 || index >= _shops.length) return;
    final shopId = _shops[index].id;
    try {
      if (shopId != null) {
        await _repository.deleteShop(shopId);
      }
      _shops.removeAt(index);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  // Note: We remove the manual dispose logic here because this provider
  // needs to stay alive for the lifetime of the app session.
}
