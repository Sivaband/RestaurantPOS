import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/employee_model.dart';
import '../models/employee_role.dart';
import '../services/employee_service.dart';

class EmployeeState {
  final bool loading;
  final List<EmployeeModel> employees;
  final String searchQuery;
  final EmployeeRole? roleFilter;
  final bool? activeFilter;
  final String? shopFilterId;
  final String? error;
  final String? successMessage;

  EmployeeState({
    this.loading = false,
    this.employees = const [],
    this.searchQuery = '',
    this.roleFilter,
    this.activeFilter,
    this.shopFilterId,
    this.error,
    this.successMessage,
  });

  List<EmployeeModel> get filteredEmployees {
    return employees.where((emp) {
      if (searchQuery.isNotEmpty) {
        final query = searchQuery.toLowerCase();
        final matchesName = emp.fullName.toLowerCase().contains(query);
        final matchesEmail = (emp.email ?? '').toLowerCase().contains(query);
        final matchesPhone = (emp.phone ?? '').toLowerCase().contains(query);
        if (!matchesName && !matchesEmail && !matchesPhone) {
          return false;
        }
      }
      if (roleFilter != null && emp.role != roleFilter) {
        return false;
      }
      if (activeFilter != null && emp.isActive != activeFilter) {
        return false;
      }
      if (shopFilterId != null && shopFilterId!.isNotEmpty && emp.shopId != shopFilterId) {
        return false;
      }
      return true;
    }).toList();
  }

  EmployeeState copyWith({
    bool? loading,
    List<EmployeeModel>? employees,
    String? searchQuery,
    EmployeeRole? roleFilter,
    bool? activeFilter,
    String? shopFilterId,
    String? error,
    String? successMessage,
    bool clearRoleFilter = false,
    bool clearActiveFilter = false,
    bool clearError = false,
    bool clearSuccess = false,
  }) {
    return EmployeeState(
      loading: loading ?? this.loading,
      employees: employees ?? this.employees,
      searchQuery: searchQuery ?? this.searchQuery,
      roleFilter: clearRoleFilter ? null : (roleFilter ?? this.roleFilter),
      activeFilter: clearActiveFilter ? null : (activeFilter ?? this.activeFilter),
      shopFilterId: shopFilterId ?? this.shopFilterId,
      error: clearError ? null : (error ?? this.error),
      successMessage: clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }
}

class EmployeeViewModel extends StateNotifier<EmployeeState> {
  final EmployeeService _service;

  EmployeeViewModel({EmployeeService? service})
      : _service = service ?? EmployeeService(),
        super(EmployeeState());

  Future<void> loadEmployees({required String ownerId, String? shopId}) async {
    state = state.copyWith(loading: true, clearError: true, shopFilterId: shopId);
    try {
      final list = await _service.fetchEmployees(ownerId: ownerId, shopId: shopId);
      state = state.copyWith(loading: false, employees: list);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString().replaceAll('Exception: ', ''));
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setRoleFilter(EmployeeRole? role) {
    if (role == null) {
      state = state.copyWith(clearRoleFilter: true);
    } else {
      state = state.copyWith(roleFilter: role);
    }
  }

  void setActiveFilter(bool? active) {
    if (active == null) {
      state = state.copyWith(clearActiveFilter: true);
    } else {
      state = state.copyWith(activeFilter: active);
    }
  }

  Future<bool> addEmployee({
    required String shopId,
    required String fullName,
    required EmployeeRole role,
    required String email,
    required String password,
    required String confirmPassword,
    String? phone,
    Map<String, bool>? permissionsOverride,
    bool isActive = true,
    required String ownerId,
  }) async {
    state = state.copyWith(loading: true, clearError: true, clearSuccess: true);
    try {
      final newEmp = await _service.createEmployee(
        shopId: shopId,
        fullName: fullName,
        role: role,
        email: email,
        password: password,
        confirmPassword: confirmPassword,
        phone: phone,
        permissionsOverride: permissionsOverride,
        isActive: isActive,
      );

      final updatedList = [newEmp, ...state.employees];
      state = state.copyWith(
        loading: false,
        employees: updatedList,
        successMessage: 'Employee "${newEmp.fullName}" added successfully!',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> editEmployee({
    required String id,
    required String fullName,
    required EmployeeRole role,
    required String shopId,
    String? phone,
    required Map<String, bool> permissions,
    required bool isActive,
    required String ownerId,
  }) async {
    state = state.copyWith(loading: true, clearError: true, clearSuccess: true);
    try {
      final updatedEmp = await _service.updateEmployee(
        id: id,
        fullName: fullName,
        role: role,
        shopId: shopId,
        phone: phone,
        permissions: permissions,
        isActive: isActive,
      );

      final updatedList = state.employees.map((e) => e.id == id ? updatedEmp : e).toList();
      state = state.copyWith(
        loading: false,
        employees: updatedList,
        successMessage: 'Employee "${updatedEmp.fullName}" updated successfully!',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> toggleStatus(EmployeeModel emp) async {
    final newStatus = !emp.isActive;
    final updatedEmp = emp.copyWith(
      isActive: newStatus,
      status: newStatus ? 'active' : 'inactive',
    );

    // Optimistic update
    final optimisticList = state.employees.map((e) => e.id == emp.id ? updatedEmp : e).toList();
    state = state.copyWith(employees: optimisticList, clearError: true);

    try {
      await _service.toggleStatus(id: emp.id, isActive: newStatus);
    } catch (e) {
      // Revert on failure
      final revertedList = state.employees.map((e) => e.id == emp.id ? emp : e).toList();
      state = state.copyWith(
        employees: revertedList,
        error: 'Failed to update status: ${e.toString()}',
      );
    }
  }

  Future<void> deleteEmployee(String id) async {
    final originalList = state.employees;
    final updatedList = originalList.where((e) => e.id != id).toList();
    state = state.copyWith(employees: updatedList, clearError: true);

    try {
      await _service.deleteEmployee(id);
      state = state.copyWith(successMessage: 'Employee deleted successfully.');
    } catch (e) {
      state = state.copyWith(
        employees: originalList,
        error: 'Failed to delete employee: ${e.toString()}',
      );
    }
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearSuccess: true);
  }
}
