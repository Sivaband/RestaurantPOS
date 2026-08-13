import 'package:pos_bill/core/exceptions/error_severity.dart';
import 'package:pos_bill/core/models/exception_context.dart';

sealed class AppException implements Exception {
  final String message;
  final String title;
  final String errorCode;
  final ErrorSeverity severity;
  final bool retryable;
  final DateTime timestamp;
  final Object? originalException;
  final StackTrace? stackTrace;
  final ExceptionContext context;
  final String? cause;

  AppException({
    required this.message,
    required this.title,
    required this.errorCode,
    required this.severity,
    this.retryable = false,
    DateTime? timestamp,
    this.originalException,
    this.stackTrace,
    this.context = const ExceptionContext(),
    this.cause,
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  String toString() => '$runtimeType: [$errorCode] $title - $message (Severity: $severity)';
}

class NetworkException extends AppException {
  NetworkException({
    required String message,
    String title = 'No Internet',
    String errorCode = 'NETWORK_OFFLINE',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = true,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class TimeoutException extends AppException {
  TimeoutException({
    required String message,
    String title = 'Request Timeout',
    String errorCode = 'NETWORK_TIMEOUT',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = true,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class DatabaseException extends AppException {
  DatabaseException({
    required String message,
    String title = 'Database Error',
    String errorCode = 'DATABASE_ERROR',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class AuthenticationException extends AppException {
  AuthenticationException({
    required String message,
    String title = 'Authentication Failed',
    String errorCode = 'AUTH_INVALID',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class PermissionException extends AppException {
  PermissionException({
    required String message,
    String title = 'Permission Denied',
    String errorCode = 'PERMISSION_DENIED',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class ValidationException extends AppException {
  ValidationException({
    required String message,
    String title = 'Validation Error',
    String errorCode = 'VALIDATION_ERROR',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class StockException extends AppException {
  StockException({
    required String message,
    String title = 'Insufficient Stock',
    String errorCode = 'INSUFFICIENT_STOCK',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class OrderException extends AppException {
  OrderException({
    required String message,
    String title = 'Order Processing Error',
    String errorCode = 'ORDER_NOT_FOUND',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class CustomerException extends AppException {
  CustomerException({
    required String message,
    String title = 'Customer Error',
    String errorCode = 'CUSTOMER_NOT_FOUND',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class EmployeeException extends AppException {
  EmployeeException({
    required String message,
    String title = 'Employee Error',
    String errorCode = 'EMPLOYEE_INACTIVE',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class InventoryException extends AppException {
  InventoryException({
    required String message,
    String title = 'Inventory Error',
    String errorCode = 'INVENTORY_ERROR',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class ProductException extends AppException {
  ProductException({
    required String message,
    String title = 'Product Error',
    String errorCode = 'PRODUCT_NOT_FOUND',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class BusinessConfigurationException extends AppException {
  BusinessConfigurationException({
    required String message,
    String title = 'Configuration Error',
    String errorCode = 'BUSINESS_CONFIGURATION_MISSING',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class PrinterException extends AppException {
  PrinterException({
    required String message,
    String title = 'Printer Error',
    String errorCode = 'PRINTER_OFFLINE',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = true,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class BluetoothException extends AppException {
  BluetoothException({
    required String message,
    String title = 'Bluetooth Error',
    String errorCode = 'BLUETOOTH_DISABLED',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = true,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class PaymentException extends AppException {
  PaymentException({
    required String message,
    String title = 'Payment Failed',
    String errorCode = 'PAYMENT_FAILED',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class ImportException extends AppException {
  ImportException({
    required String message,
    String title = 'Import Failed',
    String errorCode = 'CSV_IMPORT_FAILED',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class ExportException extends AppException {
  ExportException({
    required String message,
    String title = 'Export Failed',
    String errorCode = 'CSV_EXPORT_FAILED',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class ImageUploadException extends AppException {
  ImageUploadException({
    required String message,
    String title = 'Image Upload Failed',
    String errorCode = 'IMAGE_UPLOAD_FAILED',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = true,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class FileException extends AppException {
  FileException({
    required String message,
    String title = 'File Operation Error',
    String errorCode = 'FILE_ERROR',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class SyncException extends AppException {
  SyncException({
    required String message,
    String title = 'Sync Failed',
    String errorCode = 'SYNC_FAILED',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = true,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class LocationException extends AppException {
  LocationException({
    required String message,
    String title = 'Location Error',
    String errorCode = 'LOCATION_ERROR',
    ErrorSeverity severity = ErrorSeverity.warning,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class ShopException extends AppException {
  ShopException({
    required String message,
    String title = 'Shop Error',
    String errorCode = 'SHOP_NOT_FOUND',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}

class UnknownException extends AppException {
  UnknownException({
    required String message,
    String title = 'Unknown Error',
    String errorCode = 'UNKNOWN_ERROR',
    ErrorSeverity severity = ErrorSeverity.error,
    bool retryable = false,
    DateTime? timestamp,
    Object? originalException,
    StackTrace? stackTrace,
    ExceptionContext context = const ExceptionContext(),
    String? cause,
  }) : super(
          message: message,
          title: title,
          errorCode: errorCode,
          severity: severity,
          retryable: retryable,
          timestamp: timestamp,
          originalException: originalException,
          stackTrace: stackTrace,
          context: context,
          cause: cause,
        );
}
