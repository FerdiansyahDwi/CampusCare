import 'package:flutter/material.dart';

class CampusPatternBackground extends StatelessWidget {
  final Widget child;

  const CampusPatternBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(painter: const _CampusPatternPainter(), child: child),
    );
  }
}

class _CampusPatternPainter extends CustomPainter {
  const _CampusPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);

    // 1. Dasar putih dengan gradasi sage/mint sangat lembut
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFAFCFC), Color(0xFFF2F8F7), Color(0xFFE6F1EF)],
        stops: [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // 2. Sapuan gradasi radial hijau samar di sudut kanan atas & kiri bawah
    const teal = Color(0xFF134E4A);
    final topWashCenter = Offset(size.width * 0.92, size.height * 0.14);
    final topWashRadius = size.width * 0.65;
    canvas.drawCircle(
      topWashCenter,
      topWashRadius,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                teal.withValues(alpha: 0.055),
                teal.withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: topWashCenter, radius: topWashRadius),
            ),
    );

    final bottomWashCenter = Offset(size.width * 0.08, size.height * 0.88);
    final bottomWashRadius = size.width * 0.72;
    canvas.drawCircle(
      bottomWashCenter,
      bottomWashRadius,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFF1F8A80).withValues(alpha: 0.065),
                const Color(0xFF1F8A80).withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: bottomWashCenter,
                radius: bottomWashRadius,
              ),
            ),
    );

    // 3. Garis lengkung tipis menyerupai kontur arsitektur kampus
    final ringPaintOuter = Paint()
      ..color = teal.withValues(alpha: 0.045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final ringPaintInner = Paint()
      ..color = teal.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final upperArcCenter = Offset(size.width * 1.02, size.height * 0.24);
    canvas.drawCircle(upperArcCenter, size.width * 0.42, ringPaintOuter);
    canvas.drawCircle(upperArcCenter, size.width * 0.52, ringPaintInner);

    final lowerArcCenter = Offset(-size.width * 0.06, size.height * 0.74);
    canvas.drawCircle(lowerArcCenter, size.width * 0.36, ringPaintOuter);
    canvas.drawCircle(lowerArcCenter, size.width * 0.46, ringPaintInner);

    // 4. Aksen titik grid halus di dua sisi halaman
    final dotPaint = Paint()
      ..color = teal.withValues(alpha: 0.055)
      ..style = PaintingStyle.fill;

    const double spacing = 22.0;
    const double dotRadius = 1.5;

    final rightStartX = size.width - (spacing * 4.5);
    final rightStartY = size.height * 0.34;
    for (int row = 0; row < 5; row++) {
      for (int col = 0; col < 4; col++) {
        canvas.drawCircle(
          Offset(rightStartX + col * spacing, rightStartY + row * spacing),
          dotRadius,
          dotPaint,
        );
      }
    }

    final leftStartX = 18.0;
    final leftStartY = size.height * 0.62;
    for (int row = 0; row < 4; row++) {
      for (int col = 0; col < 3; col++) {
        canvas.drawCircle(
          Offset(leftStartX + col * spacing, leftStartY + row * spacing),
          dotRadius,
          dotPaint,
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CampusPatternPainter oldDelegate) => false;
}
