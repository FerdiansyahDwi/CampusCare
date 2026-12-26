import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/app_colors.dart';
import '../../services/room_service.dart';

class ScanQrPage extends StatefulWidget {
  const ScanQrPage({super.key});

  @override
  State<ScanQrPage> createState() => _ScanQrPageState();
}

class _ScanQrPageState extends State<ScanQrPage> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final RoomService _roomService = RoomService();
  final TextEditingController _manualCodeController = TextEditingController();

  bool _isProcessing = false;
  bool _isTorchOn = false;
  String? _inlineError;
  DateTime? _lastInvalidTime;
  String? _lastNotFoundCode;
  DateTime? _lastNotFoundTime;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCodeController.dispose();
    super.dispose();
  }

  void _setInlineError(String message) {
    if (!mounted) return;
    setState(() => _inlineError = message);
  }

  Future<void> _processRoomCode(
    String rawValue, {
    bool fromManual = false,
  }) async {
    if (_isProcessing) return;
    final cleanRaw = rawValue.trim();
    if (cleanRaw.isEmpty) return;

    // Ekstrak kode ruangan jika QR berformat: campuscare://report?room=R-204
    String roomCode = cleanRaw;
    final uri = Uri.tryParse(cleanRaw);
    if (uri != null && uri.queryParameters.containsKey('room')) {
      roomCode = (uri.queryParameters['room'] ?? '').trim();
    }

    // Tolak QR asing / URL berisi "/" atau "//" sebelum memanggil Firestore
    if (!RoomService.isValidRoomCode(roomCode)) {
      final now = DateTime.now();
      if (fromManual ||
          _lastInvalidTime == null ||
          now.difference(_lastInvalidTime!).inMilliseconds >= 2000) {
        _lastInvalidTime = now;
        _setInlineError(
          fromManual
              ? 'Format kode tidak valid (contoh: R-204).'
              : 'Kode QR ini bukan stiker ruangan CampusCare.',
        );
      }
      return;
    }

    final normalizedCode = roomCode.toUpperCase();
    final now = DateTime.now();

    // Cegah kamera memanggil Firestore berulang untuk barcode valid yang tidak terdaftar
    if (!fromManual &&
        _lastNotFoundCode == normalizedCode &&
        _lastNotFoundTime != null &&
        now.difference(_lastNotFoundTime!).inSeconds < 3) {
      return;
    }

    setState(() {
      _isProcessing = true;
      _inlineError = null;
    });
    await _scannerController.stop();

    try {
      final RoomData? room = await _roomService.getRoomByCode(normalizedCode);
      if (!mounted) return;

      if (room != null) {
        _lastNotFoundCode = null;
        _lastNotFoundTime = null;
        _showRoomFoundSheet(room);
      } else {
        _lastNotFoundCode = normalizedCode;
        _lastNotFoundTime = DateTime.now();
        _setInlineError('Kode ruangan "$normalizedCode" tidak ditemukan.');
        await _resumeScanner();
      }
    } catch (_) {
      _lastNotFoundCode = normalizedCode;
      _lastNotFoundTime = DateTime.now();
      if (!mounted) return;
      _setInlineError(
        'Gagal membaca data ruangan. Periksa koneksi lalu coba lagi.',
      );
      await _resumeScanner();
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.trim().isEmpty) return;

    await _processRoomCode(rawValue);
  }

  Future<void> _handleManualSubmit() async {
    final code = _manualCodeController.text.trim();
    if (code.isEmpty) {
      _setInlineError('Masukkan kode ruangan terlebih dahulu.');
      return;
    }
    FocusScope.of(context).unfocus();
    await _processRoomCode(code, fromManual: true);
  }

  Future<void> _resumeScanner() async {
    if (!mounted) return;
    setState(() => _isProcessing = false);
    await _scannerController.start();
  }

  void _showRoomFoundSheet(RoomData room) {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTeal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.meeting_room_rounded,
                    color: AppColors.primaryTeal,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ruangan Terdeteksi',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textGrey,
                        ),
                      ),
                      Text(
                        room.roomName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      Text(
                        '${room.code} • ${room.building}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryTeal,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _resumeScanner();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textGrey,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Scan Ulang'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pop(context, room);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryTeal,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Buat Laporan',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final scanBoxSize = size.width * 0.68;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Live Camera Feed Full Screen
          Positioned.fill(
            child: MobileScanner(
              controller: _scannerController,
              onDetect: _onDetect,
            ),
          ),

          // 2. Overlay Gelap Transparan dengan Lubang Kotak Scan
          Positioned.fill(
            child: CustomPaint(
              painter: _ScannerOverlayPainter(
                scanBoxSize: scanBoxSize,
                verticalOffset: -60,
              ),
            ),
          ),

          // 3. Sudut Putih (Corner Brackets) & Garis Scan Tengah
          Center(
            child: Transform.translate(
              offset: const Offset(0, -60),
              child: SizedBox(
                width: scanBoxSize,
                height: scanBoxSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: Size(scanBoxSize, scanBoxSize),
                      painter: _CornerBracketPainter(),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      height: 1.5,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.7),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.5),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Pill Instruksi di Bawah Kotak Scan
          Center(
            child: Transform.translate(
              offset: Offset(0, (scanBoxSize / 2) - 24),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _isProcessing
                      ? 'Memeriksa data ruangan...'
                      : 'Arahkan kamera ke stiker QR ruangan',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),

          // 5. Header Transparan di Atas (Back & Judul)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Scan Room QR',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
            ),
          ),

          // 6. Panel Bawah Putih (Input Manual + Torch + Pesan Inline)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Atau masukkan ID Ruangan secara manual',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textDark,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Cek label kode yang tertulis di bawah stiker QR',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: () async {
                            await _scannerController.toggleTorch();
                            setState(() => _isTorchOn = !_isTorchOn);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _isTorchOn
                                  ? AppColors.primaryTeal.withValues(
                                      alpha: 0.15,
                                    )
                                  : const Color(0xFFF0F4F3),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _isTorchOn
                                  ? Icons.flash_on_rounded
                                  : Icons.flash_off_rounded,
                              size: 20,
                              color: AppColors.primaryTeal,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: TextField(
                              controller: _manualCodeController,
                              textCapitalization: TextCapitalization.characters,
                              textInputAction: TextInputAction.go,
                              onChanged: (_) {
                                if (_inlineError != null) {
                                  setState(() => _inlineError = null);
                                }
                              },
                              onSubmitted: (_) => _handleManualSubmit(),
                              decoration: InputDecoration(
                                hintText: 'Contoh: R-204',
                                hintStyle: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black38,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF6F8F8),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            onPressed: _isProcessing
                                ? null
                                : _handleManualSubmit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryTeal,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Continue',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_inlineError != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDECEC),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: Color(0xFFC0392B),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _inlineError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFC0392B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  final double scanBoxSize;
  final double verticalOffset;

  _ScannerOverlayPainter({required this.scanBoxSize, this.verticalOffset = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final center = Offset(size.width / 2, (size.height / 2) + verticalOffset);
    final cutoutRect = Rect.fromCenter(
      center: center,
      width: scanBoxSize,
      height: scanBoxSize,
    );

    final cutoutPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(cutoutRect, const Radius.circular(18)),
      );

    final overlayPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );

    final paint = Paint()..color = Colors.black.withValues(alpha: 0.48);
    canvas.drawPath(overlayPath, paint);
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.scanBoxSize != scanBoxSize ||
      oldDelegate.verticalOffset != verticalOffset;
}

class _CornerBracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 3.5;
    const double cornerLength = 28;
    const double radius = 16;

    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, cornerLength)
      ..lineTo(0, radius)
      ..quadraticBezierTo(0, 0, radius, 0)
      ..lineTo(cornerLength, 0)
      ..moveTo(size.width - cornerLength, 0)
      ..lineTo(size.width - radius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, radius)
      ..lineTo(size.width, cornerLength)
      ..moveTo(0, size.height - cornerLength)
      ..lineTo(0, size.height - radius)
      ..quadraticBezierTo(0, size.height, radius, size.height)
      ..lineTo(cornerLength, size.height)
      ..moveTo(size.width - cornerLength, size.height)
      ..lineTo(size.width - radius, size.height)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width,
        size.height - radius,
      )
      ..lineTo(size.width, size.height - cornerLength);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
