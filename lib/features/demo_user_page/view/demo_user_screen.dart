import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // <-- ADDED THIS IMPORT
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import '../../shop_setup_page/view_model/shop_setup_view_model.dart';
import '../../shop_setup_page/model/shop_model.dart';

const String _maxShopLimitMessage =
    'You created max num of shops while you created account selected shop count. If you want further contact the Anarav software.';

class DemoUserScreen extends ConsumerWidget {
  const DemoUserScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await SupabaseRepository().signOut();
    EmployeeSession.clear();
    ShopSession.clear();
    if (context.mounted) {
      context.go('/welcome');
    }
  }

  String _formatCurrency(double value) {
    final fixed = value.toStringAsFixed(2);
    final parts = fixed.split('.');
    final integer = parts[0];
    final decimal = parts[1];
    final buffer = StringBuffer();

    for (int i = 0; i < integer.length; i++) {
      final reverseIndex = integer.length - i;
      buffer.write(integer[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write(',');
      }
    }

    return '₹${buffer.toString()}.$decimal';
  }

  Future<String> _getUserInitial() async {
    final repository = SupabaseRepository();
    final user = repository.currentUser;
    if (user == null) return 'U';

    final profile = await repository.getUserProfile(user.id);
    final fullName = profile?['full_name']?.toString().trim();
    if (fullName != null && fullName.isNotEmpty) {
      return fullName[0].toUpperCase();
    }

    final email = user.email?.trim();
    if (email != null && email.isNotEmpty) {
      return email[0].toUpperCase();
    }

    return 'U';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(shopSetupViewModelProvider).ensureLoaded();
    Future.microtask(() {
      ref.read(shopSetupViewModelProvider).ensureLoaded();
    });
    final shopViewModel = ref.watch(shopSetupViewModelProvider);
    final shops = shopViewModel.shops;
    final hasReachedShopLimit = shopViewModel.maxAllowedShops != null &&
        shopViewModel.remainingShopSlots <= 0;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0E1A),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.mainBackgroundGradient,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),

                // --- HEADER ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // --- FIX: Wrapped in Expanded to prevent overflow ---
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: SvgPicture.asset(
                              'assets/icons/storeIcon.svg',
                              width: 26,
                              height: 26,
                              colorFilter: const ColorFilter.mode(
                                  Colors.white, BlendMode.srcIn),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // --- FIX: Expanded for texts so they truncate instead of pushing ---
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RichText(
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  text: const TextSpan(
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold),
                                    children: [
                                      TextSpan(
                                          text: "Anarav ",
                                          style:
                                              TextStyle(color: Colors.white)),
                                      TextSpan(
                                          text: "POS",
                                          style: TextStyle(
                                              color: Color(0xFF8B5CF6))),
                                    ],
                                  ),
                                ),
                                const Text(
                                  "Intelligent Billing Platform",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Color(0xFF64748B), fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                // --- TITLE ---
                const Text(
                  "Select Your Shop",
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Choose a shop to start processing transactions",
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      if (hasReachedShopLimit) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(_maxShopLimitMessage),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                        return;
                      }
                      showDialog(
                        context: context,
                        builder: (_) => const _PostLoginAddShopDialog(),
                      );
                    },
                    icon: Icon(
                      hasReachedShopLimit
                          ? Icons.block_outlined
                          : Icons.add_business_outlined,
                      color: hasReachedShopLimit
                          ? const Color(0xFF64748B)
                          : const Color(0xFF8B5CF6),
                      size: 18,
                    ),
                    label: Text(
                      hasReachedShopLimit ? 'Limit Reached' : 'Add Shop',
                      style: TextStyle(
                        color: hasReachedShopLimit
                            ? const Color(0xFF64748B)
                            : const Color(0xFF8B5CF6),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.04),
                      side: BorderSide(color: Colors.white.withOpacity(0.08)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // --- SHOPS LIST ---
                Expanded(
                  child: shopViewModel.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : shops.isEmpty
                          ? const Center(
                              child: Text("No shops available.",
                                  style: TextStyle(color: Color(0xFF94A3B8))),
                            )
                          : ListView.separated(
                              physics: const BouncingScrollPhysics(),
                              itemCount: shops.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 16),
                              itemBuilder: (context, index) {
                                return _buildShopSelectionCard(
                                  context,
                                  ref: ref,
                                  shop: shops[index],
                                );
                              },
                            ),
                ),

                // --- FOOTER ---
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.0),
                  child: Center(
                    child: Text(
                      "Select a shop to access your POS dashboard",
                      style: TextStyle(color: Color(0xFF475569), fontSize: 12),
                    ),
                  ),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShopSelectionCard(BuildContext context,
      {required WidgetRef ref, required ShopModel shop}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: const Color(0xFF7A42FF).withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4)),
                      ]),
                  child: SvgPicture.asset(
                    'assets/icons/storeIcon.svg',
                    width: 26,
                    height: 26,
                    colorFilter:
                        const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              shop.name,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color:
                                      const Color(0xFF10B981).withOpacity(0.2)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                        color: Color(0xFF10B981),
                                        shape: BoxShape.circle)),
                                const SizedBox(width: 6),
                                const Text("Online",
                                    style: TextStyle(
                                        color: Color(0xFF10B981),
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          )
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              color: Color(0xFF64748B), size: 14),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              shop.address,
                              style: const TextStyle(
                                  color: Color(0xFF64748B), fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.white.withOpacity(0.05)),
          FutureBuilder<Map<String, dynamic>>(
            future: shop.id == null
                ? Future.value({'todaysSales': 0.0, 'activeOrders': 0})
                : SupabaseRepository().fetchShopMetrics(shop.id!),
            builder: (context, snapshot) {
              final data = snapshot.data ??
                  const {'todaysSales': 0.0, 'activeOrders': 0};
              final todaysSales =
                  (data['todaysSales'] as num?)?.toDouble() ?? 0;
              final activeOrders = (data['activeOrders'] as num?)?.toInt() ?? 0;

              return Padding(
                padding: const EdgeInsets.all(
                    16.0), // Reduced slightly to give more room
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // --- FIX: Expanded to prevent long currency strings from overflowing ---
                    Expanded(
                      flex: 5,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.trending_up,
                                color: Color(0xFF10B981), size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Today's Sales",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 11)),
                                const SizedBox(height: 2),
                                Text(
                                  _formatCurrency(todaysSales),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Color(0xFF10B981),
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // --- FIX: Expanded to ensure balanced spacing ---
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B5CF6).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.shopping_cart_outlined,
                                color: Color(0xFF8B5CF6), size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Active Orders",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 11)),
                                const SizedBox(height: 2),
                                Text(
                                  '$activeOrders',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Color(0xFF8B5CF6),
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        ShopSession.setShop(id: shop.id, name: shop.name);
                        ref.read(shopSetupViewModelProvider).selectShop(shop);
                        context.go('/billing-home?tab=billing', extra: {
                          'shopId': shop.id,
                          'shopName': shop.name,
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: Colors.white.withOpacity(0.05)),
                        ),
                        child: const Icon(Icons.chevron_right,
                            color: Color(0xFF94A3B8), size: 20),
                      ),
                    ),
                  ],
                ),
              );
            },
          )
        ],
      ),
    );
  }
}

class _PostLoginAddShopDialog extends ConsumerStatefulWidget {
  const _PostLoginAddShopDialog();

  @override
  ConsumerState<_PostLoginAddShopDialog> createState() =>
      _PostLoginAddShopDialogState();
}

class _PostLoginAddShopDialogState
    extends ConsumerState<_PostLoginAddShopDialog> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _gstController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _gstController.dispose();
    super.dispose();
  }

  Future<void> _saveShop() async {
    final vm = ref.read(shopSetupViewModelProvider);
    final hasReachedShopLimit =
        vm.maxAllowedShops != null && vm.remainingShopSlots <= 0;
    if (hasReachedShopLimit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(_maxShopLimitMessage),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shop name is required.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    // Optional: Add a check before saving to make sure they typed exactly 10 digits
    if (_phoneController.text.trim().isNotEmpty &&
        _phoneController.text.trim().length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Phone number must be exactly 10 digits.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    vm.prepareAdd();
    vm.nameController.text = _nameController.text.trim();
    vm.addressController.text = _addressController.text.trim();
    vm.phoneController.text = _phoneController.text.trim();
    vm.gstController.text = _gstController.text.trim();

    setState(() => _isSubmitting = true);
    final added = await vm.addShop();
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (added) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shop added successfully.'),
          backgroundColor: Colors.green,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(vm.errorMessage ?? 'Failed to add shop.'),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  InputDecoration _decoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
      prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 18),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF8B5CF6)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Add Shop',
        style: TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width:
            420, // Flutter Dialogs constrain this safely, no overflow here usually.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                style: const TextStyle(color: Color(0xFF1E293B)),
                decoration: _decoration('Shop Name', Icons.storefront_outlined),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressController,
                style: const TextStyle(color: Color(0xFF1E293B)),
                decoration: _decoration('Address', Icons.location_on_outlined),
              ),
              const SizedBox(height: 12),

              // --- UPDATED TEXTFIELD FOR PHONE NUMBER ---
              TextField(
                controller: _phoneController,
                style: const TextStyle(color: Color(0xFF1E293B)),
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly, // Only allows numbers
                  LengthLimitingTextInputFormatter(
                      10), // Limits to 10 characters max
                ],
                decoration: _decoration('Phone Number', Icons.phone_outlined),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _gstController,
                style: const TextStyle(color: Color(0xFF1E293B)),
                decoration: _decoration(
                    'GST Number (Optional)', Icons.description_outlined),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _saveShop,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B5CF6),
            foregroundColor: Colors.white,
          ),
          child: Text(_isSubmitting ? 'Adding...' : 'Add Shop'),
        ),
      ],
    );
  }
}
