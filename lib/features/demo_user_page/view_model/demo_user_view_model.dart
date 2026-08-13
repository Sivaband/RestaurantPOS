import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../model/demo_shop_model.dart';

final demoUserViewModelProvider =
    ChangeNotifierProvider.autoDispose<DemoUserViewModel>((ref) {
  return DemoUserViewModel();
});

class DemoUserViewModel extends ChangeNotifier {
  final List<DemoShopModel> _shops = [
    DemoShopModel(
      id: '1',
      name: 'Ravi Mart Nellore',
      address: 'MG Road, Nellore, Andhra Pradesh...',
      todaysSales: '₹12,450',
      activeOrders: 5,
    ),
    DemoShopModel(
      id: '2',
      name: 'Ravi Mart Kovur',
      address: 'Main Street, Kovur, Andhra Pradesh...',
      todaysSales: '₹8,320',
      activeOrders: 3,
    ),
    DemoShopModel(
      id: '3',
      name: 'Ravi Mart Gudur',
      address: 'Railway Station Road, Gudur, Andhr...',
      todaysSales: '₹15,780',
      activeOrders: 7,
    ),
  ];

  List<DemoShopModel> get shops => _shops;
  void deleteShop(String id) {
    _shops.removeWhere((shop) => shop.id == id);

    // CRITICAL: This notifies the UI to rebuild
    notifyListeners();
  }

  void onShopSelected(BuildContext context, DemoShopModel shop) {
    print("Navigating to dashboard for: ${shop.name}");
    // Add navigation to the actual POS dashboard here later
  }

  void onLogoutPressed(BuildContext context) {
    // Navigate back to the Sign In screen
    Navigator.pop(context);
  }
}
