import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:image/image.dart' as img;
import '../../features/checkout/view_models/checkout_view_model.dart';
import '../../features/checkout/models/payment_method.dart';
import 'models/printer_capabilities.dart';
import 'models/printer_device.dart';
import 'templates/base_receipt_template.dart';
import 'templates/test_receipt_template.dart';

class ReceiptBuilder {
  static Future<ReceiptTemplateData> buildTestReceipt({
    required PrinterPaperWidth paperWidth,
    required PrinterCapabilities capabilities,
    String storeName = "STORE NAME",
    String itemName = "Test Item",
    int qty = 1,
    double price = 100.0,
  }) async {
    final template = TestReceiptTemplate(
      storeName: storeName,
      itemName: itemName,
      qty: qty,
      price: price,
    );
    return await template.build(
      paperWidth: paperWidth,
      capabilities: capabilities,
    );
  }

  static String _safeText(String text) {
    // Replace Rupee symbol with Rs.
    String sanitized = text.replaceAll('₹', 'Rs.');
    // Replace other characters outside Latin-1 (code point > 255) with safe equivalent or '?'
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

  static Future<List<int>> buildInvoiceBytes({
    required CheckoutState state,
    required PrinterPaperWidth paperWidth,
    required PrinterCapabilities capabilities,
    required String shopName,
    required String address,
    required String phone,
    required String? upiId,
    required String? merchantName,
    required bool enableUpiQr,
    required bool printQrOnReceipt,
    required double upiAmount,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(
      paperWidth == PrinterPaperWidth.mm58 ? PaperSize.mm58 : PaperSize.mm80,
      profile,
    );

    final safeShopName = _safeText(shopName);
    final safeAddress = _safeText(address);
    final safePhone = _safeText(phone);

    List<int> bytes = [];
    bytes += generator.reset();

    // ---------------- HEADER ----------------
    bytes += generator.text(
      safeShopName.toUpperCase(),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );

    bytes += generator.text(
      safeAddress,
      styles: const PosStyles(align: PosAlign.center),
    );

    bytes += generator.text(
      "Ph: $safePhone",
      styles: const PosStyles(align: PosAlign.center),
    );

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
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);

    bytes += generator.row([
      PosColumn(text: "Date:", width: 6),
      PosColumn(
        text: date,
        width: 6,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);

    bytes += generator.hr();

    // ---------------- TABLE HEADER ----------------
    bytes += generator.row([
      PosColumn(text: "Item", width: 5, styles: const PosStyles(bold: true)),
      PosColumn(
        text: "Qty",
        width: 2,
        styles: const PosStyles(bold: true, align: PosAlign.center),
      ),
      PosColumn(
        text: "Rate",
        width: 2,
        styles: const PosStyles(bold: true, align: PosAlign.right),
      ),
      PosColumn(
        text: "Amt",
        width: 3,
        styles: const PosStyles(bold: true, align: PosAlign.right),
      ),
    ]);

    bytes += generator.hr();

    // ---------------- ITEMS ----------------
    double subtotal = 0;

    for (var item in state.items) {
      double amount = item.price * item.quantity;
      subtotal += amount;

      bytes += generator.row([
        PosColumn(text: _safeText(item.name), width: 5),
        PosColumn(
          text: item.quantity.toString(),
          width: 2,
          styles: const PosStyles(align: PosAlign.center),
        ),
        PosColumn(
          text: item.price.toStringAsFixed(2),
          width: 2,
          styles: const PosStyles(align: PosAlign.right),
        ),
        PosColumn(
          text: amount.toStringAsFixed(2),
          width: 3,
          styles: const PosStyles(align: PosAlign.right),
        ),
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
        width: 5,
        styles: const PosStyles(
          bold: true,
          align: PosAlign.right,
        ),
      ),
    ]);
    bytes += generator.hr();

    final totalStr = _safeText(capabilities.supportsUtf8 ? "₹${subtotal.toStringAsFixed(2)}" : "Rs.${subtotal.toStringAsFixed(2)}");

    bytes += generator.row([
      PosColumn(
        text: "TOTAL",
        width: 6,
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
      ),
      PosColumn(
        text: totalStr,
        width: 6,
        styles: const PosStyles(
          bold: true,
          align: PosAlign.right,
          height: PosTextSize.size2,
        ),
      ),
    ]);

    bytes += generator.hr();

    // ---------------- PAYMENT DETAILS ----------------
    if (state.selectedMethod == PaymentMethod.split) {
      bytes += generator.text(
        "Payment Details",
        styles: const PosStyles(bold: true, align: PosAlign.center),
      );
      bytes += generator.feed(1);

      if (state.splitCash > 0) {
        bytes += generator.row([
          PosColumn(text: "Cash", width: 6),
          PosColumn(
            text: state.splitCash.toStringAsFixed(2),
            width: 6,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }

      if (state.splitUpi > 0) {
        bytes += generator.row([
          PosColumn(text: "UPI", width: 6),
          PosColumn(
            text: state.splitUpi.toStringAsFixed(2),
            width: 6,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }

      bytes += generator.hr();
      bytes += generator.row([
        PosColumn(
            text: "Total Paid", width: 6, styles: const PosStyles(bold: true)),
        PosColumn(
          text: state.totalPaid.toStringAsFixed(2),
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]);
    } else if (state.selectedMethod == PaymentMethod.cash) {
      bytes += generator.row([
        PosColumn(text: "Payment Method:", width: 6),
        PosColumn(
          text: "Cash",
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]);

      if (state.cashReceived > 0) {
        bytes += generator.row([
          PosColumn(text: "Received:", width: 6),
          PosColumn(
            text: state.cashReceived.toStringAsFixed(2),
            width: 6,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }

      if (state.change > 0) {
        bytes += generator.row([
          PosColumn(text: "Change:", width: 6),
          PosColumn(
            text: state.change.toStringAsFixed(2),
            width: 6,
            styles: const PosStyles(align: PosAlign.right, bold: true),
          ),
        ]);
      }
    } else {
      bytes += generator.row([
        PosColumn(text: "Payment Method:", width: 6),
        PosColumn(
          text: "UPI",
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]);
    }

    bytes += generator.hr();

    // ---------------- DYNAMIC UPI QR CODE ----------------
    final isUpi = state.selectedMethod == PaymentMethod.upi ||
        state.selectedMethod == PaymentMethod.split;
    if (isUpi &&
        enableUpiQr &&
        printQrOnReceipt &&
        upiId != null &&
        upiId.trim().isNotEmpty &&
        upiAmount > 0) {
      final String merchant =
          merchantName != null && merchantName.trim().isNotEmpty
              ? merchantName
              : shopName;
      final String encodedMerchant = Uri.encodeComponent(merchant);
      final String upiUrl =
          "upi://pay?pa=${upiId.trim()}&pn=$encodedMerchant&am=${upiAmount.toStringAsFixed(2)}&cu=INR&tn=$invoiceNo";

      bytes += generator.text(
        "Scan & Pay",
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
      bytes += generator.feed(1);

      try {
        final qrValidationResult = QrValidator.validate(
          data: upiUrl,
          version: QrVersions.auto,
          errorCorrectionLevel: QrErrorCorrectLevel.L,
        );

        if (qrValidationResult.status == QrValidationStatus.valid) {
          final qrCode = qrValidationResult.qrCode!;
          final qrImage = QrImage(qrCode);
          final moduleCount = qrCode.moduleCount;

          final scale = paperWidth == PrinterPaperWidth.mm58 ? 4 : 5;
          final border = 4 * scale;
          final imageSize = moduleCount * scale + 2 * border;

          final image = img.Image(width: imageSize, height: imageSize);
          final whiteColor = img.ColorRgb8(255, 255, 255);
          final blackColor = img.ColorRgb8(0, 0, 0);
          img.fill(image, color: whiteColor);

          for (int y = 0; y < moduleCount; y++) {
            for (int x = 0; x < moduleCount; x++) {
              if (qrImage.isDark(y, x)) {
                for (int dy = 0; dy < scale; dy++) {
                  for (int dx = 0; dx < scale; dx++) {
                    image.setPixel(
                      x * scale + border + dx,
                      y * scale + border + dy,
                      blackColor,
                    );
                  }
                }
              }
            }
          }

          bytes += generator.image(image, align: PosAlign.center);
        }
      } catch (e) {
        // QR rendering error fallback handled silently
      }

      bytes += generator.feed(1);
      bytes += generator.text(
        "UPI ID: ${upiId.trim()}",
        styles: const PosStyles(align: PosAlign.center),
      );
      bytes += generator.text(
        "Amount: Rs. ${upiAmount.toStringAsFixed(2)}",
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
      bytes += generator.feed(1);
      bytes += generator.hr();
    }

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

    if (capabilities.hasCut) {
      bytes += generator.cut();
    }

    return bytes;
  }
}
