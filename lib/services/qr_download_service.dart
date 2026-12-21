// add David (file baru untuk menambahkan service untuk download qr sticker)
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class QrDownloadService {
  static Future<String?> saveStickerAsPng({
    required GlobalKey boundaryKey,
    required String fileName,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    // Render widget stiker ke gambar resolusi tajam (3x)
    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final Uint8List pngBytes = byteData.buffer.asUint8List();

    return await FileSaver.instance.saveFile(
      name: fileName,
      bytes: pngBytes,
      fileExtension: 'png',
      mimeType: MimeType.png,
    );
  }
}