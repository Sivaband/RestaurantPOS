enum PrinterSize {
  mm58(name: "58mm", width: 384),
  mm80(name: "80mm", width: 576);

  const PrinterSize({required this.name, required this.width});
  final String name;
  final int width;
}

class PrinterDevice {
  final String name;
  final String address;

  const PrinterDevice({
    required this.name,
    required this.address,
  });
}
