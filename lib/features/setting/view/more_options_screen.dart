import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_bill/core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';
import '../providers/options_provider.dart';
import 'widgets/menu_section_card.dart';

class MoreOptionsScreen extends ConsumerWidget {
  const MoreOptionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(optionsViewModelProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        backgroundColor: AppColors.glassWhite,
        toolbarHeight: 80,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "More Options",
              style: TextStyle(
                color: AppColors.primaryPurple,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            Text(
              "${ShopSession.selectedShopName ?? 'Selected Shop'} • ${EmployeeSession.isActive ? (EmployeeSession.employeeRole != null ? '${EmployeeSession.employeeRole![0].toUpperCase()}${EmployeeSession.employeeRole!.substring(1)}' : 'Employee') : 'Owner'}",
              style: const TextStyle(
                color: AppColors.bgDarkNavy,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader("Management"),
            MenuSectionCard(
                options: viewModel.getManagementOptions(context, ref)),

            const SizedBox(height: 20),
            _sectionHeader("Reports & Finance"),
            MenuSectionCard(options: viewModel.getFinanceOptions(context)),

            const SizedBox(height: 20),
            _sectionHeader("General"),
            MenuSectionCard(options: viewModel.getGeneralOptions(context)),

            const SizedBox(height: 30),

            if (EmployeeSession.canDeleteShops) ...[
              _buildDeleteShopButton(context, ref),
              const SizedBox(height: 12),
            ],
            _buildLogoutButton(context, ref),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFF8E99A8),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  // --- DELETE BUTTON UI ---
  Widget _buildDeleteShopButton(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () => _showDeleteConfirmation(context, ref), // Opens the dialog
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.redAccent),
        ),
        child: const Center(
          child: Text(
            "Delete Shop",
            style: TextStyle(
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () async {
        ref.read(cartProvider.notifier).bindToShop(null);
        await SupabaseRepository().signOut();
        EmployeeSession.clear();
        ShopSession.clear();
        if (context.mounted) {
          context.go('/welcome');
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.withOpacity(0.1)),
        ),
        child: const Center(
          child: Text(
            "Logout",
            style: TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }

  // --- DELETE CONFIRMATION & DB CALL ---
  Future<void> _showDeleteConfirmation(
      BuildContext context, WidgetRef ref) async {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        bool isDeleting = false;

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.red, size: 28),
                  SizedBox(width: 8),
                  Text("Delete Shop",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: const Text(
                "Are you sure you want to delete this shop? This action cannot be undone and all products, orders, and data will be permanently lost.",
                style: TextStyle(color: Color(0xFF475569)),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isDeleting ? null : () => Navigator.pop(dialogContext),
                  child: const Text("Cancel",
                      style: TextStyle(color: Color(0xFF64748B))),
                ),
                ElevatedButton(
                  onPressed: isDeleting
                      ? null
                      : () async {
                          setState(
                              () => isDeleting = true); // Shows loading spinner
                          final shopId = ShopSession.selectedShopId;

                          if (shopId != null) {
                            try {
                              // 1. Calls YOUR existing database function!
                              await SupabaseRepository().deleteShop(shopId);
                              ref.read(cartProvider.notifier).bindToShop(null);
                              ShopSession.clear();

                              if (context.mounted) {
                                Navigator.pop(dialogContext); // Close dialog
                                // 3. Sends user back to the screen where they select a shop
                                context.go('/shops');
                              }
                            } catch (e) {
                              setState(() => isDeleting = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to delete shop: $e'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: isDeleting
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text("Delete"),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
