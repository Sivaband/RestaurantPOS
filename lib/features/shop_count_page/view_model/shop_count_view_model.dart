import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/services/onboarding_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import '../model/shop_option_model.dart';

final shopCountViewModelProvider = ChangeNotifierProvider.autoDispose<ShopCountViewModel>((ref) {
  return ShopCountViewModel();
});

class ShopCountViewModel extends ChangeNotifier {
  final SupabaseRepository _repository = SupabaseRepository();

  String? _selectedOptionId;
  String? get selectedOptionId => _selectedOptionId;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  final List<ShopOptionModel> options = [
    ShopOptionModel(
      id: '1',
      maxShops: 1,
      icon: Icons.storefront_outlined,
      title: "1 Shop",
      subtitle: "Perfect for getting started",
      gradient: LinearGradient(
    colors: AppColors.multiStoreGradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ), 
  iconBackgroundColor:AppColors.multiStoreGradient[0],
    ),
    ShopOptionModel(
      id: '2',
      maxShops: 5,
      icon: Icons.domain_add_outlined,
      title: "2-5 Shops",
      subtitle: "Growing business",
      gradient: LinearGradient(
    colors: AppColors.teamGradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    
  ), iconBackgroundColor: AppColors.teamGradient[0],// Optional: Add background color for better visibility
    ),
    ShopOptionModel(
      id: '3',
      maxShops: 10,
      icon: Icons.business_outlined,
      title: "5-10 Shops",
      subtitle: "Enterprise level",
      gradient: LinearGradient(
    colors: AppColors.analyticsGradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
  iconBackgroundColor: AppColors.analyticsGradient[0],// Optional: Add background color for better visibility
    ),
  ];

  void selectOption(String id) {
    _selectedOptionId = id;
    _errorMessage = null;
    notifyListeners();
  }

  int? get selectedMaxShops {
    final selectedId = _selectedOptionId;
    if (selectedId == null) return null;
    for (final option in options) {
      if (option.id == selectedId) {
        return option.maxShops;
      }
    }
    return null;
  }

  Future<bool> saveSelectedShopCountForCurrentUser() async {
    final shopLimit = selectedMaxShops;
    if (shopLimit == null) {
      _errorMessage = 'Please select shop count first.';
      notifyListeners();
      return false;
    }

    final userId = _repository.currentUser?.id ?? OnboardingSession.ownerId;
    if (userId == null) {
      _errorMessage = 'No authenticated user found. Please sign in again.';
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.updateUserShopCount(userId: userId, numShops: shopLimit);
      OnboardingSession.targetShopCount = shopLimit;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  bool get canContinue => _selectedOptionId != null && !_isSaving;
}