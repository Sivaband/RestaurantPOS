import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✅ Required for 10-digit validation
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import '../../../core/design_tokens/app_colors.dart';
import '../view_model/shop_setup_view_model.dart';
import '../model/shop_model.dart';

class ShopSetupScreen extends ConsumerWidget {
  const ShopSetupScreen({Key? key}) : super(key: key);

  void _showAddShopSheet(BuildContext context, WidgetRef ref) {
    ref.read(shopSetupViewModelProvider).prepareAdd();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => const _AddShopBottomSheet(),
    );
  }

  void _showEditShopSheet(BuildContext context, WidgetRef ref, int index) {
    ref.read(shopSetupViewModelProvider).prepareEdit(index);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => const _EditShopBottomSheet(),
    );
  }

  void _showDeleteConfirmation(BuildContext context, ShopSetupViewModel viewModel, int index) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1B1D2E), 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            "Delete Shop", 
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)
          ),
          content: const Text(
            "Are you sure you want to delete this shop? This action cannot be undone.", 
            style: TextStyle(color: Color(0xFF94A3B8))
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel", style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              onPressed: () async {
                await viewModel.removeShop(index); 
                Navigator.pop(dialogContext); 
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.withOpacity(0.15),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Delete", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSlowAnimation({
    required Duration duration,
    required double delay,
    required Offset offset,
    required Widget child,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Interval(delay, 1.0, curve: Curves.easeOutExpo),
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(offset.dx * (1.0 - value), offset.dy * (1.0 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(shopSetupViewModelProvider).ensureLoaded();
    final viewModel = ref.watch(shopSetupViewModelProvider);
    const Duration animDuration = Duration(milliseconds: 1800);

    if (viewModel.errorMessage != null && viewModel.errorMessage!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(viewModel.errorMessage!), backgroundColor: Colors.redAccent),
        );
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0D0E1A),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.mainBackgroundGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Column(
              children: [
                _buildSlowAnimation(
                  duration: animDuration, delay: 0.0, offset: const Offset(0, -100),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SvgPicture.asset(
                          'assets/icons/storeIcon.svg', width: 28, height: 28,
                          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                        ),
                      ),
                      const SizedBox(width: 16),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                          children: [
                            TextSpan(text: "Anarav ", style: TextStyle(color: Colors.white)),
                            TextSpan(text: "POS", style: TextStyle(color: Color(0xFF8B5CF6))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                _buildSlowAnimation(
                  duration: animDuration, delay: 0.1, offset: const Offset(0, -40),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      4, (index) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        height: 6, width: index < 3 ? 24 : 16,
                        decoration: BoxDecoration(
                          color: index < 3 ? const Color(0xFF8B5CF6) : const Color(0xFF475569).withOpacity(0.5),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                _buildSlowAnimation(
                  duration: animDuration, delay: 0.25, offset: const Offset(-150, 0),
                  child: Column(
                    children: [
                      const Text("Add your shops", style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                      if (viewModel.maxAllowedShops != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          "Plan limit: up to ${viewModel.maxAllowedShops} shop${viewModel.maxAllowedShops == 1 ? '' : 's'}",
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                        ),
                      ],
                      if (viewModel.hasShops) ...[
                        const SizedBox(height: 8),
                        Text(
                          viewModel.remainingShopSlots > 0
                              ? "You can add ${viewModel.remainingShopSlots} more shop${viewModel.remainingShopSlots == 1 ? '' : 's'}"
                              : "You've reached your selected shop limit",
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                        ),
                      ]
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                _buildSlowAnimation(
                  duration: animDuration, delay: 0.45, offset: const Offset(0, 80),
                  child: viewModel.isLoading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 60),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : viewModel.hasShops
                          ? _buildShopList(context, ref, viewModel)
                          : _buildEmptyState(context, ref),
                ),

                const SizedBox(height: 32),

                _buildSlowAnimation(
                  duration: animDuration, delay: 0.6, offset: const Offset(0, 40),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () => context.pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.08),
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            child: const Text(
                              "Back",
                              style: TextStyle(color: Color(0xFFA5A9B8), fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF8B5CF6).withOpacity(0.3),
                                blurRadius: 15,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: () {
                              if (viewModel.hasShops) {
                                context.push('/employee-setup');
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Please add at least one shop"), backgroundColor: Colors.redAccent),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "Continue",
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_forward, color: Colors.white, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text("Step 3 of 4", style: TextStyle(color: Color(0xFF475569), fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, WidgetRef ref) {
    final isEmployee = EmployeeSession.isActive && !EmployeeSession.isOwner;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Column(
          children: [
            SvgPicture.asset(
              'assets/icons/storeIcon.svg', width: 48, height: 48,
              colorFilter: const ColorFilter.mode(Color(0xFF475569), BlendMode.srcIn),
            ),
            const SizedBox(height: 16),
            Text(
              isEmployee ? "No Shop Assigned" : "No shops added yet",
              style: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              isEmployee
                  ? "Please contact your shop administrator to assign you to a shop."
                  : "Add your first shop to start managing billing and inventory.",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
            if (!isEmployee) ...[
              const SizedBox(height: 24),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ElevatedButton.icon(
                  onPressed: () => _showAddShopSheet(context, ref),
                  icon: const Icon(Icons.add, size: 18, color: Colors.white),
                  label: const Text("Add Your First Shop", style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent, shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildShopList(BuildContext context, WidgetRef ref, ShopSetupViewModel viewModel) {
    final canAddMore = viewModel.remainingShopSlots > 0;

    return Column(
      children: [
        ...viewModel.shops.asMap().entries.map((entry) {
          int index = entry.key;
          ShopModel shop = entry.value;
          return _buildShopCard(
            shop: shop,
            onEdit: () => _showEditShopSheet(context, ref, index),
            onDelete: () => _showDeleteConfirmation(context, viewModel, index),
          );
        }).toList(),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: canAddMore
              ? () => _showAddShopSheet(context, ref)
              : () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        viewModel.maxAllowedShops == null
                            ? 'Unable to determine shop limit right now.'
                            : 'You selected ${viewModel.maxAllowedShops} shop${viewModel.maxAllowedShops == 1 ? '' : 's'} for this account.',
                      ),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                },
          child: Container(
            width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.03),
              border: Border.all(color: Colors.white.withOpacity(0.1), style: BorderStyle.solid),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  canAddMore ? Icons.add : Icons.lock_outline,
                  color: const Color(0xFF94A3B8),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  canAddMore ? "Add Another Shop" : "Shop Limit Reached",
                  style: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildShopCard({required ShopModel shop, required VoidCallback onEdit, required VoidCallback onDelete}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SvgPicture.asset(
              'assets/icons/storeIcon.svg', 
              width: 24,
              height: 24,
              colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(shop.name, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, color: Color(0xFF94A3B8), size: 14),
                    const SizedBox(width: 4),
                    Expanded(child: Text(shop.address, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.phone_outlined, color: Color(0xFF94A3B8), size: 14),
                    const SizedBox(width: 4),
                    Text(shop.phone, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: Color(0xFF6366F1), size: 20),
                onPressed: onEdit,
                constraints: const BoxConstraints(), padding: const EdgeInsets.all(8),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                onPressed: onDelete,
                constraints: const BoxConstraints(), padding: const EdgeInsets.all(8),
              ),
            ],
          )
        ],
      ),
    );
  }
}

// -------------------------------------------------------------
// DARK THEME BOTTOM SHEET (Add Shop)
// -------------------------------------------------------------
class _AddShopBottomSheet extends ConsumerStatefulWidget {
  const _AddShopBottomSheet({Key? key}) : super(key: key);

  @override
  ConsumerState<_AddShopBottomSheet> createState() => _AddShopBottomSheetState();
}

class _AddShopBottomSheetState extends ConsumerState<_AddShopBottomSheet> {
  // ✅ Error States
  bool _hasNameError = false;
  bool _hasAddressError = false;
  bool _hasPhoneError = false;

  late ShopSetupViewModel _vm;

  // Listeners to clear red borders on typing
  void _nameListener() { if (_hasNameError) setState(() => _hasNameError = false); }
  void _addressListener() { if (_hasAddressError) setState(() => _hasAddressError = false); }
  void _phoneListener() { if (_hasPhoneError) setState(() => _hasPhoneError = false); }

  @override
  void initState() {
    super.initState();
    _vm = ref.read(shopSetupViewModelProvider);
    _vm.nameController.addListener(_nameListener);
    _vm.addressController.addListener(_addressListener);
    _vm.phoneController.addListener(_phoneListener);
  }

  @override
  void dispose() {
    _vm.nameController.removeListener(_nameListener);
    _vm.addressController.removeListener(_addressListener);
    _vm.phoneController.removeListener(_phoneListener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF161828),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Add Shop", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  Container(
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
                    child: IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white54, size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildField(
                label: "SHOP NAME", hint: "Ravi Mart", icon: Icons.storefront_outlined, 
                controller: _vm.nameController, hasError: _hasNameError, errorMessage: "Shop Name is required",
              ),
              const SizedBox(height: 20),
              _buildField(
                label: "ADDRESS", hint: "MG Road, Nellore", icon: Icons.location_on_outlined, 
                controller: _vm.addressController, hasError: _hasAddressError, errorMessage: "Address is required",
              ),
              const SizedBox(height: 20),
              _buildField(
                label: "PHONE", hint: "98765 43210", icon: Icons.phone_outlined, 
                controller: _vm.phoneController, keyboardType: TextInputType.phone,
                hasError: _hasPhoneError, errorMessage: "Enter a valid 10-digit number",
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              ),
              const SizedBox(height: 20),
              _buildField(
                label: "GST NUMBER (OPTIONAL)", hint: "22AAAAA0000A1Z5", icon: Icons.description_outlined, 
                controller: _vm.gstController, hasError: false, errorMessage: "", // Optional, no error
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white.withOpacity(0.1)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                      ),
                      child: const Text("Cancel", style: TextStyle(color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: const Color(0xFF7A42FF).withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4))],
                      ),
                      child: ElevatedButton(
                        onPressed: () async {
                          // ✅ Validate Fields
                          bool hasError = false;
                          if (_vm.nameController.text.trim().isEmpty) { _hasNameError = true; hasError = true; }
                          if (_vm.addressController.text.trim().isEmpty) { _hasAddressError = true; hasError = true; }
                          if (_vm.phoneController.text.length != 10) { _hasPhoneError = true; hasError = true; }

                          if (hasError) {
                            setState(() {}); 
                            return; // Stop and show red borders
                          }

                          if (await _vm.addShop()) {
                            Navigator.pop(context);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(_vm.errorMessage ?? 'Unable to add shop'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, padding: const EdgeInsets.symmetric(vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                        child: const Text("Add Shop", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label, required String hint, required IconData icon, 
    TextEditingController? controller, List<TextInputFormatter>? inputFormatters, TextInputType? keyboardType,
    required bool hasError, required String errorMessage,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1B1D2E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: hasError ? Colors.redAccent : Colors.white.withOpacity(0.05), width: 1.5),
          ),
          child: TextField(
            controller: controller,
            inputFormatters: inputFormatters,
            keyboardType: keyboardType,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: hint, hintStyle: const TextStyle(color: Color(0xFF475569), fontSize: 14),
              prefixIcon: Icon(icon, color: const Color(0xFF475569), size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 18),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 8.0, left: 4.0),
            child: Text(errorMessage, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ),
      ],
    );
  }
}

// -------------------------------------------------------------
// LIGHT THEME BOTTOM SHEET (Edit Shop)
// -------------------------------------------------------------
class _EditShopBottomSheet extends ConsumerStatefulWidget {
  const _EditShopBottomSheet({Key? key}) : super(key: key);

  @override
  ConsumerState<_EditShopBottomSheet> createState() => _EditShopBottomSheetState();
}

class _EditShopBottomSheetState extends ConsumerState<_EditShopBottomSheet> {
  // ✅ Error States
  bool _hasNameError = false;
  bool _hasAddressError = false;
  bool _hasPhoneError = false;

  late ShopSetupViewModel _vm;

  void _nameListener() { if (_hasNameError) setState(() => _hasNameError = false); }
  void _addressListener() { if (_hasAddressError) setState(() => _hasAddressError = false); }
  void _phoneListener() { if (_hasPhoneError) setState(() => _hasPhoneError = false); }

  @override
  void initState() {
    super.initState();
    _vm = ref.read(shopSetupViewModelProvider);
    _vm.nameController.addListener(_nameListener);
    _vm.addressController.addListener(_addressListener);
    _vm.phoneController.addListener(_phoneListener);
  }

  @override
  void dispose() {
    _vm.nameController.removeListener(_nameListener);
    _vm.addressController.removeListener(_addressListener);
    _vm.phoneController.removeListener(_phoneListener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Edit Shop", style: TextStyle(color: Color(0xFF1E293B), fontSize: 20, fontWeight: FontWeight.w700)),
                  Container(
                    decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
                    child: IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Color(0xFF64748B), size: 20),
                    ),
                  ),
                ],
              ),
              const Divider(color: Color(0xFFF1F5F9), height: 32, thickness: 1),

              _buildLightField(
                label: "Shop Name", hint: "RAVI", icon: Icons.storefront_outlined, 
                controller: _vm.nameController, hasError: _hasNameError, errorMessage: "Shop Name is required"
              ),
              const SizedBox(height: 16),
              _buildLightField(
                label: "Address", hint: "NELLORE", icon: Icons.location_on_outlined, 
                controller: _vm.addressController, hasError: _hasAddressError, errorMessage: "Address is required"
              ),
              const SizedBox(height: 16),
              _buildLightField(
                label: "Phone", hint: "98765 43210", icon: Icons.phone_outlined, 
                controller: _vm.phoneController, keyboardType: TextInputType.phone,
                hasError: _hasPhoneError, errorMessage: "Enter a valid 10-digit number",
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              ),
              const SizedBox(height: 16),
              _buildLightField(
                label: "GST Number (Optional)", hint: "ASDFT54678", icon: Icons.description_outlined, 
                controller: _vm.gstController, hasError: false, errorMessage: ""
              ),

              const SizedBox(height: 32),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                      ),
                      child: const Text("Cancel", style: TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        // ✅ Validate Fields
                        bool hasError = false;
                        if (_vm.nameController.text.trim().isEmpty) { _hasNameError = true; hasError = true; }
                        if (_vm.addressController.text.trim().isEmpty) { _hasAddressError = true; hasError = true; }
                        if (_vm.phoneController.text.length != 10) { _hasPhoneError = true; hasError = true; }

                        if (hasError) {
                          setState(() {}); 
                          return; // Stop and show red borders
                        }

                        if (await _vm.updateShop()) {
                          Navigator.pop(context);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_vm.errorMessage ?? 'Unable to update shop'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      child: const Text("Update Shop", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLightField({
    required String label, required String hint, required IconData icon, 
    TextEditingController? controller, List<TextInputFormatter>? inputFormatters, TextInputType? keyboardType,
    required bool hasError, required String errorMessage,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          inputFormatters: inputFormatters,
          keyboardType: keyboardType,
          style: const TextStyle(color: Color(0xFF1E293B)),
          decoration: InputDecoration(
            hintText: hint, hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
            prefixIcon: Icon(icon, color: const Color(0xFF94A3B8), size: 20),
            filled: true, fillColor: const Color(0xFFF8FAFC),
            // ✅ Apply red border for Light Theme if hasError is true
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), 
              borderSide: hasError ? const BorderSide(color: Colors.redAccent, width: 1.5) : BorderSide.none
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), 
              borderSide: BorderSide(color: hasError ? Colors.redAccent : const Color(0xFF6366F1), width: 1.5)
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6.0, left: 4.0),
            child: Text(errorMessage, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ),
      ],
    );
  }
}