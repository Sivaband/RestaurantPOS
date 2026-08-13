import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/features/setting/view/help_and_support_screen.dart';
import 'package:pos_bill/features/setting/view/notification_screen.dart';
import 'package:pos_bill/features/setting/view/scanner_image_screen.dart';
import 'package:pos_bill/features/setting/view/usb_diagnostic_screen.dart';
import 'package:pos_bill/features/shop_setup_page/view_model/shop_setup_view_model.dart';
import '../models/menu_option.dart';
import '../view/settings_screen.dart';
import '../view/invoices_screen.dart';

class OptionsViewModel {
  // Management Group
  List<MenuOption> getManagementOptions(BuildContext context, WidgetRef ref) {
    final options = <MenuOption>[];

    if (EmployeeSession.hasPermission('settings')) {
      options.add(
        MenuOption(
          title: "Settings",
          icon: Icons.settings_outlined,
          iconBgColor: const Color(0xFFEEF0FF),
          iconColor: const Color(0xFF6A5EFF),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SettingsScreen()),
            );
          },
        ),
      );
    }

    if (EmployeeSession.hasPermission('employees')) {
      options.add(
        MenuOption(
          title: "Employees",
          icon: Icons.people_outline,
          iconBgColor: const Color(0xFFF8EFFF),
          iconColor: const Color(0xFFA74AFF),
          onTap: () {
            final vm = ref.read(shopSetupViewModelProvider);
            final String shopName = vm.selectedShop?.name ??
                (vm.shops.isNotEmpty ? vm.shops.first.name : "My Shop");

            context.push('/employee-list-screen', extra: shopName);
          },
        ),
      );
    }

    options.addAll([
      MenuOption(
        title: "Printer Diagnostics",
        icon: Icons.analytics_outlined,
        iconBgColor: const Color(0xFFE0F7FA),
        iconColor: const Color(0xFF00ACC1),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => const UsbPrinterDiagnosticScreen()),
          );
        },
      ),
      MenuOption(
        title: "Set UPI",
        icon: Icons.qr_code_2_outlined,
        iconBgColor: const Color(0xFFEFF6FF),
        iconColor: const Color(0xFF2563EB),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ScannerImageScreen()),
          );
        },
      ),
    ]);

    return options;
  }

  // Finance Group
  List<MenuOption> getFinanceOptions(BuildContext context) {
    return [
      MenuOption(
        title: "Invoices",
        icon: Icons.description_outlined,
        iconBgColor: const Color(0xFFE8F5E9),
        iconColor: const Color(0xFF4CAF50),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const TransactionHistoryScreen(),
            ),
          );
        },
      ),
      // 'Daily Closing' option removed — metrics are shown inside Daily Closing page directly.
    ];
  }

  // General Group
  List<MenuOption> getGeneralOptions(BuildContext context) {
    return [
      MenuOption(
          title: "Notifications",
          icon: Icons.notifications_none_outlined,
          iconBgColor: const Color(0xFFFCE4EC),
          iconColor: const Color(0xFFE91E63),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => const NotificationScreen()),
            );
          }),
      MenuOption(
        title: "Help & Support",
        icon: Icons.help_outline,
        iconBgColor: const Color(0xFFE0F2F1),
        iconColor: const Color(0xFF26A69A),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const HelpSupportScreen()),
          );
        },
      ),
    ];
  }
}
