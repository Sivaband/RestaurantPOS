import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/features/setting/models/printer_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PrinterConnectionType { bluetooth, wifi, usb }

extension PrinterConnectionTypeX on PrinterConnectionType {
  String get label {
    switch (this) {
      case PrinterConnectionType.bluetooth:
        return 'Bluetooth';
      case PrinterConnectionType.wifi:
        return 'WiFi';
      case PrinterConnectionType.usb:
        return 'USB';
    }
  }

  static PrinterConnectionType fromLabel(String value) {
    switch (value.trim().toLowerCase()) {
      case 'bluetooth':
        return PrinterConnectionType.bluetooth;
      case 'wifi':
      case 'wi-fi':
        return PrinterConnectionType.wifi;
      case 'usb':
        return PrinterConnectionType.usb;
      default:
        return PrinterConnectionType.bluetooth;
    }
  }
}

class PrinterScanState {
  final List<PrinterDevice> printers;
  final bool isScanning;
  final PrinterDevice? selectedPrinter;
  final PrinterConnectionType selectedType;
  final String? errorMessage;

  const PrinterScanState({
    this.printers = const [],
    this.isScanning = false,
    this.selectedPrinter,
    this.selectedType = PrinterConnectionType.bluetooth,
    this.errorMessage,
  });

  PrinterScanState copyWith({
    List<PrinterDevice>? printers,
    bool? isScanning,
    PrinterDevice? selectedPrinter,
    bool clearSelectedPrinter = false,
    PrinterConnectionType? selectedType,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PrinterScanState(
      printers: printers ?? this.printers,
      isScanning: isScanning ?? this.isScanning,
      selectedPrinter: clearSelectedPrinter
          ? null
          : (selectedPrinter ?? this.selectedPrinter),
      selectedType: selectedType ?? this.selectedType,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final printerControllerProvider =
    StateNotifierProvider<PrinterController, PrinterScanState>(
  (ref) => PrinterController(),
);

class PrinterController extends StateNotifier<PrinterScanState> {
  PrinterController() : super(const PrinterScanState()) {
    _restorePersistedSelection();
  }

  Future<void> scanPrinters(String typeLabel) async {
    final type = PrinterConnectionTypeX.fromLabel(typeLabel);

    state = state.copyWith(
      isScanning: true,
      selectedType: type,
      printers: const [],
      clearError: true,
    );

    try {
      // TODO: Replace with platform-specific discovery APIs.
      await Future.delayed(const Duration(seconds: 2));

      state = state.copyWith(
        isScanning: false,
        printers: _mockDiscovery(type),
      );
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        errorMessage: 'Failed to scan printers: $e',
      );
    }
  }

  List<PrinterDevice> _mockDiscovery(PrinterConnectionType type) {
    switch (type) {
      case PrinterConnectionType.bluetooth:
        return const [
          PrinterDevice(name: 'TVS RP 3200', address: '00:11:22:33'),
          PrinterDevice(name: 'POS-58BT', address: 'AA:BB:CC:DD'),
        ];
      case PrinterConnectionType.wifi:
        return const [
          PrinterDevice(name: 'Epson T82', address: '192.168.1.120'),
          PrinterDevice(name: 'XP-N160I', address: '192.168.1.121'),
        ];
      case PrinterConnectionType.usb:
        return const [
          PrinterDevice(name: 'USB Thermal Printer', address: 'USB:001:004'),
        ];
    }
  }

  void selectPrinter(PrinterDevice printer) {
    state = state.copyWith(selectedPrinter: printer);
    _persistSelection(printer);
  }

  Future<void> _persistSelection(PrinterDevice printer) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('printer_name', printer.name);
      await prefs.setString('printer_address', printer.address);
    } catch (_) {}
  }

  Future<void> _restorePersistedSelection() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString('printer_name');
      final address = prefs.getString('printer_address');
      if (name != null && address != null) {
        state = state.copyWith(selectedPrinter: PrinterDevice(name: name, address: address));
      }
    } catch (_) {}
  }

  void clearSelection() {
    state = state.copyWith(clearSelectedPrinter: true);
  }
}

