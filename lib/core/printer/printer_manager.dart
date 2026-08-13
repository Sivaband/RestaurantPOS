import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart' as bt;

import 'models/printer_device.dart';
import 'models/printer_settings_model.dart';
import 'models/printer_health_status.dart';
import 'models/print_performance_metrics.dart';
import 'services/base_printer_service.dart';
import 'services/bluetooth_printer_service.dart';
import 'services/usb_printer_service.dart';
import 'pipeline/print_pipeline.dart';
import 'print_queue.dart';
import 'printer_logger.dart';

enum PrinterConnectionState { disconnected, connecting, connected }

class PrinterManager extends ChangeNotifier {
  static final PrinterManager instance = PrinterManager._internal();

  PrinterManager._internal();

  final BasePrinterService _bluetoothService = BluetoothPrinterService();
  final BasePrinterService _usbService = UsbPrinterService();

  PrinterDevice? _selectedPrinter;
  PrinterDevice? get selectedPrinter => _selectedPrinter;

  PrinterConnectionState _connectionState = PrinterConnectionState.disconnected;
  PrinterConnectionState get connectionState => _connectionState;

  final StreamController<PrinterConnectionState> _stateController =
      StreamController<PrinterConnectionState>.broadcast();
  Stream<PrinterConnectionState> get connectionStateStream => _stateController.stream;

  PrinterSettingsModel _settings = const PrinterSettingsModel();
  PrinterSettingsModel get settings => _settings;

  PrinterHealthStatus _healthStatus = PrinterHealthStatus.offline('No printer selected');
  PrinterHealthStatus get healthStatus => _healthStatus;

  PrintPerformanceMetrics? _lastPerformanceMetrics;
  PrintPerformanceMetrics? get lastPerformanceMetrics => _lastPerformanceMetrics;

  final List<String> _logs = [];
  List<String> get logs => List.unmodifiable(_logs);

  StreamSubscription<int?>? _btStateSubscription;
  Timer? _monitoringTimer;
  bool _isReconnecting = false;

  bool get isConnected {
    if (_selectedPrinter == null) return false;
    switch (_selectedPrinter!.transport) {
      case PrinterTransportType.bluetooth:
        return _bluetoothService.isConnected;
      case PrinterTransportType.usb:
      case PrinterTransportType.windowsRaw:
        return _usbService.isConnected;
      case PrinterTransportType.wifi:
      case PrinterTransportType.lan:
      case PrinterTransportType.pdf:
        return _selectedPrinter != null;
    }
  }

  BasePrinterService? get _activeService {
    if (_selectedPrinter == null) return null;
    switch (_selectedPrinter!.transport) {
      case PrinterTransportType.bluetooth:
        return _bluetoothService;
      case PrinterTransportType.usb:
      case PrinterTransportType.windowsRaw:
        return _usbService;
      default:
        return _usbService;
    }
  }

  void _log(String message) {
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    final logLine = '[$timestamp] $message';
    _logs.add(logLine);
    if (_logs.length > 100) {
      _logs.removeAt(0);
    }
    PrinterLogger.instance.log(
      transport: _selectedPrinter?.transport.name.toUpperCase() ?? 'SYSTEM',
      message: message,
    );
    notifyListeners();
  }

  void _updateConnectionState(PrinterConnectionState newState) {
    if (_connectionState == newState) return;
    _connectionState = newState;
    _stateController.add(_connectionState);
    
    if (newState == PrinterConnectionState.connected && _selectedPrinter != null) {
      _healthStatus = PrinterHealthStatus.ready(
        port: _selectedPrinter?.portName ?? _selectedPrinter?.address,
        driverName: _selectedPrinter?.driverName,
      );
    } else if (newState == PrinterConnectionState.disconnected) {
      _healthStatus = PrinterHealthStatus.offline(
        'Printer disconnected',
        port: _selectedPrinter?.portName ?? _selectedPrinter?.address,
      );
    }
    notifyListeners();
  }

  Future<void> initialize() async {
    _log('Initializing Enterprise PrinterManager...');
    await loadSettings();
    _setupBluetoothStateMonitoring();
    _setupConnectionMonitoring();
    await _restoreSavedPrinter();
  }

  Future<void> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final settingsJson = prefs.getString('printer_connection_settings');
      if (settingsJson != null) {
        final Map<String, dynamic> map = jsonDecode(settingsJson);
        _settings = PrinterSettingsModel.fromMap(map);
      }
      _log('Loaded printer connection settings.');
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Settings Load Exception',
        method: 'loadSettings',
      );
    }
  }

  Future<void> saveSettings(PrinterSettingsModel newSettings) async {
    _settings = newSettings;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('printer_connection_settings', jsonEncode(_settings.toMap()));
      _log('Saved printer connection settings.');
      _setupConnectionMonitoring();
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Settings Save Exception',
        method: 'saveSettings',
      );
    }
  }

  void _setupBluetoothStateMonitoring() {
    _btStateSubscription?.cancel();
    _btStateSubscription = bt.BlueThermalPrinter.instance.onStateChanged().listen((state) {
      if (state == bt.BlueThermalPrinter.DISCONNECTED) {
        if (_selectedPrinter?.transport == PrinterTransportType.bluetooth &&
            _connectionState == PrinterConnectionState.connected) {
          _log('Bluetooth disconnect event received.');
          _updateConnectionState(PrinterConnectionState.disconnected);
          _triggerBackgroundReconnect();
        }
      } else if (state == bt.BlueThermalPrinter.CONNECTED) {
        if (_selectedPrinter?.transport == PrinterTransportType.bluetooth &&
            _connectionState != PrinterConnectionState.connected) {
          _log('Bluetooth connect event received.');
          _updateConnectionState(PrinterConnectionState.connected);
        }
      }
    });
  }

  void _setupConnectionMonitoring() {
    _monitoringTimer?.cancel();
    if (!_settings.backgroundConnectionMonitor) return;

    _monitoringTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (_selectedPrinter == null || _isReconnecting) return;

      if (!kIsWeb && (_selectedPrinter!.transport == PrinterTransportType.usb ||
          _selectedPrinter!.transport == PrinterTransportType.windowsRaw)) {
        final scanned = await scanPrinters(_selectedPrinter!.transport);
        final stillConnected = scanned.any((d) => d.name.toLowerCase() == _selectedPrinter!.name.toLowerCase());

        if (!stillConnected && _connectionState == PrinterConnectionState.connected) {
          _log('Selected printer is no longer detected in system scan.');
          _updateConnectionState(PrinterConnectionState.disconnected);
          _triggerBackgroundReconnect();
        } else if (stillConnected && _connectionState == PrinterConnectionState.disconnected) {
          _log('Selected printer detected again. Triggering background reconnect...');
          _triggerBackgroundReconnect();
        }
      } else if (_selectedPrinter!.transport == PrinterTransportType.bluetooth) {
        final connected = await bt.BlueThermalPrinter.instance.isConnected;
        if (connected != true && _connectionState == PrinterConnectionState.connected) {
          _log('Bluetooth connection lost.');
          _updateConnectionState(PrinterConnectionState.disconnected);
          _triggerBackgroundReconnect();
        }
      }
    });
  }

  Future<void> _triggerBackgroundReconnect() async {
    if (_isReconnecting || !_settings.autoRetryWhenDisconnected) return;
    _isReconnecting = true;
    _log('Triggering auto reconnect flow...');

    int attempt = 0;
    while (attempt < _settings.retryCount) {
      if (isConnected) {
        _updateConnectionState(PrinterConnectionState.connected);
        _isReconnecting = false;
        return;
      }
      attempt++;
      _log('Background reconnect attempt $attempt of ${_settings.retryCount}...');
      final success = await reconnect();
      if (success) {
        _isReconnecting = false;
        return;
      }
      await Future.delayed(Duration(seconds: _settings.retryDelaySeconds));
    }
    _isReconnecting = false;
  }

  /// Print receipt bytes through the Multi-Engine Pipeline with pre-print check and error fallback.
  Future<PrintPerformanceMetrics> print(List<int> bytes, {String? rawTextFallback}) async {
    if (_selectedPrinter == null) {
      final detected = await autoDetectAndConnect();
      if (!detected || _selectedPrinter == null) {
        _log('Print failed: No printer selected or detected.');
        throw Exception('No printer connected. Please select or connect a printer in settings.');
      }
    }

    // Pre-print connection verification
    final isReady = await ensureConnected();
    if (!isReady) {
      _log('Pre-print connection verification failed.');
      throw Exception('Printer connection verification failed. Please check cable or driver status.');
    }

    // Queue print operation
    return await PrintQueue.instance.enqueue(() async {
      final metrics = await PrintPipeline.instance.executePrintPipeline(
        bytes: bytes,
        device: _selectedPrinter!,
        rawTextFallback: rawTextFallback,
      );
      _lastPerformanceMetrics = metrics;
      notifyListeners();
      return metrics;
    });
  }

  Future<List<PrinterDevice>> scanPrinters(PrinterTransportType type) async {
    switch (type) {
      case PrinterTransportType.bluetooth:
        return await _bluetoothService.scan();
      case PrinterTransportType.usb:
      case PrinterTransportType.windowsRaw:
      default:
        return await _usbService.scan();
    }
  }

  Future<bool> connect(PrinterDevice device) async {
    _updateConnectionState(PrinterConnectionState.connecting);
    _log('Connecting to ${device.name}...');

    await disconnect();

    final service = device.transport == PrinterTransportType.bluetooth
        ? _bluetoothService
        : _usbService;

    final success = await service.connect(device);
    if (success) {
      _selectedPrinter = device;
      _updateConnectionState(PrinterConnectionState.connected);
      _log('Successfully connected to ${device.name}.');
      await _savePrinter(device);
    } else {
      _updateConnectionState(PrinterConnectionState.disconnected);
      _log('Failed connection to ${device.name}.');
    }
    return success;
  }

  Future<void> disconnect() async {
    if (_selectedPrinter != null) {
      _log('Disconnecting from ${_selectedPrinter!.name}...');
      final service = _activeService;
      if (service != null && service.isConnected) {
        await service.disconnect();
      }
      _selectedPrinter = null;
      _updateConnectionState(PrinterConnectionState.disconnected);
      notifyListeners();
    }
  }

  Future<void> _restoreSavedPrinter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceJson = prefs.getString('saved_printer_device');
      if (deviceJson != null) {
        final Map<String, dynamic> map = jsonDecode(deviceJson);
        final device = PrinterDevice.fromMap(map);
        _selectedPrinter = device;
        _log('Restored saved printer config: ${device.name}');
        notifyListeners();

        if (_settings.autoConnectOnStartup) {
          await autoConnect();
        }
      } else {
        _log('No saved printer configuration found. Triggering automatic discovery...');
        await autoDetectAndConnect();
      }
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Restore Printer Config Exception',
        method: '_restoreSavedPrinter',
      );
    }
  }

  Future<void> forgetPrinter() async {
    try {
      _log('Forgetting saved printer...');
      await disconnect();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_printer_device');
      _log('Saved printer preferences cleared.');
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Forget Printer Exception',
        method: 'forgetPrinter',
      );
    }
  }

  Future<bool> reconnect() async {
    if (_selectedPrinter == null) {
      _log('No saved printer configuration available to reconnect.');
      return false;
    }

    _log('Attempting reconnect to ${_selectedPrinter!.name}...');
    _updateConnectionState(PrinterConnectionState.connecting);

    PrinterDevice deviceToConnect = _selectedPrinter!;
    if (_selectedPrinter!.transport == PrinterTransportType.usb ||
        _selectedPrinter!.transport == PrinterTransportType.windowsRaw) {
      final printers = await scanPrinters(_selectedPrinter!.transport);
      deviceToConnect = printers.firstWhere(
        (d) => d.name.toLowerCase() == _selectedPrinter!.name.toLowerCase(),
        orElse: () => _selectedPrinter!,
      );
    }

    int attempt = 0;
    while (attempt < _settings.retryCount) {
      attempt++;
      _log('Reconnection attempt $attempt of ${_settings.retryCount}...');

      try {
        final service = deviceToConnect.transport == PrinterTransportType.bluetooth
            ? _bluetoothService
            : _usbService;

        final success = await service.connect(deviceToConnect);
        if (success) {
          _selectedPrinter = deviceToConnect;
          _updateConnectionState(PrinterConnectionState.connected);
          _log('Reconnection succeeded on attempt $attempt.');
          return true;
        }
      } catch (e, stackTrace) {
        PrinterLogger.instance.logException(
          error: e,
          stackTrace: stackTrace,
          category: 'Reconnect Attempt Exception',
          method: 'reconnect',
        );
      }

      if (attempt < _settings.retryCount) {
        await Future.delayed(Duration(seconds: _settings.retryDelaySeconds));
      }
    }

    _updateConnectionState(PrinterConnectionState.disconnected);
    _log('Reconnection failed after ${_settings.retryCount} attempts.');
    return false;
  }

  Future<bool> autoConnect() async {
    if (!_settings.autoConnectOnStartup) return false;
    return await reconnect();
  }

  Future<bool> ensureConnected() async {
    if (isConnected) return true;
    if (_selectedPrinter == null) return false;
    return await reconnect();
  }

  Future<void> _savePrinter(PrinterDevice device) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceJson = jsonEncode(device.toMap());
      await prefs.setString('saved_printer_device', deviceJson);
      _log('Saved printer config to preferences.');
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Save Printer Preference Exception',
        method: '_savePrinter',
      );
    }
  }

  /// Automatically scan and connect first available printer without hardcoded names
  Future<bool> autoDetectAndConnect() async {
    _log('Running dynamic auto-detection flow...');

    // 1. Scan for Windows/USB system printers
    final usbDevices = await scanPrinters(PrinterTransportType.windowsRaw);
    if (usbDevices.isNotEmpty) {
      // Pick default Windows printer if available, else first detected
      final target = usbDevices.firstWhere((d) => d.isDefault, orElse: () => usbDevices.first);
      _log('Auto-detected system printer: ${target.name}. Connecting...');
      final connected = await connect(target);
      if (connected) return true;
    }

    // 2. Scan for Bluetooth devices
    final btDevices = await scanPrinters(PrinterTransportType.bluetooth);
    if (btDevices.isNotEmpty) {
      final btPrinter = btDevices.first;
      _log('Auto-detected Bluetooth printer: ${btPrinter.name}. Connecting...');
      final connected = await connect(btPrinter);
      if (connected) return true;
    }

    _log('Auto-detection flow completed. No printers connected.');
    return false;
  }

  @override
  void dispose() {
    _btStateSubscription?.cancel();
    _monitoringTimer?.cancel();
    _stateController.close();
    super.dispose();
  }
}
