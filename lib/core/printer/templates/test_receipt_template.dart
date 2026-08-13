import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import '../models/printer_capabilities.dart';
import '../models/printer_device.dart';
import 'base_receipt_template.dart';

class TestReceiptTemplate implements BaseReceiptTemplate {
  final String storeName;
  final String itemName;
  final int qty;
  final double price;

  const TestReceiptTemplate({
    this.storeName = "STORE NAME",
    this.itemName = "Test Item",
    this.qty = 1,
    this.price = 100.0,
  });

  @override
  Future<ReceiptTemplateData> build({
    required PrinterPaperWidth paperWidth,
    required PrinterCapabilities capabilities,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(
      paperWidth == PrinterPaperWidth.mm58 ? PaperSize.mm58 : PaperSize.mm80,
      profile,
    );

    final now = DateTime.now();
    final dateStr = "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";
    final timeStr = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";

    List<int> bytes = [];
    bytes += generator.reset();

    final hrLine = paperWidth == PrinterPaperWidth.mm58
        ? "--------------------------------"
        : "------------------------------------------------";

    String safeText(String text) {
      String sanitized = text.replaceAll('₹', 'Rs.');
      final buffer = StringBuffer();
      for (int i = 0; i < sanitized.length; i++) {
        final codeUnit = sanitized.codeUnitAt(i);
        if (codeUnit <= 255) {
          buffer.writeCharCode(codeUnit);
        } else {
          buffer.write('?');
        }
      }
      return buffer.toString();
    }

    final safeStoreName = safeText(storeName);
    final safeItemName = safeText(itemName);

    // ---------------- STORE NAME ----------------
    bytes += generator.text(hrLine, styles: const PosStyles(align: PosAlign.center));
    bytes += generator.text(
      safeStoreName.toUpperCase(),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );
    bytes += generator.text(hrLine, styles: const PosStyles(align: PosAlign.center));
    bytes += generator.feed(1);

    // ---------------- DATE & TIME ----------------
    bytes += generator.text("Date : $dateStr", styles: const PosStyles(align: PosAlign.left));
    bytes += generator.text("Time : $timeStr", styles: const PosStyles(align: PosAlign.left));
    bytes += generator.feed(1);

    // ---------------- HEADER ----------------
    bytes += generator.row([
      PosColumn(text: "Item", width: 6, styles: const PosStyles(bold: true)),
      PosColumn(text: "Qty", width: 2, styles: const PosStyles(bold: true, align: PosAlign.center)),
      PosColumn(text: "Price", width: 4, styles: const PosStyles(bold: true, align: PosAlign.right)),
    ]);
    bytes += generator.text(hrLine, styles: const PosStyles(align: PosAlign.center));

    // ---------------- ITEM (₹ / Rs. fallback) ----------------
    final priceStr = safeText(capabilities.supportsUtf8 ? "₹${price.toInt()}" : "Rs.${price.toInt()}");
    bytes += generator.row([
      PosColumn(text: safeItemName, width: 6),
      PosColumn(text: qty.toString(), width: 2, styles: const PosStyles(align: PosAlign.center)),
      PosColumn(text: priceStr, width: 4, styles: const PosStyles(align: PosAlign.right)),
    ]);

    bytes += generator.text(hrLine, styles: const PosStyles(align: PosAlign.center));

    // ---------------- TOTAL ----------------
    bytes += generator.text(
      "Total $priceStr",
      styles: const PosStyles(
        align: PosAlign.right,
        bold: true,
        height: PosTextSize.size2,
      ),
    );
    bytes += generator.text(hrLine, styles: const PosStyles(align: PosAlign.center));
    bytes += generator.feed(1);

    // ---------------- THANK YOU ----------------
    bytes += generator.text(
      "Thank You",
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.text(hrLine, styles: const PosStyles(align: PosAlign.center));
    bytes += generator.feed(2);

    if (capabilities.hasCut) {
      bytes += generator.cut();
    }

    final rawText = StringBuffer()
      ..writeln("-----------------------------")
      ..writeln("        $storeName")
      ..writeln("-----------------------------")
      ..writeln()
      ..writeln("Date : $dateStr")
      ..writeln("Time : $timeStr")
      ..writeln()
      ..writeln("Item          Qty     Price")
      ..writeln("-----------------------------")
      ..writeln("$itemName       $qty      ₹${price.toInt()}")
      ..writeln("-----------------------------")
      ..writeln("Total ₹${price.toInt()}")
      ..writeln("-----------------------------")
      ..writeln("Thank You")
      ..writeln("-----------------------------");

    return ReceiptTemplateData(
      bytes: bytes,
      rawTextRepresentation: rawText.toString(),
    );
  }
}
