import 'employee_role.dart';

class EmployeeModel {
  final String id;
  final String? userId;
  final String? ownerId;
  final String shopId;
  final String? shopName;
  final String fullName;
  final String? email;
  final String? phone;
  final EmployeeRole role;
  final bool isActive;
  final String status;
  final Map<String, bool> permissions;
  final DateTime? createdAt;

  EmployeeModel({
    required this.id,
    this.userId,
    this.ownerId,
    required this.shopId,
    this.shopName,
    required this.fullName,
    this.email,
    this.phone,
    required this.role,
    this.isActive = true,
    this.status = 'active',
    Map<String, bool>? permissions,
    this.createdAt,
  }) : permissions = permissions ?? role.defaultPermissions;

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    final roleEnum = EmployeeRole.fromString(json['role']?.toString());
    
    Map<String, bool> parsedPermissions = {};
    if (json['permissions'] != null && json['permissions'] is Map) {
      final rawMap = json['permissions'] as Map;
      rawMap.forEach((key, value) {
        if (value is bool) {
          parsedPermissions[key.toString()] = value;
        } else if (value != null) {
          parsedPermissions[key.toString()] = value.toString().toLowerCase() == 'true';
        }
      });
    } else {
      parsedPermissions = roleEnum.defaultPermissions;
    }

    return EmployeeModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString(),
      ownerId: json['owner_id']?.toString(),
      shopId: json['shop_id']?.toString() ?? '',
      shopName: json['shop_name']?.toString() ?? json['shops']?['name']?.toString(),
      fullName: json['full_name']?.toString() ?? json['name']?.toString() ?? 'Employee',
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      role: roleEnum,
      isActive: json['is_active'] is bool
          ? json['is_active'] as bool
          : (json['status']?.toString().toLowerCase() != 'inactive'),
      status: json['status']?.toString() ?? 'active',
      permissions: parsedPermissions,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'owner_id': ownerId,
      'shop_id': shopId,
      'name': fullName,
      'email': email,
      'phone': phone,
      'role': role.name,
      'is_active': isActive,
      'status': isActive ? 'active' : 'inactive',
      'permissions': permissions,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  EmployeeModel copyWith({
    String? id,
    String? userId,
    String? ownerId,
    String? shopId,
    String? shopName,
    String? fullName,
    String? email,
    String? phone,
    EmployeeRole? role,
    bool? isActive,
    String? status,
    Map<String, bool>? permissions,
    DateTime? createdAt,
  }) {
    return EmployeeModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      ownerId: ownerId ?? this.ownerId,
      shopId: shopId ?? this.shopId,
      shopName: shopName ?? this.shopName,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      status: status ?? this.status,
      permissions: permissions ?? this.permissions,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
