import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class LogEntry {
  final DateTime timestamp;
  final String transport;
  final String message;
  final String? status;
  final int? durationMs;
  final String? details;
  final String? errorCategory;
  final String? stackTrace;
  final Map<String, dynamic>? extraInfo;

  LogEntry({
    required this.timestamp,
    required this.transport,
    required this.message,
    this.status,
    this.durationMs,
    this.details,
    this.errorCategory,
    this.stackTrace,
    this.extraInfo,
  });

  @override
  String toString() {
    final timeStr = "${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}:${timestamp.second.toString().padLeft(2, '0')}";
    var str = "[$timeStr] [$transport] $message";
    if (errorCategory != null) {
      str += " | CATEGORY: $errorCategory";
    }
    if (durationMs != null) {
      str += " (${durationMs}ms)";
    }
    if (status != null) {
      str += " | Status: $status";
    }
    if (details != null && details!.isNotEmpty) {
      str += "\nDetails:\n$details";
    }
    if (extraInfo != null && extraInfo!.isNotEmpty) {
      str += "\nExtra Data: $extraInfo";
    }
    if (stackTrace != null && stackTrace!.isNotEmpty) {
      str += "\nStack Trace:\n$stackTrace";
    }
    return str;
  }
}

class PrinterLogger extends ChangeNotifier {
  static final PrinterLogger instance = PrinterLogger._internal();

  PrinterLogger._internal();

  final List<LogEntry> _logs = [];

  List<LogEntry> get logs => List.unmodifiable(_logs);

  void log({
    required String transport,
    required String message,
    String? status,
    int? durationMs,
    String? details,
    String? errorCategory,
    Map<String, dynamic>? extraInfo,
  }) {
    final entry = LogEntry(
      timestamp: DateTime.now(),
      transport: transport,
      message: message,
      status: status,
      durationMs: durationMs,
      details: details,
      errorCategory: errorCategory,
      extraInfo: extraInfo,
    );

    _logs.insert(0, entry);
    if (_logs.length > 200) {
      _logs.removeLast();
    }

    developer.log(entry.toString(), name: 'PrinterLogger');
    notifyListeners();
  }

  void logException({
    required Object error,
    StackTrace? stackTrace,
    required String category,
    String? method,
    Map<String, dynamic>? extraInfo,
  }) {
    final entry = LogEntry(
      timestamp: DateTime.now(),
      transport: 'EXCEPTION',
      message: '${method != null ? "[$method] " : ""}$error',
      status: 'ERROR',
      errorCategory: category,
      stackTrace: stackTrace?.toString(),
      details: error.toString(),
      extraInfo: extraInfo,
    );

    _logs.insert(0, entry);
    if (_logs.length > 200) {
      _logs.removeLast();
    }

    developer.log(entry.toString(), name: 'PrinterLogger', error: error, stackTrace: stackTrace);
    notifyListeners();
  }

  void clear() {
    _logs.clear();
    notifyListeners();
  }

  String exportLogs() {
    return _logs.map((e) => e.toString()).join("\n\n----------------------------------------\n\n");
  }
}
