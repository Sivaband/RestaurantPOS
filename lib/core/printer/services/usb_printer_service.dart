import '../models/print_performance_metrics.dart';
import '../models/printer_device.dart';
import 'base_printer_service.dart';

import 'usb_printer_service_stub.dart'
    if (dart.library.ffi) 'usb_printer_service_native.dart' as impl;

class UsbPrinterService extends BasePrinterService {
  final BasePrinterService _delegate = impl.createUsbPrinterService();

  @override
  String get engineName => _delegate.engineName;

  @override
  bool get isConnected => _delegate.isConnected;

  @override
  Future<bool> connect(PrinterDevice device) => _delegate.connect(device);

  @override
  Future<void> disconnect() => _delegate.disconnect();

  @override
  Future<void> write(List<int> bytes) => _delegate.write(bytes);

  @override
  Future<List<PrinterDevice>> scan() => _delegate.scan();

  @override
  Future<PrintPerformanceMetrics> printWithMetrics(List<int> bytes, PrinterDevice device) =>
      _delegate.printWithMetrics(bytes, device);
}
