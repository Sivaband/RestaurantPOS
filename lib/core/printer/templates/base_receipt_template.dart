import '../models/printer_capabilities.dart';
import '../models/printer_device.dart';

class ReceiptTemplateData {
  final List<int> bytes;
  final String rawTextRepresentation;

  const ReceiptTemplateData({
    required this.bytes,
    required this.rawTextRepresentation,
  });
}

abstract class BaseReceiptTemplate {
  Future<ReceiptTemplateData> build({
    required PrinterPaperWidth paperWidth,
    required PrinterCapabilities capabilities,
  });
}
