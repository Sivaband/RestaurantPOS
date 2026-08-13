import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/employee_page/model/employee_model.dart';

// ✅ The Provider to be used across your app
final employeeViewModelProvider = ChangeNotifierProvider<EmployeeViewModel>((ref) {
  return EmployeeViewModel();
});

class EmployeeViewModel extends ChangeNotifier {
  /// 1. Master Data: One private list to store all employees globally.
  final List<EmployeeModel> _allEmployees = [];

  /// 2. UI Controllers: Publicly accessible for your Add Employee Dialog/Sheet.
  /// No underscores here so that 'vm.nameController' works in your UI.
  final nameController = TextEditingController();
  final roleController = TextEditingController();
  final phoneController = TextEditingController();

  /// 3. GETTER: Returns a copy of the master list (Optional)
  List<EmployeeModel> get allEmployees => List.unmodifiable(_allEmployees);

  /// 4. FILTERING LOGIC: This is the "Magic" that fixes your duplicate data issue.
  /// Only returns employees that match the shop name provided.
  List<EmployeeModel> getEmployeesByShop(String shopName) {
    return _allEmployees.where((emp) => emp.shopName == shopName).toList();
  }

  /// 5. ADD LOGIC: Saves data and links it to the specific shop.
  bool addEmployee(String currentShopName) {
    final name = nameController.text.trim();
    final role = roleController.text.trim();
    final phone = phoneController.text.trim();

    // Basic validation
    if (name.isNotEmpty && role.isNotEmpty && phone.isNotEmpty) {
      _allEmployees.add(
        EmployeeModel(
          name: name,
          role: role,
          phone: phone,
          email: '',
          shopName: currentShopName, // ✅ Links the employee to the current shop
        ),
      );

      // ✅ Clear controllers so the next dialog opens fresh
      _clearControllers();
      
      notifyListeners(); // Refreshes all screens watching this provider
      return true;
    }
    return false;
  }

  /// 6. DELETE LOGIC: Removes specific employee object.
  void deleteEmployee(EmployeeModel employee) {
    _allEmployees.remove(employee);
    notifyListeners();
  }

  /// Internal helper to clear text fields
  void _clearControllers() {
    nameController.clear();
    roleController.clear();
    phoneController.clear();
  }

  /// Clean up memory when the provider is destroyed
  @override
  void dispose() {
    nameController.dispose();
    roleController.dispose();
    phoneController.dispose();
    super.dispose();
  }
}