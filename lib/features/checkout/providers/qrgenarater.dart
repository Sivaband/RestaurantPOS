import 'dart:ui' as ui;                 
import 'package:image/image.dart' as img; 
import 'package:qr_flutter/qr_flutter.dart';

Future<img.Image> generateQrImage(String data) async {
  final painter = QrPainter(
    data: data,
    version: QrVersions.auto,
    gapless: true,
  );

  final picData = await painter.toImageData(10);
  final codec = await ui.instantiateImageCodec(picData!.buffer.asUint8List());
  final frame = await codec.getNextFrame();

  final byteData = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  final pngBytes = byteData!.buffer.asUint8List();

  return img.decodeImage(pngBytes)!;
}