import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_tokens/app_colors.dart';

import '../view_model/employee_view_model.dart';
import '../../shop_setup_page/view_model/shop_setup_view_model.dart';

class EmployeeScreen extends ConsumerWidget {
  const EmployeeScreen({Key? key}) : super(key: key);

  void _showAddEmployeeSheet(BuildContext context, WidgetRef ref, int shopIndex) {
    final shops = ref.read(shopSetupViewModelProvider).shops;
    final selectedShopName = shops[shopIndex].name;
    final selectedShopId = shops[shopIndex].id;

    if (selectedShopId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shop is not synced yet. Please try again.')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddEmployeeBottomSheet(
        shopIndex: shopIndex,
        shopName: selectedShopName,
        shopId: selectedShopId,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(shopSetupViewModelProvider).ensureLoaded();
    final shops = ref.watch(shopSetupViewModelProvider).shops;
    final loading = ref.watch(shopSetupViewModelProvider).isLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0E1A),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.mainBackgroundGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Column(
              children: [
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: SvgPicture.asset(
                        'assets/icons/storeIcon.svg',
                        width: 28,
                        height: 28,
                        colorFilter: const ColorFilter.mode(
                          Colors.white,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                      children: [
                        TextSpan(text: 'Anarav ', style: TextStyle(color: Colors.white)),
                        TextSpan(text: 'POS', style: TextStyle(color: Color(0xFF8B5CF6))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              const Text(
                'Add employee accounts',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 30),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: CircularProgressIndicator(),
                )
              else
                ...shops
                    .asMap()
                    .entries
                    .map((entry) => _buildShopCard(context, ref, entry.value, entry.key))
                    .toList(),
              const SizedBox(height: 40),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.08),
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Back', style: TextStyle(color: Color(0xFFA5A9B8), fontWeight: FontWeight.bold)),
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
                        onPressed: () => context.push('/setup-complete'),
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
                              'Continue',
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShopCard(BuildContext context, WidgetRef ref, dynamic shop, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: SvgPicture.asset(
                    'assets/icons/storeIcon.svg',
                    width: 24,
                    height: 24,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shop.name,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${shop.employeeCount} Employees',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ElevatedButton.icon(
                onPressed: () => _showAddEmployeeSheet(context, ref, index),
                icon: const Icon(Icons.add, size: 18, color: Colors.white),
                label: const Text('Add Employee', style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddEmployeeBottomSheet extends ConsumerStatefulWidget {
  final int shopIndex;
  final String shopName;
  final String shopId;

  const _AddEmployeeBottomSheet({
    Key? key,
    required this.shopIndex,
    required this.shopName,
    required this.shopId,
  }) : super(key: key);

  @override
  ConsumerState<_AddEmployeeBottomSheet> createState() => _AddEmployeeBottomSheetState();
}

class _AddEmployeeBottomSheetState extends ConsumerState<_AddEmployeeBottomSheet> {
  bool _hasNameError = false;
  bool _hasRoleError = false;
  bool _hasPhoneError = false;
  bool _hasEmailError = false;
  bool _hasPasswordError = false;
  bool _isSubmitting = false;
  String _selectedRole = 'cashier';

  @override
  void initState() {
    super.initState();
    ref.read(employeeViewModelProvider.notifier).roleController.text = _selectedRole;
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.read(employeeViewModelProvider.notifier);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        decoration: const BoxDecoration(
          color: Color(0xFF161828),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
          Text(
            'Add Employee to ${widget.shopName}',
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          _buildLabeledInputField(
            label: 'FULL NAME',
            hintText: 'Enter employee name',
            controller: vm.nameController,
            icon: Icons.person_outline,
            hasError: _hasNameError,
            errorText: 'Required',
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'ROLE / POSITION',
              style: TextStyle(
                color: _hasRoleError ? Colors.redAccent : const Color(0xFF94A3B8),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _buildRoleOption(
            value: 'owner',
            title: 'Owner',
            subtitle: 'Full access to all features',
            chipColor: const Color(0xFF8B5CF6),
            vm: vm,
          ),
          const SizedBox(height: 8),
          _buildRoleOption(
            value: 'manager',
            title: 'Manager',
            subtitle: 'Manage inventory and employees',
            chipColor: const Color(0xFF1DA1F2),
            vm: vm,
          ),
          const SizedBox(height: 8),
          _buildRoleOption(
            value: 'cashier',
            title: 'Cashier',
            subtitle: 'Process sales only',
            chipColor: const Color(0xFF14B8A6),
            vm: vm,
          ),
          if (_hasRoleError)
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Please select a role',
                  style: TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
            ),
          const SizedBox(height: 16),
          _buildLabeledInputField(
            label: 'PHONE NUMBER',
            hintText: 'Enter 10-digit mobile',
            controller: vm.phoneController,
            icon: Icons.phone_outlined,
            hasError: _hasPhoneError,
            errorText: 'Invalid phone',
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
          ),
          const SizedBox(height: 16),
          _buildLabeledInputField(
            label: 'EMAIL Id',
            hintText: 'Enter email address',
            controller: vm.emailController,
            icon: Icons.alternate_email,
            hasError:_hasEmailError,
            errorText: 'Invalid email',
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 16),
          _buildLabeledInputField(
            label: 'PASSWORD',
            hintText: 'Enter password',
            controller: vm.passwordController,
            icon: Icons.lock_outline,
            hasError: _hasPasswordError,
            errorText: 'Min 6 chars',
            obscureText: true,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _isSubmitting
                  ? null
                  : () async {
                      setState(() {
                        final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                        _hasNameError = vm.nameController.text.isEmpty;
                        _hasRoleError = vm.roleController.text.trim().isEmpty;
                        _hasPhoneError = vm.phoneController.text.length != 10;
                        _hasEmailError = !emailRegex.hasMatch(vm.emailController.text.trim());
                        _hasPasswordError = vm.passwordController.text.length < 6;
                      });

                      if (!_hasNameError &&
                          !_hasRoleError &&
                          !_hasPhoneError &&
                          !_hasEmailError &&
                          !_hasPasswordError) {
                        setState(() => _isSubmitting = true);
                        try {
                          if (await vm.addEmployee(
                            currentShopName: widget.shopName,
                            shopId: widget.shopId,
                          )) {
                            ref.read(shopSetupViewModelProvider).incrementEmployeeCount(widget.shopIndex);
                            if (mounted) Navigator.pop(context);
                          }
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to add employee: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        } finally {
                          if (mounted) setState(() => _isSubmitting = false);
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
              child: Text(
                _isSubmitting ? 'Saving...' : 'Add Employee',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleOption({
    required String value,
    required String title,
    required String subtitle,
    required Color chipColor,
    required dynamic vm,
  }) {
    final isSelected = _selectedRole == value;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        setState(() {
          _selectedRole = value;
          _hasRoleError = false;
        });
        vm.roleController.text = value;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1B234A) : const Color(0xFF1F2336),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF6D7CFF) : const Color(0xFF2E3657),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: chipColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.shield_outlined, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? const Color(0xFF6D7CFF) : const Color(0xFF566089),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF6D7CFF),
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabeledInputField({
    required String label,
    required String hintText,
    required TextEditingController controller,
    required IconData icon,
    required bool hasError,
    required String errorText,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    bool obscureText = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: hasError ? Colors.redAccent : const Color(0xFF94A3B8),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          inputFormatters: inputFormatters,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
            prefixIcon: Icon(icon, color: const Color(0xFF64748B), size: 18),
            filled: true,
            fillColor: const Color(0xFF1A2442),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF334155)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF334155)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF6D7CFF), width: 1.3),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.3),
            ),
            errorText: hasError ? errorText : null,
          ),
        ),
      ],
    );
  }
}
