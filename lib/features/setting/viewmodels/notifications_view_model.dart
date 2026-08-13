import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/setting/models/notifications_model.dart';

// The Provider
final notificationProvider =
    StateNotifierProvider<NotificationViewModel, List<StockNotification>>(
        (ref) {
  return NotificationViewModel();
});

class NotificationViewModel extends StateNotifier<List<StockNotification>> {
  NotificationViewModel() : super([]) {
    _loadInitialNotifications();
  }

  void _loadInitialNotifications() {
    // Mocking data for a POS system
    state = [
      StockNotification(
        id: '1',
        title: 'Low Stock Warning',
        message: 'Milk (1L) is below 10 units.',
        type: NotificationType.lowStock,
        timestamp: DateTime.now(),
      ),
      StockNotification(
        id: '2',
        title: 'Out of Stock Alert',
        message: 'Organic Eggs are completely sold out.',
        type: NotificationType.outOfStock,
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      StockNotification(
        id: '3',
        title: 'New Stock Added',
        message: '50 units of Whole Wheat Bread added.',
        type: NotificationType.newStock,
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];
  }
}
