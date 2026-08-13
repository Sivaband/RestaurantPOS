import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class EmployeeSession {
  static const String _keyEmployeeId = 'employee_session_employee_id';
  static const String _keyEmployeeName = 'employee_session_employee_name';
  static const String _keyEmployeeRole = 'employee_session_employee_role';
  static const String _keyShopId = 'employee_session_shop_id';
  static const String _keyShopName = 'employee_session_shop_name';
  static const String _keyPermissions = 'employee_session_permissions';

  static String? employeeId;
  static String? employeeName;
  static String? employeeRole;
  static String? shopId;
  static String? shopName;
  static Map<String, bool> permissions = {};

  static bool get isActive => employeeId != null && shopId != null;

  static bool get isOwner => !isActive || (employeeRole != null && employeeRole!.toLowerCase() == 'owner');
  static bool get isManager => employeeRole != null && employeeRole!.toLowerCase() == 'manager';
  static bool get isCashier => employeeRole != null && employeeRole!.toLowerCase() == 'cashier';

  static bool get canCreateShops => isOwner;
  static bool get canDeleteShops => isOwner;
  static bool get canManageEmployees => isOwner || (isManager && hasPermission('employees'));
  static bool get canAccessOwnerSettings => isOwner;

  /// Returns true if the user is an Owner, OR if the feature permission is explicitly enabled for the employee.
  static bool hasPermission(String feature) {
    if (isOwner) return true;
    return permissions[feature] ?? false;
  }

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    employeeId = prefs.getString(_keyEmployeeId);
    employeeName = prefs.getString(_keyEmployeeName);
    employeeRole = prefs.getString(_keyEmployeeRole);
    shopId = prefs.getString(_keyShopId);
    shopName = prefs.getString(_keyShopName);
    
    final permString = prefs.getString(_keyPermissions);
    if (permString != null && permString.isNotEmpty) {
      try {
        final decoded = json.decode(permString) as Map;
        permissions = decoded.map((k, v) => MapEntry(k.toString(), v == true || v.toString() == 'true'));
      } catch (_) {
        permissions = {};
      }
    } else {
      permissions = {};
    }
  }

  static Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();

    if (employeeId == null) {
      await prefs.remove(_keyEmployeeId);
    } else {
      await prefs.setString(_keyEmployeeId, employeeId!);
    }

    if (employeeName == null) {
      await prefs.remove(_keyEmployeeName);
    } else {
      await prefs.setString(_keyEmployeeName, employeeName!);
    }

    if (employeeRole == null) {
      await prefs.remove(_keyEmployeeRole);
    } else {
      await prefs.setString(_keyEmployeeRole, employeeRole!);
    }

    if (shopId == null) {
      await prefs.remove(_keyShopId);
    } else {
      await prefs.setString(_keyShopId, shopId!);
    }

    if (shopName == null) {
      await prefs.remove(_keyShopName);
    } else {
      await prefs.setString(_keyShopName, shopName!);
    }

    if (permissions.isEmpty) {
      await prefs.remove(_keyPermissions);
    } else {
      await prefs.setString(_keyPermissions, json.encode(permissions));
    }
  }

  static void start({
    required String employeeIdValue,
    required String shopIdValue,
    required String shopNameValue,
    String? employeeNameValue,
    String? employeeRoleValue,
    Map<String, bool>? permissionsValue,
  }) {
    employeeId = employeeIdValue;
    shopId = shopIdValue;
    shopName = shopNameValue;
    employeeName = employeeNameValue;
    employeeRole = employeeRoleValue;
    permissions = permissionsValue ?? {};
    unawaited(_persist());
  }

  static void clear() {
    employeeId = null;
    employeeName = null;
    employeeRole = null;
    shopId = null;
    shopName = null;
    permissions = {};
    unawaited(_persist());
  }
}
