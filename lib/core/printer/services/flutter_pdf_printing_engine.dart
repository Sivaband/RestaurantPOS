import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/printer_device.dart';
import '../printer_logger.dart';
import 'base_printer_service.dart';

class FlutterPdfPrintingEngine extends BasePrinterService {
  PrinterDevice? _currentDevice;

  @override
  String get engineName => "Flutter Printing Package (Windows PDF/GDI Engine)";

  @override
  bool get isConnected => _currentDevice != null;

  @override
  Future<bool> connect(PrinterDevice device) async {
    _currentDevice = device;
    PrinterLogger.instance.log(
      transport: 'PDF/GDI',
      message: 'Selected PDF system printing target: ${device.name}',
      status: 'SUCCESS',
    );
    return true;
  }

  @override
  Future<void> disconnect() async {
    _currentDevice = null;
  }

  @override
  Future<List<PrinterDevice>> scan() async {
    try {
      final printers = await Printing.listPrinters();
      return printers.map((p) {
        return PrinterDevice(
          name: p.name,
          address: p.url,
          transport: PrinterTransportType.pdf,
          driverName: p.model ?? 'System Driver',
          isDefault: p.isDefault,
          isOnline: p.isAvailable,
        );
      }).toList();
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'PDF Printer Scan Error',
        method: 'scan',
      );
      return [];
    }
  }

  @override
  Future<void> write(List<int> bytes) async {
    throw UnsupportedError('Use printPdfDocument for PDF engine');
  }

  Future<bool> printPdfDocument({
    required String title,
    required String contentText,
    required PrinterDevice device,
  }) async {
    final startTime = DateTime.now();
    try {
      final pdf = pw.Document();
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.roll80,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Header(level: 0, text: title),
                pw.Paragraph(text: contentText),
              ],
            );
          },
        ),
      );

      final pdfBytes = await pdf.save();
      final printers = await Printing.listPrinters();
      final targetPrinter = printers.firstWhere(
        (p) => p.name.toLowerCase() == device.name.toLowerCase(),
        orElse: () => printers.firstWhere((p) => p.isDefault, orElse: () => printers.first),
      );

      final success = await Printing.directPrintPdf(
        printer: targetPrinter,
        onLayout: (PdfPageFormat format) async => pdfBytes,
      );

      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.log(
        transport: 'PDF/GDI',
        message: 'Direct PDF print complete. Status: $success',
        status: success ? 'SUCCESS' : 'FAILED',
        durationMs: duration,
      );

      return success;
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'PDF Print Exception',
        method: 'printPdfDocument',
      );
      return false;
    }
  }
}
