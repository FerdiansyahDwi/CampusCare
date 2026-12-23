import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../floating_notch_nav_bar.dart';

class StudentBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final VoidCallback onScanTap;

  const StudentBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.onScanTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: FloatingNotchNavBar(
            selectedIndex: selectedIndex,
            onItemSelected: onItemSelected,
            barHeight: 58,
            buttonSize: 36,
            notchGap: 3.5,
            cornerRadius: 18,
            shoulderRadius: 6.5,
            stitchInset: 3.5,
            innerHorizontalPadding: 16,
            margin: const EdgeInsets.fromLTRB(12, 0, 0, 12),
            items: const [
              FloatingNotchItem(
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                label: 'Home',
              ),
              FloatingNotchItem(
                icon: Icons.assignment_outlined,
                activeIcon: Icons.assignment_rounded,
                label: 'Riwayat',
              ),
              FloatingNotchItem(
                icon: Icons.campaign_outlined,
                activeIcon: Icons.campaign_rounded,
                label: 'Info',
              ),
              FloatingNotchItem(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'Profil',
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 12),
            child: SizedBox(
              height: 58,
              child: Center(child: _ScanQrButton(onTap: onScanTap)),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScanQrButton extends StatefulWidget {
  final VoidCallback onTap;

  const _ScanQrButton({required this.onTap});

  @override
  State<_ScanQrButton> createState() => _ScanQrButtonState();
}

class _ScanQrButtonState extends State<_ScanQrButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          width: 50,
          height: 50,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E847B), Color(0xFF0E4A45)],
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x420B3632),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(50, 50),
                painter: _QrDashedRingPainter(
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ),
              const Icon(
                Icons.qr_code_scanner_rounded,
                color: Colors.white,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QrDashedRingPainter extends CustomPainter {
  final Color color;

  _QrDashedRingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addOval((Offset.zero & size).deflate(4.0));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round;

    const dashLength = 4.0;
    const gapLength = 3.2;
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrDashedRingPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
