import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/services/onboarding_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/employee_model.dart';
import '../models/employee_role.dart';
import '../providers/employee_provider.dart';
import '../viewmodels/employee_view_model.dart';
import '../widgets/employee_card.dart';
import 'add_edit_employee_dialog.dart';

class EmployeeListScreen extends ConsumerStatefulWidget {
  final String? shopName;
  const EmployeeListScreen({super.key, this.shopName});

  @override
  ConsumerState<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends ConsumerState<EmployeeListScreen> {
  final _searchController = TextEditingController();

  String get _effectiveOwnerId {
    final user = Supabase.instance.client.auth.currentUser;
    return user?.id ?? OnboardingSession.ownerId ?? '';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadEmployees();
    });
  }

  void _loadEmployees() {
    final shopId = ShopSession.selectedShopId;
    ref.read(employeeViewModelProvider.notifier).loadEmployees(
          ownerId: _effectiveOwnerId,
          shopId: shopId,
        );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddDialog() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AddEditEmployeeDialog(
        ownerId: _effectiveOwnerId,
        preselectedShopId: ShopSession.selectedShopId,
      ),
    );

    if (result != null && mounted) {
      final success =
          await ref.read(employeeViewModelProvider.notifier).addEmployee(
                shopId: result['shopId'],
                fullName: result['fullName'],
                role: result['role'],
                email: result['email'],
                password: result['password'],
                confirmPassword: result['confirmPassword'],
                phone: result['phone'],
                permissionsOverride: result['permissions'],
                isActive: result['isActive'],
                ownerId: _effectiveOwnerId,
              );

      if (mounted && success) {
        final msg = ref.read(employeeViewModelProvider).successMessage;
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: Colors.green),
          );
        }
      }
    }
  }

  void _openEditDialog(EmployeeModel employee) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AddEditEmployeeDialog(
        employee: employee,
        ownerId: _effectiveOwnerId,
      ),
    );

    if (result != null && mounted) {
      final success =
          await ref.read(employeeViewModelProvider.notifier).editEmployee(
                id: employee.id,
                fullName: result['fullName'],
                role: result['role'],
                shopId: result['shopId'],
                phone: result['phone'],
                permissions: result['permissions'],
                isActive: result['isActive'],
                ownerId: _effectiveOwnerId,
              );

      if (mounted && success) {
        final msg = ref.read(employeeViewModelProvider).successMessage;
        if (msg != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: Colors.green),
          );
        }
      }
    }
  }

  void _confirmDelete(EmployeeModel employee) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Delete Employee',
            style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete ${employee.fullName}? This action cannot be undone.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child:
                const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.of(ctx).pop();
              ref
                  .read(employeeViewModelProvider.notifier)
                  .deleteEmployee(employee.id);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(employeeViewModelProvider);
    final employees = state.filteredEmployees;

    // Show snackbar error if present
    ref.listen<EmployeeState>(employeeViewModelProvider, (prev, next) {
      if (next.error != null && next.error!.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: Colors.redAccent,
          ),
        );
        ref.read(employeeViewModelProvider.notifier).clearMessages();
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: Text(
          widget.shopName != null
              ? 'Employees • ${widget.shopName}'
              : 'Employee Management',
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadEmployees,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: _openAddDialog,
        icon: const Icon(Icons.add, color: Colors.black),
        label: const Text(
          'Add Employee',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            // Search Bar
            TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              onChanged: (val) {
                ref
                    .read(employeeViewModelProvider.notifier)
                    .setSearchQuery(val);
              },
              decoration: InputDecoration(
                hintText: 'Search by name, email, or phone...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.white54),
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(employeeViewModelProvider.notifier)
                              .setSearchQuery('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.glassWhite,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
              ),
            ),
            const SizedBox(height: 12),
            // Filter Chips (Role & Status)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  // All Roles
                  ChoiceChip(
                    label: const Text('All Roles'),
                    selected: state.roleFilter == null,
                    selectedColor: AppColors.primary,
                    backgroundColor: Colors.white10,
                    labelStyle: TextStyle(
                      color: state.roleFilter == null
                          ? Colors.white
                          : Colors.black,
                      fontWeight: state.roleFilter == null
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    onSelected: (_) {
                      ref
                          .read(employeeViewModelProvider.notifier)
                          .setRoleFilter(null);
                    },
                  ),
                  const SizedBox(width: 8),
                  // Managers
                  ChoiceChip(
                    label: const Text('🧑‍💼 Managers'),
                    selected: state.roleFilter == EmployeeRole.manager,
                    selectedColor: AppColors.primary,
                    backgroundColor: Colors.white10,
                    labelStyle: TextStyle(
                      color: state.roleFilter == EmployeeRole.manager
                          ? Colors.white
                          : Colors.black,
                      fontWeight: state.roleFilter == EmployeeRole.manager
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      ref
                          .read(employeeViewModelProvider.notifier)
                          .setRoleFilter(
                            selected ? EmployeeRole.manager : null,
                          );
                    },
                  ),
                  const SizedBox(width: 8),
                  // Cashiers
                  ChoiceChip(
                    label: const Text('💰 Cashiers'),
                    selected: state.roleFilter == EmployeeRole.cashier,
                    selectedColor: AppColors.primary,
                    backgroundColor: Colors.white10,
                    labelStyle: TextStyle(
                      color: state.roleFilter == EmployeeRole.cashier
                          ? Colors.white
                          : Colors.black,
                      fontWeight: state.roleFilter == EmployeeRole.cashier
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      ref
                          .read(employeeViewModelProvider.notifier)
                          .setRoleFilter(
                            selected ? EmployeeRole.cashier : null,
                          );
                    },
                  ),
                  const SizedBox(width: 12),
                  Container(height: 20, width: 1, color: Colors.white24),
                  const SizedBox(width: 12),
                  // Active Filter
                  ChoiceChip(
                    label: const Text('🟢 Active Only'),
                    selected: state.activeFilter == true,
                    selectedColor: Colors.greenAccent,
                    backgroundColor: Colors.white10,
                    labelStyle: TextStyle(
                      color: state.activeFilter == true
                          ? Colors.white
                          : Colors.black,
                      fontWeight: state.activeFilter == true
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      ref
                          .read(employeeViewModelProvider.notifier)
                          .setActiveFilter(
                            selected ? true : null,
                          );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Employee List view
            Expanded(
              child: state.loading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    )
                  : employees.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.people_outline,
                                  size: 64, color: Colors.white24),
                              const SizedBox(height: 12),
                              Text(
                                state.employees.isEmpty
                                    ? 'No employees created yet.'
                                    : 'No employees match your search criteria.',
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 15),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary),
                                onPressed: _openAddDialog,
                                icon:
                                    const Icon(Icons.add, color: Colors.black),
                                label: const Text(
                                  'Add First Employee',
                                  style: TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: employees.length,
                          itemBuilder: (context, index) {
                            final emp = employees[index];
                            return EmployeeCard(
                              employee: emp,
                              onEdit: () => _openEditDialog(emp),
                              onToggleStatus: () {
                                ref
                                    .read(employeeViewModelProvider.notifier)
                                    .toggleStatus(emp);
                              },
                              onDelete: () => _confirmDelete(emp),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
