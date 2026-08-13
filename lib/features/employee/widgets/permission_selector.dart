import 'package:flutter/material.dart';
import 'package:pos_bill/core/design_tokens/app_colors.dart';

class PermissionSelector extends StatelessWidget {
  final Map<String, bool> permissions;
  final ValueChanged<Map<String, bool>> onChanged;
  final VoidCallback? onResetToDefault;

  const PermissionSelector({
    super.key,
    required this.permissions,
    required this.onChanged,
    this.onResetToDefault,
  });

  static final Map<String, String> _permissionLabels = {
    'billing': 'Billing & Checkout',
    'customers': 'Customer Management',
    'orders': 'Order History',
    'print_receipt': 'Print Receipt',
    'reprint_receipt': 'Reprint Receipt',
    'hold_bills': 'Hold & Park Bills',
    'products': 'Products & Categories',
    'reports': 'Reports & Analytics',
    'expenses': 'Expense Management',
    'inventory': 'Inventory Tracking',
    'employees': 'Employee Management',
    'settings': 'App Settings',
    'shops': 'Shop Management',
    'business_config': 'Business Config',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Permissions',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (onResetToDefault != null)
              TextButton.icon(
                onPressed: onResetToDefault,
                icon: const Icon(Icons.refresh_rounded, size: 16, color: AppColors.primary),
                label: const Text(
                  'Reset to Template',
                  style: TextStyle(color: AppColors.primary, fontSize: 13),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            children: _permissionLabels.entries.map((entry) {
              final isChecked = permissions[entry.key] ?? false;
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: AppColors.primary,
                checkColor: Colors.black,
                title: Text(
                  entry.value,
                  style: TextStyle(
                    color: isChecked ? Colors.white : Colors.white60,
                    fontSize: 13.5,
                    fontWeight: isChecked ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                value: isChecked,
                onChanged: (val) {
                  final updated = Map<String, bool>.from(permissions);
                  updated[entry.key] = val ?? false;
                  onChanged(updated);
                },
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
