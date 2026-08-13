import 'package:flutter/widgets.dart';
import 'package:pos_bill/core/exceptions/error_severity.dart';

class ExceptionResponse {
  final String title;
  final String message;
  final IconData? icon;
  final ErrorSeverity severity;
  final String? action;
  final bool retryButton;
  final bool showDialog;
  final bool showSnackbar;

  const ExceptionResponse({
    required this.title,
    required this.message,
    this.icon,
    required this.severity,
    this.action,
    this.retryButton = false,
    this.showDialog = false,
    this.showSnackbar = false,
  });
}
