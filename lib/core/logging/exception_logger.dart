import 'package:flutter/foundation.dart';
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/logging/log_level.dart';

class ExceptionLogger {
  static void log(Object exception, [StackTrace? stackTrace, LogLevel level = LogLevel.error]) {
    // In release mode, only log Error and Critical levels
    if (kReleaseMode && level != LogLevel.error && level != LogLevel.critical) {
      return;
    }

    final now = DateTime.now().toIso8601String();
    
    String screen = 'N/A';
    String feature = 'N/A';
    String user = 'N/A';
    String shop = 'N/A';
    String errorCode = 'N/A';
    String message = exception.toString();
    String contextStr = 'N/A';
    String traceStr = stackTrace?.toString() ?? 'N/A';

    if (exception is AppException) {
      screen = exception.context.screen ?? 'N/A';
      feature = exception.context.feature ?? 'N/A';
      user = exception.context.employeeId ?? 'N/A';
      shop = exception.context.shopId ?? 'N/A';
      errorCode = exception.errorCode;
      message = exception.message;
      contextStr = _maskSensitiveData(exception.context.toMap()).toString();
      traceStr = exception.stackTrace?.toString() ?? stackTrace?.toString() ?? 'N/A';
    }

    final logOutput = '''
--------------------------------
Time: $now
Level: ${level.name.toUpperCase()}
Screen: $screen
Feature: $feature
User: $user
Shop: $shop
Error Code: $errorCode
Message: $message
Context: $contextStr
StackTrace: $traceStr
--------------------------------''';

    debugPrint(logOutput);
  }

  static dynamic _maskSensitiveData(dynamic data) {
    if (data is Map) {
      final Map<String, dynamic> masked = {};
      final sensitiveKeys = {
        'password',
        'token',
        'authorization',
        'refreshtoken',
        'accesstoken',
        'secret',
        'jwt',
        'apikey'
      };
      
      data.forEach((key, val) {
        if (sensitiveKeys.contains(key.toString().toLowerCase())) {
          masked[key.toString()] = '*********';
        } else {
          masked[key.toString()] = _maskSensitiveData(val);
        }
      });
      return masked;
    } else if (data is List) {
      return data.map((item) => _maskSensitiveData(item)).toList();
    }
    return data;
  }
}
