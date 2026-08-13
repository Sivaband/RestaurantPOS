import '../models/printer_device.dart';
import '../models/print_performance_metrics.dart';

abstract class BasePrinterService {
  String get engineName;
  Future<bool> connect(PrinterDevice device);
  Future<void> disconnect();
  Future<void> write(List<int> bytes);
  Future<List<PrinterDevice>> scan();
  bool get isConnected;

  Future<PrintPerformanceMetrics> printWithMetrics(List<int> bytes, PrinterDevice device) async {
    final startTime = DateTime.now();
    await write(bytes);
    final duration = DateTime.now().difference(startTime).inMilliseconds;
    return PrintPerformanceMetrics(
      spoolingTimeMs: duration,
      totalDurationMs: duration,
      bytesSent: bytes.length,
      bytesWritten: bytes.length,
      engineName: engineName,
    );
  }
}
