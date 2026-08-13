import 'package:flutter/material.dart';
class FeatureModel {
  final String svgPath;
  final String title;
  final String description;
  final List<Color> gradient;

  FeatureModel({
    required this.svgPath,
    required this.title,
    required this.description,
    required this.gradient,
  });
}