import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

class SuccessReportDialog extends StatefulWidget {
  final String? title;
  final String? message;
  final String buttonText;
  final String reportTitle;
  final String roomName;
  final Duration autoCloseDuration;

  const SuccessReportDialog({
    super.key,
    this.title,
    this.message,
    this.buttonText = 'Oke, Mengerti',
    this.reportTitle = '',
    this.roomName = '',
    this.autoCloseDuration = const Duration(milliseconds: 2200),
  });

  /// Pop-up animasi centang terpusat untuk User & Admin.
  /// Bisa dipanggil dengan (`title`, `message`) atau (`reportTitle`, `roomName`).
  static Future<void> show(
    BuildContext context, {
    String? title,
    String? message,
    String buttonText = 'Oke, Mengerti',
    String reportTitle = '',
    String roomName = '',
    Duration autoCloseDuration = const Duration(milliseconds: 2200),
  }) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return SuccessReportDialog(
          title: title,
          message: message,
          buttonText: buttonText,
          reportTitle: reportTitle,
          roomName: roomName,
          autoCloseDuration: autoCloseDuration,
        );
      },
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.84, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<SuccessReportDialog> createState() => _SuccessReportDialogState();
}

class _SuccessReportDialogState extends State<SuccessReportDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _autoCloseTimer;
  bool _isDismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..forward();

    _autoCloseTimer = Timer(widget.autoCloseDuration, _dismiss);
  }

  void _dismiss() {
    if (_isDismissed || !mounted) return;
    _isDismissed = true;
    _autoCloseTimer?.cancel();
    Navigator.of(context, rootNavigator: true).pop();
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayTitle = widget.title ?? 'Laporan Berhasil Dikirim!';
    final displayMessage =
        widget.message ??
        'Laporan "${widget.reportTitle}" di ${widget.roomName} telah diteruskan ke petugas sarpras.';

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: math.min(MediaQuery.of(context).size.width * 0.82, 320),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A2E2B).withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final circleT = Curves.easeOutBack.transform(
                      (_controller.value / 0.45).clamp(0.0, 1.0),
                    );
                    final checkT = Curves.easeInOutCubic.transform(
                      ((_controller.value - 0.35) / 0.45).clamp(0.0, 1.0),
                    );
                    final rippleT = Curves.easeOut.transform(
                      ((_controller.value - 0.45) / 0.55).clamp(0.0, 1.0),
                    );

                    return CustomPaint(
                      painter: _AnimatedCheckPainter(
                        circleScale: circleT,
                        checkProgress: checkT,
                        rippleProgress: rippleT,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Text(
                displayTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF134E4A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                displayMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Color(0xFF5A6B69),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: _dismiss,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF134E4A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    widget.buttonText,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedCheckPainter extends CustomPainter {
  final double circleScale;
  final double checkProgress;
  final double rippleProgress;

  _AnimatedCheckPainter({
    required this.circleScale,
    required this.checkProgress,
    required this.rippleProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.36;

    if (rippleProgress > 0 && rippleProgress < 1) {
      final rippleRadius = baseRadius + (size.width * 0.14 * rippleProgress);
      final ripplePaint = Paint()
        ..color = const Color(0xFF229489)
            .withValues(alpha: (1.0 - rippleProgress) * 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0 * (1.0 - rippleProgress * 0.5);
      canvas.drawCircle(center, rippleRadius, ripplePaint);
    }

    final haloRadius = baseRadius * 1.16 * circleScale.clamp(0.0, 1.15);
    canvas.drawCircle(
      center,
      haloRadius,
      Paint()..color = const Color(0xFF134E4A).withValues(alpha: 0.10),
    );

    final circleRadius = baseRadius * circleScale.clamp(0.0, 1.15);
    final circleRect = Rect.fromCircle(center: center, radius: circleRadius);
    canvas.drawCircle(
      center,
      circleRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF229489), Color(0xFF134E4A)],
        ).createShader(circleRect),
    );

    if (checkProgress > 0) {
      final checkPath = Path()
        ..moveTo(size.width * 0.34, size.height * 0.51)
        ..lineTo(size.width * 0.45, size.height * 0.62)
        ..lineTo(size.width * 0.67, size.height * 0.39);

      final checkPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      for (final metric in checkPath.computeMetrics()) {
        final extract = metric.extractPath(0.0, metric.length * checkProgress);
        canvas.drawPath(extract, checkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckPainter oldDelegate) {
    return oldDelegate.circleScale != circleScale ||
        oldDelegate.checkProgress != checkProgress ||
        oldDelegate.rippleProgress != rippleProgress;
  }
}
