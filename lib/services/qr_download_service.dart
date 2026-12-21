import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';

class QrDownloadService {
  /// Menangkap widget yang dibungkus RepaintBoundary (stickerBoundaryKey)
  /// dan menyimpannya langsung ke Galeri HP sebagai file PNG.
  static Future<String?> saveStickerAsPng({
    required GlobalKey boundaryKey,
    required String fileName,
  }) async {
    // 1. Render widget menjadi gambar PNG resolusi tinggi
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (byteData == null) return null;

    final Uint8List pngBytes = byteData.buffer.asUint8List();

    // 2. Simpan langsung ke Galeri HP (izin otomatis diminta oleh Gal)
    await Gal.putImageBytes(pngBytes, album: 'CampusCare', name: fileName);

    return '$fileName.png';
  }
}
