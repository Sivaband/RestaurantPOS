import '../models/printer_device.dart';
import '../printer_logger.dart';
import 'base_printer_service.dart';

BasePrinterService createUsbPrinterService() => UsbPrinterServiceStub();

class UsbPrinterServiceStub extends BasePrinterService {
  @override
  String get engineName => "USB Stub (Web/Unsupported)";

  @override
  bool get isConnected => false;

  @override
  Future<bool> connect(PrinterDevice device) async {
    PrinterLogger.instance.log(
      transport: 'USB',
      message: 'USB printer connection is not supported on Web.',
      status: 'FAILED',
    );
    return false;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> write(List<int> bytes) async {
    PrinterLogger.instance.log(
      transport: 'USB',
      message: 'USB printing is not supported on Web.',
      status: 'FAILED',
    );
  }

  @override
  Future<List<PrinterDevice>> scan() async {
    PrinterLogger.instance.log(
      transport: 'USB',
      message: 'USB printer scan is not supported on Web.',
    );
    return [];
  }
}
