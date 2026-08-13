import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/employee_page/view_model/employee_view_model.dart';
import 'package:pos_bill/features/employee_page/widgets/add_employee_dialog.dart';
import 'package:pos_bill/features/shop_setup_page/view_model/shop_setup_view_model.dart';

class EmployeeListScreen extends ConsumerWidget {
  final String selectedShopName;

  const EmployeeListScreen({super.key, required this.selectedShopName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(shopSetupViewModelProvider).ensureLoaded();

    // 1. Watch the ViewModel
    final viewModel = ref.watch(employeeViewModelProvider);
    final shops = ref.watch(shopSetupViewModelProvider).shops;
    final selectedShop = shops.where((s) => s.name == selectedShopName).toList();
    final selectedShopId = selectedShop.isNotEmpty ? selectedShop.first.id : null;

    if (selectedShopId != null) {
      ref.read(employeeViewModelProvider.notifier).ensureEmployeesLoaded(
            shopId: selectedShopId,
            shopName: selectedShopName,
          );
    }
    
    // 2. Filter employees specifically for this shop
    final employees = viewModel.getEmployeesByShop(selectedShopName);

    // 3. Root must be a Scaffold to provide the "Material" context
    return Scaffold(
      backgroundColor: const Color(0xffF6F7FB),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        title: Text(
          "$selectedShopName Employees",
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              if (selectedShopId == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Shop not found. Please refresh and try again.')),
                );
                return;
              }

              showDialog(
                context: context,
                builder: (_) => AddEmployeeDialog(
                  shopName: selectedShopName,
                  shopId: selectedShopId,
                ),
              );
            },
            icon: const Icon(Icons.add, color: Color(0xff6C63FF)),
            label: const Text(
              'Add',
              style: TextStyle(color: Color(0xff6C63FF), fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
        body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : employees.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: employees.length,
              itemBuilder: (context, index) {
                final employee = employees[index];

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Letter Avatar
                      CircleAvatar(
                        backgroundColor: const Color(0xff6C63FF).withOpacity(0.1),
                        radius: 24,
                        child: Text(
                          employee.name.isNotEmpty ? employee.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: Color(0xff6C63FF),
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Employee Info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              employee.name,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              employee.role.toUpperCase(),
                              style: const TextStyle(
                                color: Color(0xff6C63FF),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Phone: ${employee.phone}",
                              style: const TextStyle(color: Colors.grey, fontSize: 12),
                            ),
                            if (employee.email.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                "Email: ${employee.email}",
                                style: const TextStyle(color: Colors.grey, fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // Delete Action
                      IconButton(
                        onPressed: () async {
                          await ref.read(employeeViewModelProvider.notifier).deleteEmployee(employee);
                        },
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      )
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.people_outline,
              size: 64,
              color: Color(0xff94A3B8),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            "No Employees Found",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xff1E293B),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Staff added for this shop will appear here.",
            style: TextStyle(
              color: Color(0xff64748B),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}