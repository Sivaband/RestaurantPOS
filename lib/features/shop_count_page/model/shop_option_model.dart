import 'package:flutter/material.dart';

class ShopOptionModel {
  final String id;
  final int maxShops;
  final IconData icon;
  final String title;
  final String subtitle;
  final Gradient gradient; 
  final Color iconBackgroundColor;// Optional: Add gradient for better UI

  ShopOptionModel({
    required this.id,
    required this.maxShops,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.iconBackgroundColor,
  });
}