import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/employee_repository.dart';
import '../services/employee_service.dart';
import '../viewmodels/employee_view_model.dart';

final employeeRepositoryProvider = Provider<EmployeeRepository>((ref) {
  return EmployeeRepository();
});

final employeeServiceProvider = Provider<EmployeeService>((ref) {
  final repository = ref.watch(employeeRepositoryProvider);
  return EmployeeService(repository: repository);
});

final employeeViewModelProvider =
    StateNotifierProvider<EmployeeViewModel, EmployeeState>((ref) {
  final service = ref.watch(employeeServiceProvider);
  return EmployeeViewModel(service: service);
});
