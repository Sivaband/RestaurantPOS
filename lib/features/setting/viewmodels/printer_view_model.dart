// Manages the currently selected printer size
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:pos_bill/features/setting/models/printer_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

final selectedPrinterSizeProvider =
    StateProvider<PrinterSize>((ref) => PrinterSize.mm58);

final selectedPrinterProvider = StateNotifierProvider<SelectedPrinterController, Printer?>((ref) {
  return SelectedPrinterController();
});

final selectedPrinterLabelProvider = Provider<String>((ref) {
  final printer = ref.watch(selectedPrinterProvider);
  if (printer == null) return 'No printer connected';
  final location = (printer.location ?? '').trim();
  if (location.isNotEmpty) {
    return '${printer.name} ($location)';
  }
  return printer.name;
});

class SelectedPrinterController extends StateNotifier<Printer?> {
  SelectedPrinterController(): super(null) {
    _restore();
  }

  Future<void> setPrinter(Printer? p) async {
    state = p;
    final prefs = await SharedPreferences.getInstance();
    if (p == null) {
      await prefs.remove('printer_info');
      return;
    }
    final map = {
      'name': p.name,
      'location': p.location,
    };
    await prefs.setString('printer_info', jsonEncode(map));
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('printer_info');
      if (jsonStr == null) return;
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final name = map['name'] as String?;
      final location = map['location'] as String?;
      if (name == null) return;
      // Try to reconstruct a Printer. The printing.Printer constructor is not documented here,
      // but the following uses the available named constructor.
      state = Printer(name: name, url: '', location: location);
    } catch (_) {
      // ignore
    }
  }
}

// Mock data for the demo receipt
final receiptDemoProvider = Provider<String>((ref) {
  final size = ref.watch(selectedPrinterSizeProvider);
  return """
  ${size.name} RECEIPT DEMO
  --------------------------
  Item 1         \$10.00
  Item 2         \$25.00
  --------------------------
  TOTAL          \$35.00
  """;
});


// Add this alongside your existing providers
final selectedBtDeviceProvider =
    StateNotifierProvider<BtDeviceNotifier, BluetoothDevice?>(
        (ref) => BtDeviceNotifier());

class BtDeviceNotifier extends StateNotifier<BluetoothDevice?> {
  BtDeviceNotifier() : super(null);

  Future<void> setDevice(BluetoothDevice? device) async {
    state = device;
    final prefs = await SharedPreferences.getInstance();
    if (device == null) {
      await prefs.remove('saved_printer_mac');
    } else {
      await prefs.setString('saved_printer_mac', device.remoteId.str);
    }
  }
}