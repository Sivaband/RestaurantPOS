import 'package:flutter/material.dart';
import 'package:pos_bill/core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import '../models/employee_model.dart';
import '../models/employee_role.dart';
import '../widgets/permission_selector.dart';

class AddEditEmployeeDialog extends StatefulWidget {
  final EmployeeModel? employee;
  final String? preselectedShopId;
  final String ownerId;

  const AddEditEmployeeDialog({
    super.key,
    this.employee,
    this.preselectedShopId,
    required this.ownerId,
  });

  @override
  State<AddEditEmployeeDialog> createState() => _AddEditEmployeeDialogState();
}

class _AddEditEmployeeDialogState extends State<AddEditEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late EmployeeRole _selectedRole;
  late String _selectedShopId;
  late bool _isActive;
  late Map<String, bool> _permissions;

  List<Map<String, dynamic>> _shops = [];
  bool _loadingShops = true;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  bool get isEdit => widget.employee != null;

  @override
  void initState() {
    super.initState();
    final emp = widget.employee;

    _selectedRole = emp?.role ?? EmployeeRole.cashier;
    _selectedShopId = emp?.shopId ?? widget.preselectedShopId ?? '';
    _isActive = emp?.isActive ?? true;
    _permissions = emp != null
        ? Map<String, bool>.from(emp.permissions)
        : Map<String, bool>.from(_selectedRole.defaultPermissions);

    if (emp != null) {
      _nameController.text = emp.fullName;
      _emailController.text = emp.email ?? '';
      _phoneController.text = emp.phone ?? '';
    }

    _fetchShops();
  }

  Future<void> _fetchShops() async {
    try {
      final repo = SupabaseRepository();
      final list = await repo.fetchAccessibleShops(ownerId: widget.ownerId);
      if (mounted) {
        setState(() {
          _shops = list;
          _loadingShops = false;
          if (_selectedShopId.isEmpty && _shops.isNotEmpty) {
            _selectedShopId = _shops.first['id']?.toString() ?? '';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingShops = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onRoleChanged(EmployeeRole? newRole) {
    if (newRole == null) return;
    setState(() {
      _selectedRole = newRole;
      // Auto-apply default template permissions for new role
      _permissions = Map<String, bool>.from(newRole.defaultPermissions);
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedShopId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an assigned shop.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    Navigator.of(context).pop({
      'fullName': _nameController.text.trim(),
      'email': _emailController.text.trim().toLowerCase(),
      'phone': _phoneController.text.trim(),
      'password': _passwordController.text,
      'confirmPassword': _confirmPasswordController.text,
      'role': _selectedRole,
      'shopId': _selectedShopId,
      'isActive': _isActive,
      'permissions': _permissions,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 750),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white10)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEdit ? 'Edit Employee' : 'Add New Employee',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white60),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // Form body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Full Name
                      _buildTextField(
                        controller: _nameController,
                        label: 'Full Name *',
                        hint: 'e.g. Rahul Kumar',
                        icon: Icons.person_outline,
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'Please enter employee name'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      // Email
                      _buildTextField(
                        controller: _emailController,
                        label: 'Email Address *',
                        hint: 'employee@shop.com',
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        enabled: !isEdit, // Email is immutable on edit
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please enter email';
                          }
                          if (!val.contains('@')) return 'Enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Phone
                      _buildTextField(
                        controller: _phoneController,
                        label: 'Phone Number',
                        hint: 'e.g. 9876543210',
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 16),
                      if (!isEdit) ...[
                        // Password
                        _buildTextField(
                          controller: _passwordController,
                          label: 'Password *',
                          hint: 'Min 6 characters',
                          icon: Icons.lock_outline,
                          obscureText: !_showPassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: Colors.white54,
                            ),
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                          ),
                          validator: (val) => val == null || val.length < 6
                              ? 'Min 6 characters required'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        // Confirm Password
                        _buildTextField(
                          controller: _confirmPasswordController,
                          label: 'Confirm Password *',
                          hint: 'Re-enter password',
                          icon: Icons.lock_outline,
                          obscureText: !_showConfirmPassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showConfirmPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: Colors.white54,
                            ),
                            onPressed: () => setState(() =>
                                _showConfirmPassword = !_showConfirmPassword),
                          ),
                          validator: (val) {
                            if (val != _passwordController.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Role Selector (Restricted to Manager and Cashier ONLY)
                      const Text(
                        'Role *',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<EmployeeRole>(
                        value: _selectedRole,
                        dropdownColor: const Color(0xFF1E293B),
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration(prefixIcon: Icons.badge_outlined),
                        items: EmployeeRole.assignableRoles.map((role) {
                          return DropdownMenuItem(
                            value: role,
                            child: Text(
                              role == EmployeeRole.manager
                                  ? '🧑‍💼 Manager'
                                  : '💰 Cashier',
                              style: const TextStyle(color: Colors.white),
                            ),
                          );
                        }).toList(),
                        onChanged: _onRoleChanged,
                      ),
                      const SizedBox(height: 16),
                      // Shop Dropdown
                      const Text(
                        'Assign Shop *',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      _loadingShops
                          ? const Center(
                              child: CircularProgressIndicator(color: AppColors.primary))
                          : DropdownButtonFormField<String>(
                              value: _selectedShopId.isNotEmpty ? _selectedShopId : null,
                              dropdownColor: const Color(0xFF1E293B),
                              style: const TextStyle(color: Colors.white),
                              decoration:
                                  _inputDecoration(prefixIcon: Icons.store_outlined),
                              items: _shops.map((s) {
                                return DropdownMenuItem<String>(
                                  value: s['id']?.toString() ?? '',
                                  child: Text(
                                    s['name']?.toString() ?? 'Shop',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedShopId = val);
                                }
                              },
                            ),
                      const SizedBox(height: 16),
                      // Active Switch
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Account Status',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                _isActive ? '🟢 Active' : '🔴 Inactive',
                                style: TextStyle(
                                  color: _isActive
                                      ? Colors.greenAccent
                                      : Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Switch(
                                value: _isActive,
                                activeThumbColor: Colors.greenAccent,
                                onChanged: (val) => setState(() => _isActive = val),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Permission Selector Matrix
                      PermissionSelector(
                        permissions: _permissions,
                        onChanged: (updated) =>
                            setState(() => _permissions = updated),
                        onResetToDefault: () => setState(() =>
                            _permissions = Map<String, bool>.from(
                                _selectedRole.defaultPermissions)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Actions Footer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Colors.white10)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Colors.white30),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _submit,
                      child: Text(
                        isEdit ? 'Save Changes' : 'Create Employee',
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    bool enabled = true,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
              color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          obscureText: obscureText,
          style: const TextStyle(color: Colors.white),
          validator: validator,
          decoration: _inputDecoration(
            hint: hint,
            prefixIcon: icon,
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    String? hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
      prefixIcon: Icon(prefixIcon, color: Colors.white54, size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.05),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary),
      ),
    );
  }
}
