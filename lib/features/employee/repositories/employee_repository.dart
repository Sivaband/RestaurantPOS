import 'package:pos_bill/core/services/supabase_repository.dart';
import '../models/employee_model.dart';
import '../models/employee_role.dart';

class EmployeeRepository {
  final SupabaseRepository _supabaseRepository;

  EmployeeRepository({SupabaseRepository? supabaseRepository})
      : _supabaseRepository = supabaseRepository ?? SupabaseRepository();

  /// Fetches employees owned by the current owner or assigned to shopId
  Future<List<EmployeeModel>> fetchEmployees({
    required String ownerId,
    String? shopId,
  }) async {
    final rows = await _supabaseRepository.fetchEmployeesByOwner(
      ownerId: ownerId,
      shopId: shopId,
    );
    return rows.map((e) => EmployeeModel.fromJson(e)).toList();
  }

  /// Creates a new employee record and associated Auth user account
  Future<EmployeeModel> createEmployee({
    required String shopId,
    required String fullName,
    required EmployeeRole role,
    required String email,
    required String password,
    String? phone,
    required Map<String, bool> permissions,
    bool isActive = true,
  }) async {
    final row = await _supabaseRepository.addEmployeeFull(
      shopId: shopId,
      fullName: fullName,
      role: role.name,
      email: email,
      password: password,
      phone: phone,
      permissions: permissions,
      isActive: isActive,
    );
    return EmployeeModel.fromJson(row);
  }

  /// Updates an existing employee record
  Future<EmployeeModel> updateEmployee({
    required String id,
    required String fullName,
    required EmployeeRole role,
    required String shopId,
    String? phone,
    required Map<String, bool> permissions,
    required bool isActive,
  }) async {
    final row = await _supabaseRepository.updateEmployeeFull(
      id: id,
      fullName: fullName,
      role: role.name,
      shopId: shopId,
      phone: phone,
      permissions: permissions,
      isActive: isActive,
    );
    return EmployeeModel.fromJson(row);
  }

  /// Toggles active/inactive status of an employee
  Future<void> toggleStatus({
    required String id,
    required bool isActive,
  }) async {
    await _supabaseRepository.toggleEmployeeStatus(
      id: id,
      isActive: isActive,
    );
  }

  /// Deletes an employee record
  Future<void> deleteEmployee(String id) async {
    await _supabaseRepository.deleteEmployee(id);
  }
}
