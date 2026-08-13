import 'printer_capabilities.dart';

enum PrinterTransportType { bluetooth, usb, wifi, lan, windowsRaw, pdf }

enum PrinterPaperWidth {
  mm58(name: "58mm", width: 384),
  mm80(name: "80mm", width: 576);

  const PrinterPaperWidth({required this.name, required this.width});
  final String name;
  final int width;
}

class PrinterDevice {
  final String name;
  final String address; // MAC address for BT, Queue Name for Windows, or Port/IP
  final PrinterTransportType transport;
  final int? vendorId;
  final int? productId;
  final String? driverName;
  final String? portName;
  final bool isDefault;
  final bool isOnline;
  final bool supportsRaw;
  final bool supportsEscPos;
  final PrinterPaperWidth paperWidth;
  final bool autoConnect;
  final PrinterCapabilities capabilities;

  const PrinterDevice({
    required this.name,
    required this.address,
    required this.transport,
    this.vendorId,
    this.productId,
    this.driverName,
    this.portName,
    this.isDefault = false,
    this.isOnline = true,
    this.supportsRaw = true,
    this.supportsEscPos = true,
    this.paperWidth = PrinterPaperWidth.mm80,
    this.autoConnect = false,
    this.capabilities = const PrinterCapabilities(),
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'transport': transport.name,
        'vendorId': vendorId,
        'productId': productId,
        'driverName': driverName,
        'portName': portName,
        'isDefault': isDefault,
        'isOnline': isOnline,
        'supportsRaw': supportsRaw,
        'supportsEscPos': supportsEscPos,
        'paperWidth': paperWidth.name,
        'autoConnect': autoConnect,
        'capabilities': capabilities.toMap(),
      };

  factory PrinterDevice.fromMap(Map<String, dynamic> map) {
    return PrinterDevice(
      name: map['name'] ?? '',
      address: map['address'] ?? '',
      transport: PrinterTransportType.values.firstWhere(
        (e) => e.name == map['transport'],
        orElse: () => PrinterTransportType.usb,
      ),
      vendorId: map['vendorId'],
      productId: map['productId'],
      driverName: map['driverName'],
      portName: map['portName'],
      isDefault: map['isDefault'] ?? false,
      isOnline: map['isOnline'] ?? true,
      supportsRaw: map['supportsRaw'] ?? true,
      supportsEscPos: map['supportsEscPos'] ?? true,
      paperWidth: PrinterPaperWidth.values.firstWhere(
        (e) => e.name == map['paperWidth'],
        orElse: () => PrinterPaperWidth.mm80,
      ),
      autoConnect: map['autoConnect'] ?? false,
      capabilities: map['capabilities'] != null
          ? PrinterCapabilities.fromMap(Map<String, dynamic>.from(map['capabilities']))
          : const PrinterCapabilities(),
    );
  }
}
