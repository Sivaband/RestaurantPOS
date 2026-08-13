import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;
import '../models/printer_device.dart';
import 'base_printer_service.dart';
import 'usb_printer_service.dart';

class RasterBitmapEngine extends BasePrinterService {
  final BasePrinterService _underlyingTransport = UsbPrinterService();

  @override
  String get engineName => "ESC/POS Bitmap Raster Engine (UTF-8 & ₹ Support)";

  @override
  bool get isConnected => _underlyingTransport.isConnected;

  @override
  Future<bool> connect(PrinterDevice device) => _underlyingTransport.connect(device);

  @override
  Future<void> disconnect() => _underlyingTransport.disconnect();

  @override
  Future<List<PrinterDevice>> scan() => _underlyingTransport.scan();

  @override
  Future<void> write(List<int> bytes) async {
    // Write raster payload directly to transport
    await _underlyingTransport.write(bytes);
  }

  /// Converts UTF-8 string text into an ESC/POS raster image payload
  Future<List<int>> generateRasterBitmapBytes(String text, {required PrinterPaperWidth paperWidth}) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(
      paperWidth == PrinterPaperWidth.mm58 ? PaperSize.mm58 : PaperSize.mm80,
      profile,
    );

    final width = paperWidth == PrinterPaperWidth.mm58 ? 384 : 576;
    final lines = text.split('\n');
    final height = lines.length * 28 + 40;

    final image = img.Image(width: width, height: height);
    final whiteColor = img.ColorRgb8(255, 255, 255);
    final blackColor = img.ColorRgb8(0, 0, 0);

    img.fill(image, color: whiteColor);

    // Draw text representation
    int yOffset = 10;
    for (var line in lines) {
      img.drawString(
        image,
        line,
        font: img.arial24,
        x: 10,
        y: yOffset,
        color: blackColor,
      );
      yOffset += 28;
    }

    List<int> bytes = [];
    bytes += generator.reset();
    bytes += generator.image(image);
    bytes += generator.feed(2);
    bytes += generator.cut();

    return bytes;
  }
}
