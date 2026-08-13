import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/models/exception_context.dart';
import '../models/employee_model.dart';
import '../models/employee_role.dart';
import '../repositories/employee_repository.dart';

class EmployeeService {
  final EmployeeRepository _repository;

  EmployeeService({EmployeeRepository? repository})
      : _repository = repository ?? EmployeeRepository();

  /// Validates input and creates employee via repository
  Future<EmployeeModel> createEmployee({
    required String shopId,
    required String fullName,
    required EmployeeRole role,
    required String email,
    required String password,
    required String confirmPassword,
    String? phone,
    Map<String, bool>? permissionsOverride,
    bool isActive = true,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedEmail = email.trim().toLowerCase();

    if (trimmedName.isEmpty) {
      throw ValidationException(
        message: 'Please enter employee full name.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw ValidationException(
        message: 'Please enter a valid email address.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }
    if (password.length < 6) {
      throw ValidationException(
        message: 'Password must be at least 6 characters long.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }
    if (password != confirmPassword) {
      throw ValidationException(
        message: 'Passwords do not match.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }
    if (shopId.isEmpty) {
      throw ValidationException(
        message: 'Please assign a shop to the employee.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }
    if (!EmployeeRole.assignableRoles.contains(role)) {
      throw ValidationException(
        message: 'Cannot assign Owner role to employees.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }

    final permissions = permissionsOverride ?? role.defaultPermissions;

    return await _repository.createEmployee(
      shopId: shopId,
      fullName: trimmedName,
      role: role,
      email: trimmedEmail,
      password: password,
      phone: phone?.trim(),
      permissions: permissions,
      isActive: isActive,
    );
  }

  /// Validates input and updates employee via repository
  Future<EmployeeModel> updateEmployee({
    required String id,
    required String fullName,
    required EmployeeRole role,
    required String shopId,
    String? phone,
    required Map<String, bool> permissions,
    required bool isActive,
  }) async {
    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      throw ValidationException(
        message: 'Employee name cannot be empty.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }
    if (shopId.isEmpty) {
      throw ValidationException(
        message: 'Employee must be assigned to a shop.',
        errorCode: ErrorCodes.validationError,
        context: ExceptionContext(screen: 'employeeForm', feature: 'employee', shopId: shopId),
      );
    }

    return await _repository.updateEmployee(
      id: id,
      fullName: trimmedName,
      role: role,
      shopId: shopId,
      phone: phone?.trim(),
      permissions: permissions,
      isActive: isActive,
    );
  }

  Future<List<EmployeeModel>> fetchEmployees({
    required String ownerId,
    String? shopId,
  }) async {
    if (ownerId.isEmpty) {
      return [];
    }
    return await _repository.fetchEmployees(ownerId: ownerId, shopId: shopId);
  }

  Future<void> toggleStatus({required String id, required bool isActive}) async {
    await _repository.toggleStatus(id: id, isActive: isActive);
  }

  Future<void> deleteEmployee(String id) async {
    await _repository.deleteEmployee(id);
  }
}
