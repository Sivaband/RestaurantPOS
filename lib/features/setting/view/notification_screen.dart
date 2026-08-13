import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/setting/models/notifications_model.dart';
import 'package:pos_bill/features/setting/viewmodels/notifications_view_model.dart';

class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Notifications'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
      ),
      body: notifications.isEmpty
          ? const Center(child: Text('No notifications yet'))
          : ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const Divider(),
              itemBuilder: (context, index) {
                final item = notifications[index];
                return ListTile(
                  leading: _getIcon(item.type),
                  title: Text(item.title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(item.message),
                  trailing: Text(
                    "${item.timestamp.hour}:${item.timestamp.minute}",
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                );
              },
            ),
    );
  }

  Widget _getIcon(NotificationType type) {
    switch (type) {
      case NotificationType.lowStock:
        return const CircleAvatar(
            backgroundColor: Colors.orange,
            child: Icon(Icons.warning, color: Colors.white));
      case NotificationType.outOfStock:
        return const CircleAvatar(
            backgroundColor: Colors.red,
            child: Icon(Icons.error, color: Colors.white));
      case NotificationType.newStock:
        return const CircleAvatar(
            backgroundColor: Colors.green,
            child: Icon(Icons.add_shopping_cart, color: Colors.white));
      case NotificationType.stockTransfer:
        return const CircleAvatar(
            backgroundColor: Colors.blue,
            child: Icon(Icons.local_shipping, color: Colors.white));
    }
  }
}
