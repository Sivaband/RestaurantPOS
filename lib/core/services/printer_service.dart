import 'dart:typed_data';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../../features/checkout/view_models/checkout_view_model.dart';

class PrinterService {
  static Future<void> printInvoice(
    BluetoothDevice device,
    CheckoutState state, {
    required String shopName,
    required String address,
    required String phone,
  }) async {
    BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;

    bool? isConnected = await bluetooth.isConnected;

    if (isConnected != true) {
      // 1. Silently try to clear any ghost connections
      try {
        await bluetooth.disconnect();
      } catch (_) {
        // Ignore errors here. If it throws, it just means it was already fully disconnected!
      }

      // 2. Now attempt the actual connection
      try {
        await bluetooth.connect(device);
        // Give the Bluetooth socket a tiny moment to stabilize
        await Future.delayed(const Duration(milliseconds: 500));
      } catch (e) {
        throw Exception("Failed to connect to printer: $e");
      }
    }

    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm80, profile);

    List<int> bytes = [];

    // Reset generator to prevent buffer issues
    bytes += generator.reset();

    // ---------------- HEADER ----------------
    bytes += generator.text(
      shopName.toUpperCase(),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );

    bytes += generator.text(address,
        styles: const PosStyles(align: PosAlign.center));

    bytes += generator.text("Ph: $phone",
        styles: const PosStyles(align: PosAlign.center));

    bytes += generator.hr();

    // ---------------- INVOICE INFO ----------------
    String invoiceNo = DateTime.now().millisecondsSinceEpoch.toString();
    String date =
        "${DateTime.now().day}-${DateTime.now().month}-${DateTime.now().year}";

    bytes += generator.row([
      PosColumn(text: "Invoice:", width: 6),
      PosColumn(
          text: invoiceNo,
          width: 6,
          styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.row([
      PosColumn(text: "Date:", width: 6),
      PosColumn(
          text: date, width: 6, styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.hr();

    // ---------------- TABLE HEADER ----------------
    bytes += generator.row([
      PosColumn(text: "Item", width: 5, styles: const PosStyles(bold: true)),
      PosColumn(
          text: "Qty",
          width: 2,
          styles: const PosStyles(bold: true, align: PosAlign.center)),
      PosColumn(
          text: "Rate",
          width: 2,
          styles: const PosStyles(bold: true, align: PosAlign.right)),
      PosColumn(
          text: "Amt",
          width: 3,
          styles: const PosStyles(bold: true, align: PosAlign.right)),
    ]);

    bytes += generator.hr();

    // ---------------- ITEMS ----------------
    double subtotal = 0;

    for (var item in state.items) {
      double amount = item.price * item.quantity;
      subtotal += amount;

      bytes += generator.row([
        PosColumn(text: item.name, width: 5),
        PosColumn(
            text: item.quantity.toString(),
            width: 2,
            styles: const PosStyles(align: PosAlign.center)),
        PosColumn(
            text: item.price.toStringAsFixed(2),
            width: 2,
            styles: const PosStyles(align: PosAlign.right)),
        PosColumn(
            text: amount.toStringAsFixed(2),
            width: 3,
            styles: const PosStyles(align: PosAlign.right)),
      ]);
    }

    bytes += generator.hr();

    // ---------------- SUMMARY ----------------
    bytes += generator.row([
      PosColumn(
        text: "Total Items",
        width: 5,
      ),
      PosColumn(
        text: state.items.length.toString(),
        width: 2,
        styles: const PosStyles(align: PosAlign.center),
      ),
      PosColumn(
          text: subtotal.toStringAsFixed(2),
          width: 5, // ✅ FIXED: 5 + 2 + 5 = 12
          styles: const PosStyles(
              bold: true, align: PosAlign.right, height: PosTextSize.size2)),
    ]);
    bytes += generator.hr();

    bytes += generator.row([
      PosColumn(
          text: "TOTAL",
          width: 8,
          styles: const PosStyles(bold: true, height: PosTextSize.size2)),
      PosColumn(
          text: subtotal.toStringAsFixed(2),
          width: 4,
          styles: const PosStyles(
              bold: true, align: PosAlign.right, height: PosTextSize.size2)),
    ]);

    bytes += generator.hr();

    // ---------------- FOOTER ----------------
    bytes += generator.feed(1);

    bytes += generator.text(
      "Thank You! Visit Again",
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
      ),
    );

    bytes += generator.text(
      "Powered by Anarav Technologies",
      styles: const PosStyles(
        align: PosAlign.center,
      ),
    );

    bytes += generator.feed(1);
    bytes += generator.cut();

    bluetooth.writeBytes(Uint8List.fromList(bytes));

    // Left commented out to prevent the buffer cut-off issue we discussed!
    // await bluetooth.disconnect();
  }
}
