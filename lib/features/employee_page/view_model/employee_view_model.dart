import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../model/employee_model.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';

final employeeViewModelProvider = ChangeNotifierProvider<EmployeeViewModel>((ref) {
  return EmployeeViewModel();
});

class EmployeeViewModel extends ChangeNotifier {
  final SupabaseRepository _repository = SupabaseRepository();
  final List<EmployeeModel> _allEmployees = [];
  final Set<String> _loadedShopIds = {};
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  
  // Controllers used by the BottomSheet
  final nameController = TextEditingController();
  final roleController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  List<EmployeeModel> getEmployeesByShop(String shopName) {
    return _allEmployees.where((emp) => emp.shopName == shopName).toList();
  }

  Future<void> ensureEmployeesLoaded({
    required String shopId,
    required String shopName,
  }) async {
    if (_loadedShopIds.contains(shopId) || _isLoading) return;
    await loadEmployeesForShop(shopId: shopId, shopName: shopName);
  }

  Future<void> loadEmployeesForShop({
    required String shopId,
    required String shopName,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final rows = await _repository.fetchEmployees(shopId);
      _allEmployees.removeWhere((e) => e.shopId == shopId || e.shopName == shopName);
      _allEmployees.addAll(rows.map((e) => EmployeeModel.fromMap(e, shopName: shopName)));
      _loadedShopIds.add(shopId);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// ✅ Unified Add Logic: Uses controllers and returns bool for UI navigation
  Future<bool> addEmployee({
    required String currentShopName,
    required String shopId,
  }) async {
    final name = nameController.text.trim();
    final roleRaw = roleController.text.trim().toLowerCase();
    const allowedRoles = {'owner', 'manager', 'cashier'};
    if (!allowedRoles.contains(roleRaw)) {
      return false;
    }
    final role = roleRaw;
    final phone = phoneController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;

    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if (name.isNotEmpty &&
        role.isNotEmpty &&
        phone.length == 10 &&
        emailRegex.hasMatch(email) &&
        password.length >= 6) {
      final row = await _repository.addEmployee(
        shopId: shopId,
        name: name,
        role: role,
        phone: phone,
        email: email,
        password: password,
      );

      _allEmployees.add(
        EmployeeModel(
          id: row['id']?.toString(),
          shopId: shopId,
          name: name,
          role: role,
          phone: phone,
          email: email,
          shopName: currentShopName,
        ),
      );

      _clearControllers();
      notifyListeners();
      return true; // Success
    }
    return false; // Validation failed
  }

  Future<void> deleteEmployee(EmployeeModel employee) async {
    final employeeId = employee.id;
    if (employeeId != null && employeeId.isNotEmpty) {
      await _repository.deleteEmployee(employeeId);
    }
    _allEmployees.remove(employee);
    notifyListeners();
  }

  void _clearControllers() {
    nameController.clear();
    roleController.clear();
    phoneController.clear();
    emailController.clear();
    passwordController.clear();
  }

  @override
  void dispose() {
    nameController.dispose();
    roleController.dispose();
    phoneController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}