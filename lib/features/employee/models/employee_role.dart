enum EmployeeRole {
  owner,
  manager,
  cashier;

  String get displayName {
    switch (this) {
      case EmployeeRole.owner:
        return 'Owner';
      case EmployeeRole.manager:
        return 'Manager';
      case EmployeeRole.cashier:
        return 'Cashier';
    }
  }

  /// List of roles assignable from Employee Management UI (Owner cannot be created here)
  static List<EmployeeRole> get assignableRoles => [
        EmployeeRole.manager,
        EmployeeRole.cashier,
      ];

  static EmployeeRole fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'owner':
        return EmployeeRole.owner;
      case 'manager':
        return EmployeeRole.manager;
      case 'cashier':
      default:
        return EmployeeRole.cashier;
    }
  }

  Map<String, bool> get defaultPermissions {
    switch (this) {
      case EmployeeRole.owner:
        return {
          'billing': true,
          'products': true,
          'customers': true,
          'orders': true,
          'reports': true,
          'expenses': true,
          'inventory': true,
          'employees': true,
          'settings': true,
          'shops': true,
          'business_config': true,
          'print_receipt': true,
          'reprint_receipt': true,
          'hold_bills': true,
        };
      case EmployeeRole.manager:
        return {
          'billing': true,
          'products': true,
          'customers': true,
          'orders': true,
          'reports': true,
          'expenses': true,
          'inventory': true,
          'employees': false,
          'settings': false,
          'shops': false,
          'business_config': false,
          'print_receipt': true,
          'reprint_receipt': true,
          'hold_bills': true,
        };
      case EmployeeRole.cashier:
        return {
          'billing': true,
          'customers': true,
          'orders': true,
          'print_receipt': true,
          'reprint_receipt': true,
          'hold_bills': true,
          'products': false,
          'reports': false,
          'expenses': false,
          'inventory': false,
          'employees': false,
          'settings': false,
          'shops': false,
          'business_config': false,
        };
    }
  }
}
