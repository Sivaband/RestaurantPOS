import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:pos_bill/core/logging/exception_logger.dart';
import 'package:pos_bill/core/logging/log_level.dart';

class GlobalExceptionHandler {
  static void initialize() {
    // 1. Capture Flutter framework errors
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      ExceptionLogger.log(
        details.exception,
        details.stack,
        LogLevel.critical,
      );
    };

    // 2. Capture platform/engine level asynchronous errors
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      ExceptionLogger.log(
        error,
        stack,
        LogLevel.critical,
      );
      return true; // Tells the framework we handled the error
    };
  }

  // 3. Helper to wrap runZonedGuarded
  static void runSafe(Function() appRunner) {
    runZonedGuarded(() {
      initialize();
      appRunner();
    }, (Object error, StackTrace stack) {
      ExceptionLogger.log(
        error,
        stack,
        LogLevel.critical,
      );
    });
  }
}
