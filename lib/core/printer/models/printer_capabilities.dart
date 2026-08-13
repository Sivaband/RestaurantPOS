class PrinterCapabilities {
  final bool supportsRaw;
  final bool supportsEscPos;
  final bool supportsRaster;
  final bool supportsCut;
  final bool supportsDrawer;
  final bool supportsQr;
  final bool supportsBarcode;
  final bool supportsImage;
  final bool supportsUtf8;
  final bool hasBeep;
  final int paperWidth; // e.g. 80 or 58
  final int dotsPerLine; // e.g. 576 or 384

  const PrinterCapabilities({
    this.supportsRaw = true,
    this.supportsEscPos = true,
    this.supportsRaster = true,
    this.supportsCut = true,
    this.supportsDrawer = true,
    this.supportsQr = true,
    this.supportsBarcode = true,
    this.supportsImage = true,
    this.supportsUtf8 = true,
    this.hasBeep = false,
    this.paperWidth = 80,
    this.dotsPerLine = 576,
  });

  // Backward compatibility getters
  bool get hasCut => supportsCut;
  bool get hasQr => supportsQr;
  bool get hasDrawer => supportsDrawer;
  bool get hasImage => supportsImage;

  const PrinterCapabilities.generic80mm()
      : supportsRaw = true,
        supportsEscPos = true,
        supportsRaster = true,
        supportsCut = true,
        supportsDrawer = true,
        supportsQr = true,
        supportsBarcode = true,
        supportsImage = true,
        supportsUtf8 = true,
        hasBeep = false,
        paperWidth = 80,
        dotsPerLine = 576;

  const PrinterCapabilities.generic58mm()
      : supportsRaw = true,
        supportsEscPos = true,
        supportsRaster = true,
        supportsCut = false,
        supportsDrawer = false,
        supportsQr = true,
        supportsBarcode = true,
        supportsImage = true,
        supportsUtf8 = true,
        hasBeep = false,
        paperWidth = 58,
        dotsPerLine = 384;

  Map<String, dynamic> toMap() => {
        'supportsRaw': supportsRaw,
        'supportsEscPos': supportsEscPos,
        'supportsRaster': supportsRaster,
        'supportsCut': supportsCut,
        'supportsDrawer': supportsDrawer,
        'supportsQr': supportsQr,
        'supportsBarcode': supportsBarcode,
        'supportsImage': supportsImage,
        'supportsUtf8': supportsUtf8,
        'hasBeep': hasBeep,
        'paperWidth': paperWidth,
        'dotsPerLine': dotsPerLine,
      };

  factory PrinterCapabilities.fromMap(Map<String, dynamic> map) {
    return PrinterCapabilities(
      supportsRaw: map['supportsRaw'] ?? map['hasRaw'] ?? true,
      supportsEscPos: map['supportsEscPos'] ?? true,
      supportsRaster: map['supportsRaster'] ?? true,
      supportsCut: map['supportsCut'] ?? map['hasCut'] ?? true,
      supportsDrawer: map['supportsDrawer'] ?? map['hasDrawer'] ?? true,
      supportsQr: map['supportsQr'] ?? map['hasQr'] ?? true,
      supportsBarcode: map['supportsBarcode'] ?? true,
      supportsImage: map['supportsImage'] ?? map['hasImage'] ?? true,
      supportsUtf8: map['supportsUtf8'] ?? true,
      hasBeep: map['hasBeep'] ?? false,
      paperWidth: map['paperWidth'] ?? 80,
      dotsPerLine: map['dotsPerLine'] ?? 576,
    );
  }
}
