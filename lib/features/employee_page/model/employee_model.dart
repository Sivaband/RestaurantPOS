import 'package:flutter/material.dart';

enum EmployeeRole {
  owner('Owner', 'Full access to all features', Icons.shield_outlined, Color(0xFF8B2FFA)),
  manager('Manager', 'Can manage inventory and employees', Icons.shield_outlined, Color(0xFF0EA5E9)),
  cashier('Cashier', 'Can process sales only', Icons.shield_outlined, Color(0xFF10B981));

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const EmployeeRole(this.title, this.subtitle, this.icon, this.color);
}

class EmployeeModel {
  final String? id;
  final String? shopId;
  final String name;
  final String role;
  final String phone;
  final String email;
  final String shopName;

  EmployeeModel({
    this.id,
    this.shopId,
    required this.name,
    required this.role,
    required this.phone,
    required this.email,
    required this.shopName,
  });

  factory EmployeeModel.fromMap(Map<String, dynamic> map, {required String shopName}) {
    return EmployeeModel(
      id: map['id']?.toString(),
      shopId: map['shop_id']?.toString(),
      name: (map['name'] ?? '').toString(),
      role: (map['role'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      shopName: shopName,
    );
  }
}