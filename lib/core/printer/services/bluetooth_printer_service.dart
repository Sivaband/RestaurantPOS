import 'dart:typed_data';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import '../models/printer_device.dart';
import '../printer_logger.dart';
import 'base_printer_service.dart';

class BluetoothPrinterService extends BasePrinterService {
  final BlueThermalPrinter _bluetooth = BlueThermalPrinter.instance;
  PrinterDevice? _currentDevice;
  bool _isConnected = false;

  @override
  String get engineName => "Bluetooth RFCOMM Engine";

  @override
  bool get isConnected => _isConnected;

  PrinterDevice? get currentDevice => _currentDevice;

  @override
  Future<bool> connect(PrinterDevice device) async {
    final startTime = DateTime.now();
    _currentDevice = device;
    PrinterLogger.instance.log(
      transport: 'Bluetooth',
      message: 'Connecting to Bluetooth thermal printer: ${device.name} (${device.address})',
    );

    try {
      bool? connected = await _bluetooth.isConnected;
      if (connected == true) {
        try {
          await _bluetooth.disconnect();
        } catch (_) {}
      }

      final btDevice = BluetoothDevice(device.name, device.address);
      await _bluetooth.connect(btDevice);

      bool? verifiedConnected = await _bluetooth.isConnected;
      _isConnected = verifiedConnected == true;

      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.log(
        transport: 'Bluetooth',
        message: 'Connection result: $_isConnected',
        status: _isConnected ? 'SUCCESS' : 'FAILED',
        durationMs: duration,
      );

      return _isConnected;
    } catch (e, stackTrace) {
      _isConnected = false;
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Bluetooth Connection Error',
        method: 'connect',
      );
      return false;
    }
  }

  @override
  Future<void> disconnect() async {
    PrinterLogger.instance.log(
      transport: 'Bluetooth',
      message: 'Disconnecting Bluetooth printer',
    );
    try {
      await _bluetooth.disconnect();
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Bluetooth Disconnect Error',
        method: 'disconnect',
      );
    } finally {
      _isConnected = false;
      _currentDevice = null;
    }
  }

  @override
  Future<void> write(List<int> bytes) async {
    final startTime = DateTime.now();
    if (!_isConnected) {
      PrinterLogger.instance.log(
        transport: 'Bluetooth',
        message: 'Attempted to write to disconnected Bluetooth printer',
        status: 'FAILED',
      );
      throw Exception('Bluetooth printer not connected');
    }

    try {
      await _bluetooth.writeBytes(Uint8List.fromList(bytes));
      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.log(
        transport: 'Bluetooth',
        message: 'Sent ${bytes.length} bytes successfully over Bluetooth',
        status: 'SUCCESS',
        durationMs: duration,
      );
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Bluetooth Write Error',
        method: 'write',
        extraInfo: {'bytesLength': bytes.length},
      );
      rethrow;
    }
  }

  @override
  Future<List<PrinterDevice>> scan() async {
    final startTime = DateTime.now();
    PrinterLogger.instance.log(
      transport: 'Bluetooth',
      message: 'Scanning for paired Bluetooth thermal devices...',
    );

    try {
      final List<BluetoothDevice> devices = await _bluetooth.getBondedDevices();
      final List<PrinterDevice> list = devices.map((d) {
        return PrinterDevice(
          name: d.name ?? 'Unknown Bluetooth Device',
          address: d.address ?? '',
          transport: PrinterTransportType.bluetooth,
        );
      }).toList();

      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.log(
        transport: 'Bluetooth',
        message: 'Found ${list.length} Bluetooth devices',
        status: 'SUCCESS',
        durationMs: duration,
      );

      return list;
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Bluetooth Scan Error',
        method: 'scan',
      );
      return [];
    }
  }
}
