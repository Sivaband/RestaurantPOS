import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../view_model/employee_view_model.dart';

class AddEmployeeDialog extends ConsumerStatefulWidget {
  final String shopName;
  final String shopId;
  const AddEmployeeDialog({
    super.key,
    required this.shopName,
    required this.shopId,
  });

  @override
  ConsumerState<AddEmployeeDialog> createState() => _AddEmployeeDialogState();
}

class _AddEmployeeDialogState extends ConsumerState<AddEmployeeDialog> {
  // Using local controllers is great for Dialogs to keep the UI snappy
  final _nameController = TextEditingController();
  final _roleController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _selectedRole = 'cashier';
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _roleController.text = _selectedRole;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text("Add Staff to ${widget.shopName}"),
      // Use scrollable: true to allow the dialog itself to resize
      // when the keyboard appears.
      scrollable: true,
      content: SizedBox(
        // Set a width so the dialog looks consistent
        width: MediaQuery.of(context).size.width * 0.9,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: "Full Name"),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedRole,
              items: const [
                DropdownMenuItem(value: 'cashier', child: Text('Cashier')),
                DropdownMenuItem(value: 'manager', child: Text('Manager')),
                DropdownMenuItem(value: 'owner', child: Text('Owner')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _selectedRole = value);
              },
              decoration: const InputDecoration(labelText: 'Select Role'),
            ),
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: "Phone"),
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: "Email"),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: "Password"),
              obscureText: true,
              textInputAction: TextInputAction.done,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: _isSubmitting
              ? null
              : () async {
                  if (_nameController.text.isNotEmpty) {
                    final notifier =
                        ref.read(employeeViewModelProvider.notifier);

                    // Sync values
                    notifier.nameController.text = _nameController.text;
                    notifier.roleController.text = _selectedRole;
                    notifier.phoneController.text = _phoneController.text;
                    notifier.emailController.text = _emailController.text;
                    notifier.passwordController.text = _passwordController.text;

                    setState(() => _isSubmitting = true);
                    final added = await notifier.addEmployee(
                      currentShopName: widget.shopName,
                      shopId: widget.shopId,
                    );

                    if (!mounted) return;
                    setState(() => _isSubmitting = false);

                    if (added) {
                      Navigator.pop(context);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                "Please enter valid details (Password min 6 chars)")),
                      );
                    }
                  }
                },
          child: Text(_isSubmitting ? "Adding..." : "Add Employee"),
        ),
      ],
    );
  }
}
