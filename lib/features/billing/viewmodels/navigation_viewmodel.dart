import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final navigationProvider =
    StateNotifierProvider<NavigationViewModel, int>((ref) {
  return NavigationViewModel();
});

class NavigationViewModel extends StateNotifier<int> {
  static const String _keyDashboardTabIndex = 'dashboard_tab_index';

  NavigationViewModel() : super(0) {
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getInt(_keyDashboardTabIndex);
    if (stored != null) {
      state = stored;
    }
  }

  void changeIndex(int index) {
    state = index;
    SharedPreferences.getInstance().then(
      (prefs) => prefs.setInt(_keyDashboardTabIndex, index),
    );
  }
}
