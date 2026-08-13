import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

class ShopSession {
  static const String _keySelectedShopId = 'shop_session_selected_shop_id';
  static const String _keySelectedShopName = 'shop_session_selected_shop_name';

  static String? selectedShopId;
  static String? selectedShopName;

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    selectedShopId = prefs.getString(_keySelectedShopId);
    selectedShopName = prefs.getString(_keySelectedShopName);
  }

  static Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (selectedShopId == null) {
      await prefs.remove(_keySelectedShopId);
    } else {
      await prefs.setString(_keySelectedShopId, selectedShopId!);
    }

    if (selectedShopName == null) {
      await prefs.remove(_keySelectedShopName);
    } else {
      await prefs.setString(_keySelectedShopName, selectedShopName!);
    }
  }

  static void setShop({String? id, String? name}) {
    selectedShopId = id;
    selectedShopName = name;
    unawaited(_persist());
  }

  static void clear() {
    selectedShopId = null;
    selectedShopName = null;
    unawaited(_persist());
  }
}
