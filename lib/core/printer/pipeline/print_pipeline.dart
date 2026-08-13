import 'dart:io';
import '../models/printer_device.dart';
import '../models/print_performance_metrics.dart';
import '../printer_logger.dart';
import '../services/base_printer_service.dart';
import '../services/usb_printer_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/raster_bitmap_engine.dart';
import '../services/flutter_pdf_printing_engine.dart';

class PrintPipeline {
  static final PrintPipeline instance = PrintPipeline._internal();
  PrintPipeline._internal();

  final UsbPrinterService _usbService = UsbPrinterService();
  final BluetoothPrinterService _btService = BluetoothPrinterService();
  final RasterBitmapEngine _rasterEngine = RasterBitmapEngine();
  final FlutterPdfPrintingEngine _pdfEngine = FlutterPdfPrintingEngine();

  /// Executes printing through the priority pipeline with automatic fallback.
  /// Pipeline Order:
  /// 1. Primary Selected Transport (Win32 RAW or USB or BT)
  /// 2. Raster Bitmap ESC/POS Engine
  /// 3. Windows System PDF Engine
  Future<PrintPerformanceMetrics> executePrintPipeline({
    required List<int> bytes,
    required PrinterDevice device,
    String? rawTextFallback,
  }) async {
    final overallStartTime = DateTime.now();
    int discoveryTimeMs = 0;
    int connectionTimeMs = 0;

    PrinterLogger.instance.log(
      transport: 'PIPELINE',
      message: 'Starting multi-engine print pipeline for ${device.name}',
    );

    // ---------------- STAGE 1: PRIMARY TRANSPORT ENGINE ----------------
    try {
      final stage1Start = DateTime.now();
      BasePrinterService primaryService = _usbService;
      if (device.transport == PrinterTransportType.bluetooth) {
        primaryService = _btService;
      }

      PrinterLogger.instance.log(
        transport: 'PIPELINE [1/3]',
        message: 'Attempting Stage 1: Primary Engine (${primaryService.engineName})',
      );

      final connected = await primaryService.connect(device);
      connectionTimeMs = DateTime.now().difference(stage1Start).inMilliseconds;

      if (connected || primaryService.isConnected) {
        final spoolStart = DateTime.now();
        await primaryService.write(bytes);
        final spoolTimeMs = DateTime.now().difference(spoolStart).inMilliseconds;
        final totalMs = DateTime.now().difference(overallStartTime).inMilliseconds;

        PrinterLogger.instance.log(
          transport: 'PIPELINE',
          message: 'Stage 1 Primary Engine Succeeded! ($totalMs ms)',
          status: 'SUCCESS',
        );

        return PrintPerformanceMetrics(
          discoveryTimeMs: discoveryTimeMs,
          connectionTimeMs: connectionTimeMs,
          spoolingTimeMs: spoolTimeMs,
          totalDurationMs: totalMs,
          bytesSent: bytes.length,
          bytesWritten: bytes.length,
          engineName: primaryService.engineName,
        );
      } else {
        PrinterLogger.instance.log(
          transport: 'PIPELINE [1/3]',
          message: 'Stage 1 primary connection failed. Falling back to Stage 2 Raster Engine...',
          status: 'FALLBACK',
        );
      }
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Stage 1 Pipeline Fallback',
        method: 'executePrintPipeline',
      );
    }

    // ---------------- STAGE 2: RASTER BITMAP ENGINE ----------------
    if (rawTextFallback != null && rawTextFallback.isNotEmpty) {
      try {
        PrinterLogger.instance.log(
          transport: 'PIPELINE [2/3]',
          message: 'Attempting Stage 2: Raster Bitmap Engine (${_rasterEngine.engineName})',
        );

        final rasterBytes = await _rasterEngine.generateRasterBitmapBytes(
          rawTextFallback,
          paperWidth: device.paperWidth,
        );

        await _rasterEngine.connect(device);
        final spoolStart = DateTime.now();
        await _rasterEngine.write(rasterBytes);
        final spoolTimeMs = DateTime.now().difference(spoolStart).inMilliseconds;
        final totalMs = DateTime.now().difference(overallStartTime).inMilliseconds;

        PrinterLogger.instance.log(
          transport: 'PIPELINE',
          message: 'Stage 2 Raster Bitmap Engine Succeeded! ($totalMs ms)',
          status: 'SUCCESS',
        );

        return PrintPerformanceMetrics(
          discoveryTimeMs: discoveryTimeMs,
          connectionTimeMs: connectionTimeMs,
          spoolingTimeMs: spoolTimeMs,
          totalDurationMs: totalMs,
          bytesSent: rasterBytes.length,
          bytesWritten: rasterBytes.length,
          engineName: _rasterEngine.engineName,
        );
      } catch (e, stackTrace) {
        PrinterLogger.instance.logException(
          error: e,
          stackTrace: stackTrace,
          category: 'Stage 2 Pipeline Fallback',
          method: 'executePrintPipeline',
        );
      }
    }

    // ---------------- STAGE 3: WINDOWS SYSTEM PDF ENGINE ----------------
    if (Platform.isWindows && rawTextFallback != null) {
      try {
        PrinterLogger.instance.log(
          transport: 'PIPELINE [3/3]',
          message: 'Attempting Stage 3: Windows PDF System Printing Engine',
        );

        final pdfSuccess = await _pdfEngine.printPdfDocument(
          title: 'POS Receipt',
          contentText: rawTextFallback,
          device: device,
        );

        if (pdfSuccess) {
          final totalMs = DateTime.now().difference(overallStartTime).inMilliseconds;
          PrinterLogger.instance.log(
            transport: 'PIPELINE',
            message: 'Stage 3 System PDF Engine Succeeded! ($totalMs ms)',
            status: 'SUCCESS',
          );

          return PrintPerformanceMetrics(
            discoveryTimeMs: discoveryTimeMs,
            connectionTimeMs: connectionTimeMs,
            spoolingTimeMs: totalMs,
            totalDurationMs: totalMs,
            bytesSent: bytes.length,
            bytesWritten: bytes.length,
            engineName: _pdfEngine.engineName,
          );
        }
      } catch (e, stackTrace) {
        PrinterLogger.instance.logException(
          error: e,
          stackTrace: stackTrace,
          category: 'Stage 3 Pipeline Fallback',
          method: 'executePrintPipeline',
        );
      }
    }

    throw Exception('All print pipeline engines (Win32 RAW, USB, Raster, PDF) failed to execute print job.');
  }
}
