import 'dart:io';
import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:win32/win32.dart' as win32;

import '../models/printer_device.dart';
import '../printer_logger.dart';
import 'base_printer_service.dart';

BasePrinterService createUsbPrinterService() => UsbPrinterServiceNative();

const int _printerStatusOffline = 0x00000080;
const int _printerStatusError = 0x00000002;
const int _printerAttributeDefault = 0x00000004;

class UsbPrinterServiceNative extends BasePrinterService {
  static const MethodChannel _androidChannel =
      MethodChannel('com.example.pos_bill/usb_printer');

  PrinterDevice? _currentDevice;
  bool _isConnected = false;

  @override
  String get engineName => Platform.isWindows ? "Windows Win32 Spooler RAW" : "Android USB Native";

  @override
  bool get isConnected => _isConnected;

  @override
  Future<bool> connect(PrinterDevice device) async {
    final startTime = DateTime.now();
    _currentDevice = device;

    PrinterLogger.instance.log(
      transport: 'USB/WIN32',
      message: 'Verifying printer connection: ${device.name} (Port: ${device.portName ?? device.address})',
    );

    try {
      if (Platform.isAndroid) {
        if (device.vendorId == null || device.productId == null) {
          throw Exception('Missing Vendor ID or Product ID for Android USB printer');
        }

        final bool hasPermission = await _androidChannel.invokeMethod('requestPermission', {
          'vendorId': device.vendorId,
          'productId': device.productId,
        }) ?? false;

        if (!hasPermission) {
          throw Exception('USB Permission denied by user');
        }

        final bool connected = await _androidChannel.invokeMethod('connect', {
          'vendorId': device.vendorId,
          'productId': device.productId,
        }) ?? false;

        _isConnected = connected;
      } else if (Platform.isWindows) {
        // Pre-print connection verification using OpenPrinter -> GetPrinter -> ClosePrinter
        final hPrinter = calloc<win32.HANDLE>();
        final pPrinterName = device.name.toNativeUtf16();

        try {
          final result = win32.OpenPrinter(pPrinterName, hPrinter, nullptr);
          if (result != 0) {
            _isConnected = true;
            
            // Check printer status via GetPrinter
            final pcbNeeded = calloc<win32.DWORD>();
            win32.GetPrinter(hPrinter.value, 2, nullptr, 0, pcbNeeded);
            if (pcbNeeded.value > 0) {
              final pPrinterInfo = malloc<win32.BYTE>(pcbNeeded.value);
              final getResult = win32.GetPrinter(hPrinter.value, 2, pPrinterInfo.cast(), pcbNeeded.value, pcbNeeded);
              if (getResult != 0) {
                final info2 = pPrinterInfo.cast<win32.PRINTER_INFO_2>().ref;
                final status = info2.Status;
                if ((status & _printerStatusOffline) != 0 || (status & _printerStatusError) != 0) {
                  PrinterLogger.instance.log(
                    transport: 'WIN32',
                    message: 'Printer offline or in error state (Status code: $status)',
                    status: 'WARNING',
                  );
                }
              }
              malloc.free(pPrinterInfo);
            }
            calloc.free(pcbNeeded);
            win32.ClosePrinter(hPrinter.value);
          } else {
            final errorCode = win32.GetLastError();
            final errorMsg = _getWin32ErrorMessage(errorCode);
            throw Exception('Windows OpenPrinter failed (Error $errorCode: $errorMsg)');
          }
        } finally {
          calloc.free(hPrinter);
          malloc.free(pPrinterName);
        }
      } else {
        throw UnsupportedError('USB/Windows RAW printing is supported on Android and Windows');
      }

      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.log(
        transport: 'USB/WIN32',
        message: 'Connection status: ${_isConnected ? "VERIFIED" : "FAILED"}',
        status: _isConnected ? 'SUCCESS' : 'FAILED',
        durationMs: duration,
        details: 'Driver: ${device.driverName ?? "Generic"}\nPort: ${device.portName ?? device.address}',
      );

      return _isConnected;
    } catch (e, stackTrace) {
      _isConnected = false;
      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Connection Verification Error',
        method: 'connect',
        extraInfo: {'printer': device.name, 'durationMs': duration},
      );
      return false;
    }
  }

  @override
  Future<void> disconnect() async {
    PrinterLogger.instance.log(
      transport: 'USB/WIN32',
      message: 'Disconnecting USB/Windows printer',
    );
    try {
      if (Platform.isAndroid) {
        await _androidChannel.invokeMethod('disconnect');
      }
      _isConnected = false;
      _currentDevice = null;
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Disconnect Error',
        method: 'disconnect',
      );
    }
  }

  @override
  Future<void> write(List<int> bytes) async {
    int retries = 0;
    const maxRetries = 3;

    while (retries < maxRetries) {
      final startTime = DateTime.now();
      try {
        if (!_isConnected && _currentDevice != null) {
          final reconnected = await connect(_currentDevice!);
          if (!reconnected) {
            throw Exception('Printer offline or unreachable');
          }
        }

        if (Platform.isAndroid) {
          await _androidChannel.invokeMethod('writeRawBytes', {
            'bytes': Uint8List.fromList(bytes),
          });
        } else if (Platform.isWindows) {
          if (_currentDevice == null) {
            // Attempt auto discovery if no printer device is currently reference-bound
            final list = await scan();
            if (list.isNotEmpty) {
              _currentDevice = list.firstWhere((d) => d.isDefault, orElse: () => list.first);
            } else {
              throw Exception('No Windows system printer detected');
            }
          }
          _writeWindowsSpooler(_currentDevice!.name, bytes);
        } else {
          throw UnsupportedError('USB write is supported on Android and Windows');
        }

        final duration = DateTime.now().difference(startTime).inMilliseconds;
        PrinterLogger.instance.log(
          transport: 'USB/WIN32',
          message: 'Successfully sent ${bytes.length} bytes to ${_currentDevice?.name ?? "Printer"}',
          status: 'SUCCESS',
          durationMs: duration,
        );
        return;
      } catch (e, stackTrace) {
        retries++;
        final duration = DateTime.now().difference(startTime).inMilliseconds;
        
        PrinterLogger.instance.logException(
          error: e,
          stackTrace: stackTrace,
          category: _categorizeWin32Error(e),
          method: 'write (Attempt $retries of $maxRetries)',
          extraInfo: {'bytesLength': bytes.length, 'durationMs': duration},
        );

        if (retries >= maxRetries) {
          rethrow;
        }
        await Future.delayed(Duration(milliseconds: 300 * retries));
      }
    }
  }

  @override
  Future<List<PrinterDevice>> scan() async {
    final startTime = DateTime.now();
    PrinterLogger.instance.log(
      transport: 'USB/WIN32',
      message: 'Scanning for installed OS system printers...',
    );

    try {
      final List<PrinterDevice> list = [];

      if (Platform.isAndroid) {
        final List<dynamic>? devices =
            await _androidChannel.invokeMethod<List<dynamic>>('listDevices');
        if (devices != null) {
          for (var item in devices) {
            final map = Map<String, dynamic>.from(item);
            list.add(PrinterDevice(
              name: map['name'] ?? 'USB Printer',
              address: map['address'] ?? '',
              transport: PrinterTransportType.usb,
              vendorId: map['vendorId'],
              productId: map['productId'],
            ));
          }
        }
      } else if (Platform.isWindows) {
        final List<PrinterDevice> winPrinters = _enumerateWindowsPrinters();
        list.addAll(winPrinters);
      }

      final duration = DateTime.now().difference(startTime).inMilliseconds;
      PrinterLogger.instance.log(
        transport: 'USB/WIN32',
        message: 'Found ${list.length} installed system printers',
        status: 'SUCCESS',
        durationMs: duration,
      );

      return list;
    } catch (e, stackTrace) {
      PrinterLogger.instance.logException(
        error: e,
        stackTrace: stackTrace,
        category: 'Printer Discovery Error',
        method: 'scan',
      );
      return [];
    }
  }

  List<PrinterDevice> _enumerateWindowsPrinters() {
    final pcbNeeded = calloc<win32.DWORD>();
    final pcReturned = calloc<win32.DWORD>();

    // 1. EnumPrinters with level 2 (PRINTER_INFO_2)
    win32.EnumPrinters(
      win32.PRINTER_ENUM_LOCAL | win32.PRINTER_ENUM_CONNECTIONS,
      nullptr,
      2,
      nullptr,
      0,
      pcbNeeded,
      pcReturned,
    );

    final bufferSize = pcbNeeded.value;
    if (bufferSize == 0) {
      calloc.free(pcbNeeded);
      calloc.free(pcReturned);
      return [];
    }

    final pPrinterEnum = malloc<win32.BYTE>(bufferSize);
    final result = win32.EnumPrinters(
      win32.PRINTER_ENUM_LOCAL | win32.PRINTER_ENUM_CONNECTIONS,
      nullptr,
      2,
      pPrinterEnum.cast(),
      bufferSize,
      pcbNeeded,
      pcReturned,
    );

    final printerDevices = <PrinterDevice>[];
    if (result != 0) {
      final count = pcReturned.value;
      final structSize = sizeOf<win32.PRINTER_INFO_2>();

      for (var i = 0; i < count; i++) {
        final info = Pointer<win32.PRINTER_INFO_2>.fromAddress(
            pPrinterEnum.address + (i * structSize)).ref;

        final printerName = info.pPrinterName != nullptr ? info.pPrinterName.toDartString() : '';
        final driverName = info.pDriverName != nullptr ? info.pDriverName.toDartString() : 'Generic Driver';
        final portName = info.pPortName != nullptr ? info.pPortName.toDartString() : 'USB';
        final isDefault = (info.Attributes & _printerAttributeDefault) != 0;
        final isOffline = (info.Status & _printerStatusOffline) != 0;

        if (printerName.isNotEmpty) {
          printerDevices.add(PrinterDevice(
            name: printerName,
            address: portName,
            transport: PrinterTransportType.windowsRaw,
            driverName: driverName,
            portName: portName,
            isDefault: isDefault,
            isOnline: !isOffline,
            supportsRaw: true,
            supportsEscPos: true,
          ));
        }
      }
    }

    calloc.free(pcbNeeded);
    calloc.free(pcReturned);
    malloc.free(pPrinterEnum);
    return printerDevices;
  }

  void _writeWindowsSpooler(String printerName, List<int> bytes) {
    final hPrinter = calloc<win32.HANDLE>();
    final pPrinterName = printerName.toNativeUtf16();

    try {
      // 1. OpenPrinter
      var result = win32.OpenPrinter(pPrinterName, hPrinter, nullptr);
      if (result == 0) {
        final errorCode = win32.GetLastError();
        throw Exception('OpenPrinter failed for "$printerName" (Error $errorCode: ${_getWin32ErrorMessage(errorCode)})');
      }

      final docInfo = calloc<win32.DOC_INFO_1>();
      docInfo.ref.pDocName = 'POS Thermal Print Job'.toNativeUtf16();
      docInfo.ref.pOutputFile = nullptr;
      docInfo.ref.pDatatype = 'RAW'.toNativeUtf16();

      try {
        // 2. StartDocPrinter
        final jobResult = win32.StartDocPrinter(hPrinter.value, 1, docInfo);
        if (jobResult == 0) {
          final errorCode = win32.GetLastError();
          throw Exception('StartDocPrinter failed (Error $errorCode: ${_getWin32ErrorMessage(errorCode)})');
        }

        try {
          // 3. StartPagePrinter
          final pageResult = win32.StartPagePrinter(hPrinter.value);
          if (pageResult == 0) {
            final errorCode = win32.GetLastError();
            throw Exception('StartPagePrinter failed (Error $errorCode: ${_getWin32ErrorMessage(errorCode)})');
          }

          final buffer = malloc<win32.BYTE>(bytes.length);
          final bytesData = Uint8List.fromList(bytes);
          buffer.asTypedList(bytes.length).setAll(0, bytesData);

          final pcWritten = calloc<win32.DWORD>();

          try {
            // 4. WritePrinter
            final writeResult = win32.WritePrinter(
              hPrinter.value,
              buffer.cast(),
              bytes.length,
              pcWritten,
            );

            if (writeResult == 0) {
              final errorCode = win32.GetLastError();
              throw Exception('WritePrinter failed (Error $errorCode: ${_getWin32ErrorMessage(errorCode)})');
            }

            if (pcWritten.value < bytes.length) {
              PrinterLogger.instance.log(
                transport: 'WIN32',
                message: 'Partial Win32 write: ${pcWritten.value} of ${bytes.length} bytes written',
                status: 'WARNING',
              );
            }
          } finally {
            malloc.free(buffer);
            calloc.free(pcWritten);
            win32.EndPagePrinter(hPrinter.value);
          }
        } finally {
          win32.EndDocPrinter(hPrinter.value);
        }
      } finally {
        malloc.free(docInfo.ref.pDocName);
        malloc.free(docInfo.ref.pDatatype);
        calloc.free(docInfo);
        win32.ClosePrinter(hPrinter.value);
      }
    } finally {
      malloc.free(pPrinterName);
      calloc.free(hPrinter);
    }
  }

  String _categorizeWin32Error(Object error) {
    final str = error.toString().toLowerCase();
    if (str.contains('5') || str.contains('access_denied') || str.contains('permission')) {
      return 'Permission Error';
    } else if (str.contains('1801') || str.contains('invalid_printer_name')) {
      return 'Invalid Printer Handle / Name';
    } else if (str.contains('offline') || str.contains('not_ready')) {
      return 'Printer Offline';
    } else if (str.contains('spooler')) {
      return 'Windows Print Spooler Error';
    } else if (str.contains('driver')) {
      return 'Driver Error';
    }
    return 'Win32 Error';
  }

  String _getWin32ErrorMessage(int errorCode) {
    switch (errorCode) {
      case 5:
        return 'ERROR_ACCESS_DENIED (Check printer permissions)';
      case 6:
        return 'ERROR_INVALID_HANDLE (Spooler handle invalid)';
      case 1801:
        return 'ERROR_INVALID_PRINTER_NAME (Printer not installed on Windows)';
      case 1795:
        return 'ERROR_UNKNOWN_PRINTER_DRIVER (Corrupted driver)';
      case 1168:
        return 'ERROR_NOT_FOUND (Device offline or disconnected)';
      default:
        return 'Code $errorCode';
    }
  }
}
