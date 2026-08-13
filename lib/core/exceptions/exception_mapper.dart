import 'dart:async' as async;
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/models/exception_context.dart';

class ExceptionMapper {
  static AppException map(Object error, [ExceptionContext context = const ExceptionContext()]) {
    if (error is AppException) {
      return error;
    }

    if (error is supabase.PostgrestException) {
      return DatabaseException(
        message: error.message,
        errorCode: error.code ?? ErrorCodes.unknownError,
        originalException: error,
        context: context,
        cause: error.details?.toString() ?? error.hint,
      );
    }

    if (error is supabase.AuthException) {
      final code = error.statusCode?.toString() ?? ErrorCodes.authInvalid;
      return AuthenticationException(
        message: error.message,
        errorCode: code,
        originalException: error,
        context: context,
      );
    }

    if (error is SocketException) {
      return NetworkException(
        message: 'No internet connection. Check your network and try again.',
        errorCode: ErrorCodes.networkOffline,
        originalException: error,
        context: context,
        cause: error.message,
      );
    }

    if (error is HttpException) {
      return NetworkException(
        message: 'HTTP service communication failed.',
        errorCode: ErrorCodes.networkOffline,
        originalException: error,
        context: context,
        cause: error.message,
      );
    }

    if (error is async.TimeoutException) {
      return TimeoutException(
        message: 'Request timed out. Please try again.',
        errorCode: ErrorCodes.networkTimeout,
        originalException: error,
        context: context,
        cause: error.message,
      );
    }

    if (error is FileSystemException) {
      return FileException(
        message: 'Local file storage access failed.',
        errorCode: ErrorCodes.unknownError,
        originalException: error,
        context: context,
        cause: error.message,
      );
    }

    if (error is PlatformException) {
      final lowercaseCode = error.code.toLowerCase();
      final lowercaseMsg = error.message?.toLowerCase() ?? '';
      if (lowercaseCode.contains('bluetooth') || lowercaseMsg.contains('bluetooth')) {
        return BluetoothException(
          message: error.message ?? 'Bluetooth operation failed.',
          errorCode: ErrorCodes.bluetoothDisabled,
          originalException: error,
          context: context,
          cause: error.details?.toString(),
        );
      }
      if (lowercaseCode.contains('printer') || lowercaseMsg.contains('printer')) {
        return PrinterException(
          message: error.message ?? 'Printer interface failed.',
          errorCode: ErrorCodes.printerOffline,
          originalException: error,
          context: context,
          cause: error.details?.toString(),
        );
      }
    }

    return UnknownException(
      message: error.toString(),
      errorCode: ErrorCodes.unknownError,
      originalException: error,
      context: context,
    );
  }
}
