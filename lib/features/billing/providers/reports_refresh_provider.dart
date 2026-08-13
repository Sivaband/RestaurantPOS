import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';

class ReportsRefreshNotifier extends Notifier<void> {
  @override
  void build() {}

  void notifyOrderCompleted(String shopId) {
    if (shopId.isNotEmpty) {
      SupabaseRepository().invalidateReportCache(shopId);
    } else {
      SupabaseRepository().invalidateAllReportCache();
    }
    // Triggers notification to listeners
    ref.notifyListeners();
  }
}

final reportsRefreshProvider =
    NotifierProvider<ReportsRefreshNotifier, void>(() {
  return ReportsRefreshNotifier();
});
