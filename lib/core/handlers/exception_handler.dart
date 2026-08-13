import 'package:flutter/material.dart';
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/exceptions/error_severity.dart';
import 'package:pos_bill/core/models/exception_response.dart';

class ExceptionHandler {
  static ExceptionResponse handle(Object exception) {
    if (exception is! AppException) {
      return const ExceptionResponse(
        title: 'Unexpected Error',
        message: 'Something went wrong. Please try again later.',
        icon: Icons.error_outline,
        severity: ErrorSeverity.error,
        showDialog: true,
      );
    }

    final code = exception.errorCode;
    
    switch (exception) {
      case NetworkException():
        return ExceptionResponse(
          title: exception.title,
          message: 'No internet connection. Check your network and try again.',
          icon: Icons.wifi_off_rounded,
          severity: exception.severity,
          action: 'Retry',
          retryButton: true,
          showSnackbar: true,
        );

      case TimeoutException():
        return ExceptionResponse(
          title: exception.title,
          message: 'Request timed out. Please check your connection and try again.',
          icon: Icons.timer_off_outlined,
          severity: exception.severity,
          action: 'Retry',
          retryButton: true,
          showSnackbar: true,
        );

      case AuthenticationException():
        String msg = exception.message;
        if (code == ErrorCodes.authInvalid) {
          msg = 'Incorrect email or password.';
        } else if (code == ErrorCodes.authSessionExpired) {
          msg = 'Your session has expired. Please login again.';
        }
        return ExceptionResponse(
          title: exception.title,
          message: msg,
          icon: Icons.lock_outline_rounded,
          severity: exception.severity,
          showSnackbar: true,
        );

      case EmployeeException():
        String msg = exception.message;
        if (code == ErrorCodes.employeeInactive) {
          msg = 'Your account has been deactivated.\nPlease contact the shop owner.';
        } else if (code == ErrorCodes.noAssignedShop) {
          msg = 'No shop has been assigned to your account.\nPlease contact your administrator.';
        }
        return ExceptionResponse(
          title: exception.title,
          message: msg,
          icon: Icons.badge_outlined,
          severity: exception.severity,
          showDialog: true,
        );

      case StockException():
        return ExceptionResponse(
          title: 'Unable to complete order',
          message: exception.message,
          icon: Icons.inventory_2_outlined,
          severity: exception.severity,
          showDialog: true,
        );

      case PrinterException():
        String msg = exception.message;
        String? action;
        if (code == ErrorCodes.printerOffline) {
          msg = 'Printer is not connected.\nReconnect and try again.';
          action = 'Reconnect';
        } else if (code == ErrorCodes.printerPaperOut) {
          msg = 'Printer is out of paper.';
        }
        return ExceptionResponse(
          title: exception.title,
          message: msg,
          icon: Icons.print_disabled_outlined,
          severity: exception.severity,
          action: action,
          retryButton: action != null,
          showDialog: true,
        );

      case BluetoothException():
        return ExceptionResponse(
          title: exception.title,
          message: 'Bluetooth is disabled.\nEnable Bluetooth and retry.',
          icon: Icons.bluetooth_disabled_rounded,
          severity: exception.severity,
          action: 'Enable',
          retryButton: true,
          showDialog: true,
        );

      case PaymentException():
        String msg = exception.message;
        if (code == ErrorCodes.paymentFailed) {
          msg = 'Received amount is less than the bill amount.';
        } else if (code == ErrorCodes.splitPaymentInvalid) {
          msg = 'Cash + UPI amount must equal the bill total.';
        } else if (code == 'UPI_TIMEOUT') {
          msg = 'Payment verification timed out.\nPlease verify payment before retrying.';
        }
        return ExceptionResponse(
          title: exception.title,
          message: msg,
          icon: Icons.payment_outlined,
          severity: exception.severity,
          showSnackbar: true,
        );

      case BusinessConfigurationException():
        return ExceptionResponse(
          title: exception.title,
          message: 'Business configuration is incomplete.\nPlease complete setup before continuing.',
          icon: Icons.settings_applications_outlined,
          severity: exception.severity,
          showDialog: true,
        );

      case ImportException():
        return ExceptionResponse(
          title: exception.title,
          message: exception.message,
          icon: Icons.file_download_outlined,
          severity: exception.severity,
          action: 'Download Report',
          showDialog: true,
        );

      default:
        return ExceptionResponse(
          title: exception.title,
          message: exception.message,
          icon: Icons.error_outline_rounded,
          severity: exception.severity,
          showDialog: exception.severity == ErrorSeverity.error || exception.severity == ErrorSeverity.critical,
          showSnackbar: exception.severity == ErrorSeverity.warning || exception.severity == ErrorSeverity.info,
        );
    }
  }
}
