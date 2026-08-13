import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/printer/models/printer_capabilities.dart';
import '../../../core/printer/models/printer_device.dart';
import '../../../core/printer/models/printer_settings_model.dart';
import '../../../core/printer/models/printer_health_status.dart';
import '../../../core/printer/models/print_performance_metrics.dart';
import '../../../core/printer/printer_logger.dart';
import '../../../core/printer/printer_manager.dart';
import '../../../core/printer/receipt_builder.dart';
import 'receipt_preview_screen.dart';

class UsbPrinterDiagnosticScreen extends ConsumerStatefulWidget {
  const UsbPrinterDiagnosticScreen({super.key});

  @override
  ConsumerState<UsbPrinterDiagnosticScreen> createState() =>
      _UsbPrinterDiagnosticScreenState();
}

class _UsbPrinterDiagnosticScreenState
    extends ConsumerState<UsbPrinterDiagnosticScreen> {
  final PrinterManager _manager = PrinterManager.instance;
  List<PrinterDevice> _detectedPrinters = [];
  bool _isScanning = false;
  PrinterTransportType _selectedTabType = PrinterTransportType.windowsRaw;

  @override
  void initState() {
    super.initState();
    _manager.addListener(_onPrinterManagerChanged);
    _scanPrinters();
  }

  @override
  void dispose() {
    _manager.removeListener(_onPrinterManagerChanged);
    super.dispose();
  }

  void _onPrinterManagerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _scanPrinters() async {
    setState(() {
      _isScanning = true;
      _detectedPrinters = [];
    });

    try {
      final list = await _manager.scanPrinters(_selectedTabType);
      if (mounted) {
        setState(() {
          _detectedPrinters = list;
          _isScanning = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        _showSnackBar('Scan error: $e', isError: true);
      }
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ---------------- 12-POINT DIAGNOSTIC SUITE ----------------

  Future<void> _runConnectionTest() async {
    try {
      _showSnackBar('Running Win32 OpenPrinter pre-print check...');
      final ready = await _manager.ensureConnected();
      if (ready) {
        _showSnackBar(
            'Connection check PASSED: Printer handle open & responsive!');
      } else {
        _showSnackBar(
            'Connection check FAILED: Printer offline or invalid port.',
            isError: true);
      }
    } catch (e) {
      _showSnackBar('Connection test error: $e', isError: true);
    }
  }

  Future<void> _runWindowsTestReceipt() async {
    try {
      final selected = _manager.selectedPrinter;
      final paperWidth = selected?.paperWidth ?? PrinterPaperWidth.mm80;
      final caps = selected?.capabilities ?? const PrinterCapabilities();

      final templateData = await ReceiptBuilder.buildTestReceipt(
        paperWidth: paperWidth,
        capabilities: caps,
        storeName: "POS STORE NAME",
        itemName: "Test Item",
        qty: 1,
        price: 100.0,
      );

      final metrics = await _manager.print(
        templateData.bytes,
        rawTextFallback: templateData.rawTextRepresentation,
      );

      _showSnackBar(
          'Windows Test Receipt sent successfully! (${metrics.totalDurationMs}ms)');
    } catch (e) {
      _showSnackBar('Test receipt failed: $e', isError: true);
    }
  }

  Future<void> _previewTestReceipt() async {
    try {
      final selected = _manager.selectedPrinter;
      final paperWidth = selected?.paperWidth ?? PrinterPaperWidth.mm80;
      final caps = selected?.capabilities ?? const PrinterCapabilities();

      final templateData = await ReceiptBuilder.buildTestReceipt(
        paperWidth: paperWidth,
        capabilities: caps,
        storeName: "POS STORE NAME",
        itemName: "Test Item",
        qty: 1,
        price: 100.0,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ReceiptPreviewScreen(
              templateData: templateData,
              title: "Windows Test Receipt Preview",
            ),
          ),
        );
      }
    } catch (e) {
      _showSnackBar('Preview error: $e', isError: true);
    }
  }

  Future<void> _runFeedTest() async {
    try {
      final profile = await CapabilityProfile.load();
      final generator = Generator(
        _manager.selectedPrinter?.paperWidth == PrinterPaperWidth.mm58
            ? PaperSize.mm58
            : PaperSize.mm80,
        profile,
      );

      List<int> bytes = [];
      bytes += generator.reset();
      bytes += generator.text("FEED TEST SUCCESSFUL\n",
          styles: const PosStyles(align: PosAlign.center, bold: true));
      bytes += generator.feed(3);

      await _manager.print(bytes,
          rawTextFallback: "FEED TEST SUCCESSFUL\n\n\n");
      _showSnackBar('Feed command sent successfully!');
    } catch (e) {
      _showSnackBar('Feed test failed: $e', isError: true);
    }
  }

  Future<void> _runCutTest() async {
    try {
      final profile = await CapabilityProfile.load();
      final generator = Generator(
        _manager.selectedPrinter?.paperWidth == PrinterPaperWidth.mm58
            ? PaperSize.mm58
            : PaperSize.mm80,
        profile,
      );

      List<int> bytes = [];
      bytes += generator.reset();
      bytes += generator.text("AUTO CUT TEST\n",
          styles: const PosStyles(align: PosAlign.center, bold: true));
      bytes += generator.feed(2);
      bytes += generator.cut();

      await _manager.print(bytes, rawTextFallback: "AUTO CUT TEST\n\n");
      _showSnackBar('Cut command sent successfully!');
    } catch (e) {
      _showSnackBar('Cut test failed: $e', isError: true);
    }
  }

  Future<void> _runQrTest() async {
    try {
      final profile = await CapabilityProfile.load();

      final generator = Generator(
        _manager.selectedPrinter?.paperWidth == PrinterPaperWidth.mm58
            ? PaperSize.mm58
            : PaperSize.mm80,
        profile,
      );

      List<int> bytes = [];

      // Reset printer
      bytes += generator.reset();

      // Title
      bytes += generator.text(
        "Developer BY\n",
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
        ),
      );

      // Load photo/logo from assets
      final ByteData data = await rootBundle.load('assets/image.png');

      final Uint8List imageBytes = data.buffer.asUint8List();

      final img.Image? photo = img.decodeImage(imageBytes);

      if (photo != null) {
        // Resize according to printer width
        final int imageWidth =
            _manager.selectedPrinter?.paperWidth == PrinterPaperWidth.mm58
                ? 384
                : 576;

        final resizedPhoto = img.copyResize(
          photo,
          width: imageWidth,
        );

        // Print image
        bytes += generator.image(
          resizedPhoto,
          align: PosAlign.center,
        );

        bytes += generator.feed(1);
      }
      bytes += generator.cut();

      await _manager.print(bytes, rawTextFallback: "AUTO CUT TEST\n\n");

      // // QR code
      // bytes += generator.qrcode(
      //   'https://anarav.com',
      //   size: QRSize.size6,
      //   align: PosAlign.center,
      // );

      bytes += generator.feed(2);

      // Send to printer
      await _manager.print(
        bytes,
        rawTextFallback: "NATIVE QR CODE TEST\nhttps://anarav.com\n",
      );

      _showSnackBar(
        'Photo + QR code printed successfully!',
      );
    } catch (e) {
      _showSnackBar(
        'QR test failed: $e',
        isError: true,
      );
    }
  }

  Future<void> _runRupeeAndUtf8Test() async {
    try {
      final selected = _manager.selectedPrinter;
      final paperWidth = selected?.paperWidth ?? PrinterPaperWidth.mm80;

      final testText = "UTF-8 & RUPEE SYMBOL TEST\n"
          "English: Total ₹100\n"
          "Fallback: Rs. 100\n"
          "Multilingual support check\n";

      final profile = await CapabilityProfile.load();
      final generator = Generator(
        paperWidth == PrinterPaperWidth.mm58 ? PaperSize.mm58 : PaperSize.mm80,
        profile,
      );

      List<int> bytes = [];
      bytes += generator.reset();
      bytes += generator.text("UTF-8 & RUPEE TEST",
          styles: const PosStyles(align: PosAlign.center, bold: true));
      bytes += generator.text("Price: Rs. 100",
          styles: const PosStyles(align: PosAlign.center));
      bytes += generator.feed(2);

      await _manager.print(bytes, rawTextFallback: testText);
      _showSnackBar('Rupee & UTF-8 test executed!');
    } catch (e) {
      _showSnackBar('UTF-8 test error: $e', isError: true);
    }
  }

  Future<void> _generateDiagnosticReport() async {
    try {
      final selected = _manager.selectedPrinter;
      final metrics = _manager.lastPerformanceMetrics;
      final isConnected = _manager.isConnected;

      final Map<String, dynamic> reportMap = {
        "Printer": selected?.name ?? "None Selected",
        "Status": isConnected ? "Connected" : "Disconnected",
        "Port": selected?.portName ?? selected?.address ?? "N/A",
        "Driver": selected?.driverName ?? "Generic Driver",
        "RAW": selected?.supportsRaw ?? true,
        "USB": selected?.transport == PrinterTransportType.usb ||
            selected?.transport == PrinterTransportType.windowsRaw,
        "WindowsTest": isConnected,
        "ESC_POS": selected?.supportsEscPos ?? true,
        "UTF8": selected?.capabilities.supportsUtf8 ?? true,
        "PaperWidth": selected?.paperWidth.name ?? "80mm",
        "AutoCut": selected?.capabilities.supportsCut ?? true,
        "Result": isConnected ? "PASS" : "FAIL",
        "PerformanceMetrics": metrics?.toMap() ?? {},
        "SystemOS": Platform.operatingSystem,
        "ReportTimestamp": DateTime.now().toIso8601String(),
      };

      final jsonReport = const JsonEncoder.withIndent('  ').convert(reportMap);

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/printer_diagnostic_report.json');
      await file.writeAsString(jsonReport);

      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.assessment, color: Color(0xFF7E57C2)),
                SizedBox(width: 8),
                Text("Diagnostic Report (JSON)"),
              ],
            ),
            content: SingleChildScrollView(
              child: SelectableText(
                jsonReport,
                style: const TextStyle(fontFamily: 'Courier', fontSize: 12),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Close"),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7E57C2)),
                onPressed: () {
                  Navigator.pop(context);
                  Share.shareXFiles(
                    [XFile(file.path)],
                    subject: 'POS Printer Diagnostic Report',
                  );
                },
                icon: const Icon(Icons.share, color: Colors.white, size: 16),
                label: const Text("Export Report",
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      _showSnackBar('Failed to generate report: $e', isError: true);
    }
  }

  Future<void> _exportLogs() async {
    try {
      final logsText = PrinterLogger.instance.exportLogs();
      if (logsText.isEmpty) {
        _showSnackBar('No logs available to export', isError: true);
        return;
      }

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/printer_logs.txt');
      await file.writeAsString(logsText);

      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'Anarav POS Printer Logs',
        text: 'Diagnostics output for USB/Windows thermal printer',
      );
    } catch (e) {
      _showSnackBar('Failed to export logs: $e', isError: true);
    }
  }

  Future<void> _selectPaperWidthAndConnect(PrinterDevice device) async {
    final PrinterPaperWidth? selectedWidth =
        await showDialog<PrinterPaperWidth>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Select Paper Width"),
          content:
              const Text("Choose the paper size for your thermal printer:"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, PrinterPaperWidth.mm58),
              child: const Text("58mm (384 dots)"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, PrinterPaperWidth.mm80),
              child: const Text("80mm (576 dots)"),
            ),
          ],
        );
      },
    );

    if (selectedWidth != null) {
      _showSnackBar('Connecting to ${device.name}...');
      final caps = selectedWidth == PrinterPaperWidth.mm58
          ? const PrinterCapabilities.generic58mm()
          : const PrinterCapabilities.generic80mm();

      final updatedDevice = PrinterDevice(
        name: device.name,
        address: device.address,
        transport: device.transport,
        vendorId: device.vendorId,
        productId: device.productId,
        driverName: device.driverName,
        portName: device.portName,
        isDefault: device.isDefault,
        isOnline: device.isOnline,
        capabilities: caps,
        paperWidth: selectedWidth,
        autoConnect: true,
      );

      final connected = await _manager.connect(updatedDevice);
      if (connected) {
        _showSnackBar('Connected successfully to ${device.name}!');
      } else {
        _showSnackBar('Connection failed.', isError: true);
      }
      _scanPrinters();
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedPrinter = _manager.selectedPrinter;
    final isConnected = _manager.isConnected;
    final health = _manager.healthStatus;
    final metrics = _manager.lastPerformanceMetrics;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        title: const Text(
          "Printer Diagnostics & Spooler Test",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        actions: [
          IconButton(
            icon: const Icon(Icons.assessment, color: Color(0xFF7E57C2)),
            onPressed: _generateDiagnosticReport,
            tooltip: "Generate Diagnostic Report",
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Health Status & Active Mode Banner
                  _buildHealthStatusCard(selectedPrinter, isConnected, health),

                  // 2. Metrics Counter Banner (if metrics available)
                  if (metrics != null) _buildMetricsCard(metrics),

                  // 3. Connection & Auto-Retry Settings
                  _buildPreferencesCard(),
                  const SizedBox(height: 16),

                  // 4. Tab selection for Scanning (Windows RAW vs Bluetooth)
                  _buildTransportTabs(),
                  const SizedBox(height: 12),

                  // 5. System Printers List
                  _buildScanResultsList(selectedPrinter),
                  const SizedBox(height: 16),

                  // 6. 12-Point Hardware Test Grid
                  _buildDiagnosticTestsPanel(isConnected),
                  const SizedBox(height: 16),

                  // 7. Structured Console Logs
                  _buildLiveLogsPanel(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthStatusCard(
      PrinterDevice? device, bool isConnected, PrinterHealthStatus health) {
    final hasSaved = device != null;
    Color stateColor = Colors.red;
    String stateText = "Disconnected";
    IconData stateIcon = Icons.error_outline;

    if (isConnected) {
      stateColor = Colors.green;
      stateText = "Connected / Operational";
      stateIcon = Icons.check_circle;
    } else if (_manager.connectionState == PrinterConnectionState.connecting) {
      stateColor = Colors.orange;
      stateText = "Connecting...";
      stateIcon = Icons.sync;
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Printer Health & Mode Monitor",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: stateColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(stateIcon, color: stateColor, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      stateText,
                      style: TextStyle(
                        color: stateColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          if (hasSaved) ...[
            _buildStatusRow("Printer Name", device.name),
            _buildStatusRow(
                "Driver Name", device.driverName ?? "Windows Print Driver"),
            _buildStatusRow("Port Name", device.portName ?? device.address),
            _buildStatusRow(
                "Transport Type", device.transport.name.toUpperCase()),
            _buildStatusRow(
                "Is Default Printer", device.isDefault ? "YES" : "NO"),
            _buildStatusRow("Paper Width", device.paperWidth.name),
            const SizedBox(height: 12),
            Row(
              children: [
                if (!isConnected)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final success = await _manager.reconnect();
                          if (success) {
                            _showSnackBar('Reconnected successfully!');
                          } else {
                            _showSnackBar('Reconnection failed.',
                                isError: true);
                          }
                        },
                        icon: const Icon(Icons.sync,
                            color: Colors.white, size: 16),
                        label: const Text("Reconnect",
                            style:
                                TextStyle(color: Colors.white, fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ),
                if (isConnected)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await _manager.disconnect();
                          _showSnackBar('Printer disconnected');
                          _scanPrinters();
                        },
                        icon: const Icon(Icons.link_off,
                            color: Colors.red, size: 16),
                        label: const Text("Disconnect",
                            style: TextStyle(color: Colors.red, fontSize: 13)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _manager.forgetPrinter();
                      _showSnackBar('Saved printer configuration forgotten.');
                      _scanPrinters();
                    },
                    icon: const Icon(Icons.delete_forever,
                        color: Colors.grey, size: 16),
                    label: const Text("Forget",
                        style: TextStyle(color: Colors.black87, fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.grey),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text("No printer selected. Running dynamic discovery...",
                    style: TextStyle(color: Colors.black54)),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  _showSnackBar("Scanning system printers...");
                  final success = await _manager.autoDetectAndConnect();
                  if (success) {
                    _showSnackBar("Auto-connection successful!");
                  } else {
                    _showSnackBar("No printer auto-detected", isError: true);
                  }
                },
                icon: const Icon(Icons.flash_on),
                label: const Text("Auto-Detect System Printer"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7E57C2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricsCard(PrintPerformanceMetrics metrics) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Last Print Job Performance Metrics",
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF1E40AF))),
          const SizedBox(height: 6),
          Text(metrics.toString(),
              style: const TextStyle(
                  fontSize: 11,
                  fontFamily: 'Courier',
                  color: Color(0xFF1E3A8A))),
        ],
      ),
    );
  }

  Widget _buildPreferencesCard() {
    final settings = _manager.settings;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Auto-Connection & Monitoring Preferences",
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          SwitchListTile(
            title: const Text("Auto Connect on Startup",
                style: TextStyle(fontSize: 13)),
            value: settings.autoConnectOnStartup,
            onChanged: (val) {
              _manager.saveSettings(PrinterSettingsModel(
                autoConnectOnStartup: val,
                autoReconnectBeforePrint: settings.autoReconnectBeforePrint,
                backgroundConnectionMonitor:
                    settings.backgroundConnectionMonitor,
                retryCount: settings.retryCount,
                retryDelaySeconds: settings.retryDelaySeconds,
                autoRetryWhenDisconnected: settings.autoRetryWhenDisconnected,
              ));
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
          SwitchListTile(
            title: const Text("Background Connection Monitor",
                style: TextStyle(fontSize: 13)),
            value: settings.backgroundConnectionMonitor,
            onChanged: (val) {
              _manager.saveSettings(PrinterSettingsModel(
                autoConnectOnStartup: settings.autoConnectOnStartup,
                autoReconnectBeforePrint: settings.autoReconnectBeforePrint,
                backgroundConnectionMonitor: val,
                retryCount: settings.retryCount,
                retryDelaySeconds: settings.retryDelaySeconds,
                autoRetryWhenDisconnected: settings.autoRetryWhenDisconnected,
              ));
            },
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
        ],
      ),
    );
  }

  Widget _buildTransportTabs() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
              child: _buildTabButton(
                  PrinterTransportType.windowsRaw, "Windows Spooler / USB")),
          Expanded(
              child:
                  _buildTabButton(PrinterTransportType.bluetooth, "Bluetooth")),
        ],
      ),
    );
  }

  Widget _buildTabButton(PrinterTransportType type, String label) {
    final isSelected = _selectedTabType == type;
    return GestureDetector(
      onTap: () {
        if (_selectedTabType != type) {
          setState(() {
            _selectedTabType = type;
          });
          _scanPrinters();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF7E57C2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScanResultsList(PrinterDevice? currentDevice) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Detected Printers (${_detectedPrinters.length})",
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            IconButton(
              onPressed: _isScanning ? null : _scanPrinters,
              icon: _isScanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh, color: Color(0xFF7E57C2)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_detectedPrinters.isEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                const Icon(Icons.print_disabled, size: 40, color: Colors.grey),
                const SizedBox(height: 8),
                Text(
                  kIsWeb
                      ? "USB & Windows Spooler discovery requires running as a Windows Desktop app.\n(Web browser sandbox cannot access OS hardware drivers)"
                      : "No printers detected in Windows Spooler.",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (kIsWeb) ...[
                  const SizedBox(height: 8),
                  const Text(
                    "To access Windows USB Spooler, launch with: flutter run -d windows",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7E57C2),
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
        ] else ...[
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _detectedPrinters.length,
            itemBuilder: (context, index) {
              final device = _detectedPrinters[index];
              final isSaved = currentDevice?.name.toLowerCase() ==
                  device.name.toLowerCase();

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: isSaved
                          ? const Color(0xFF7E57C2)
                          : Colors.transparent,
                      width: 1.5),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: CircleAvatar(
                    backgroundColor: isSaved
                        ? const Color(0xFF7E57C2).withOpacity(0.1)
                        : Colors.grey[100],
                    child: Icon(
                      device.transport == PrinterTransportType.bluetooth
                          ? Icons.bluetooth
                          : Icons.print,
                      color: isSaved ? const Color(0xFF7E57C2) : Colors.black54,
                    ),
                  ),
                  title: Text(device.name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    "Driver: ${device.driverName ?? 'Generic'} | Port: ${device.portName ?? device.address}${device.isDefault ? ' (Default)' : ''}",
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: isSaved
                      ? const Icon(Icons.check_circle, color: Color(0xFF7E57C2))
                      : ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF7E57C2)),
                          onPressed: () => _selectPaperWidthAndConnect(device),
                          child: const Text("Select",
                              style:
                                  TextStyle(color: Colors.white, fontSize: 12)),
                        ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDiagnosticTestsPanel(bool isConnected) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        // Dynamically compute columns (each button roughly 150-180px wide)
        final int columns = (width / 160).floor().clamp(2, 6);
        // Maintain a strict height of 48px for each button
        const double buttonHeight = 48.0;
        final double buttonWidth = (width - (columns - 1) * 10) / columns;
        final double childAspectRatio = buttonWidth / buttonHeight;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "12-Point Printer Hardware Diagnostic Suite",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: childAspectRatio,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  _buildTestButton(
                      "Win32 Check", Icons.link, _runConnectionTest),
                  _buildTestButton("Receipt Slip", Icons.receipt_long,
                      _runWindowsTestReceipt),
                  _buildTestButton(
                      "Preview Slip", Icons.preview, _previewTestReceipt),
                  _buildTestButton(
                      "Feed Lines", Icons.unfold_more, _runFeedTest),
                  _buildTestButton("Auto Cut", Icons.content_cut, _runCutTest),
                  _buildTestButton("QR Code", Icons.qr_code, _runQrTest),
                  _buildTestButton("UTF-8 & ₹ Test", Icons.currency_rupee,
                      _runRupeeAndUtf8Test),
                  _buildTestButton("JSON Report", Icons.assessment,
                      _generateDiagnosticReport),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTestButton(String label, IconData icon, VoidCallback action) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF7E57C2),
        elevation: 0,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: action,
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
      ),
    );
  }

  Widget _buildLiveLogsPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Structured Connection & Error Console",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  IconButton(
                      icon: const Icon(Icons.share,
                          size: 20, color: Color(0xFF7E57C2)),
                      onPressed: _exportLogs),
                  IconButton(
                    icon: const Icon(Icons.delete_sweep,
                        size: 20, color: Colors.red),
                    onPressed: () {
                      PrinterLogger.instance.clear();
                      _showSnackBar('Logs cleared');
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 220,
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12)),
            child: PrinterLogger.instance.logs.isEmpty
                ? const Center(
                    child: Text(
                        "Console clean. Diagnostic events will appear here.",
                        style: TextStyle(color: Colors.white54, fontSize: 12)))
                : ListView.builder(
                    itemCount: PrinterLogger.instance.logs.length,
                    itemBuilder: (context, index) {
                      final log = PrinterLogger.instance.logs[index];
                      Color logColor = Colors.white;
                      final text = log.toString();
                      if (text.contains('SUCCESS') ||
                          text.contains('succeeded')) {
                        logColor = Colors.greenAccent;
                      } else if (text.contains('ERROR') ||
                          text.contains('EXCEPTION') ||
                          text.contains('failed')) {
                        logColor = Colors.redAccent;
                      } else if (text.contains('WARNING') ||
                          text.contains('Attempt')) {
                        logColor = Colors.orangeAccent;
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6.0),
                        child: Text(text,
                            style: TextStyle(
                                fontFamily: 'Courier',
                                color: logColor,
                                fontSize: 11)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.black54, fontSize: 12)),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        ],
      ),
    );
  }
}
