import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';

/// Badge bulat logo CampusCare (tetap tegak, tanpa terpotong).
class CampusCareLogoBadge extends StatelessWidget {
  final double size;
  final String logoAsset;
  final double zoomScale;

  const CampusCareLogoBadge({
    super.key,
    required this.size,
    this.logoAsset = CampusCareLoader.defaultLogoAsset,
    this.zoomScale = 1.22,
  });

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFF0E473D),
        child: Transform.scale(
          scale: zoomScale,
          child: Image.asset(
            logoAsset,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => Icon(
              Icons.school_rounded,
              color: Colors.white,
              size: size * 0.52,
            ),
          ),
        ),
      ),
    );
  }
}

/// Busur progres melingkar di sekeliling logo.
class CampusCareArcPainter extends CustomPainter {
  final double sweepAngle;
  final Color trackColor;
  final Color arcColor;
  final double strokeWidth;

  const CampusCareArcPainter({
    required this.sweepAngle,
    required this.trackColor,
    required this.arcColor,
    this.strokeWidth = 3.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (sweepAngle > 0) {
      final arcPaint = Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CampusCareArcPainter oldDelegate) {
    return oldDelegate.sweepAngle != sweepAngle ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.arcColor != arcColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class CampusCareLoader extends StatefulWidget {
  static const String defaultLogoAsset = 'assets/images/logo_CampusCare.png';

  final double size;
  final String? message;
  final String logoAsset;

  const CampusCareLoader({
    super.key,
    this.size = 64,
    this.message,
    this.logoAsset = defaultLogoAsset,
  });

  @override
  State<CampusCareLoader> createState() => _CampusCareLoaderState();
}

class _CampusCareLoaderState extends State<CampusCareLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ringSize = widget.size;
    final logoSize = ringSize * 0.78;
    final strokeWidth = (ringSize * 0.055).clamp(2.4, 4.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            final pulse = 0.96 + 0.04 * ((math.sin(t * 2 * math.pi) + 1) / 2);

            return SizedBox(
              width: ringSize,
              height: ringSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: t * 2 * math.pi,
                    child: CustomPaint(
                      size: Size(ringSize, ringSize),
                      painter: CampusCareArcPainter(
                        sweepAngle: math.pi * 0.78,
                        trackColor: AppColors.primaryTeal.withValues(
                          alpha: 0.14,
                        ),
                        arcColor: AppColors.primaryTeal,
                        strokeWidth: strokeWidth,
                      ),
                    ),
                  ),
                  Transform.scale(scale: pulse, child: child),
                ],
              ),
            );
          },
          child: CampusCareLogoBadge(
            size: logoSize,
            logoAsset: widget.logoAsset,
          ),
        ),
        if (widget.message != null && widget.message!.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            widget.message!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textGrey,
            ),
          ),
        ],
      ],
    );
  }
}

class CampusCareLoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final String? message;
  final Widget child;

  const CampusCareLoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Positioned.fill(
            child: AbsorbPointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.35),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: CampusCareLoader(
                      size: 66,
                      message: message ?? 'Mohon tunggu...',
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class ReportListSkeleton extends StatefulWidget {
  final int itemCount;
  final EdgeInsetsGeometry padding;

  const ReportListSkeleton({
    super.key,
    this.itemCount = 4,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  State<ReportListSkeleton> createState() => _ReportListSkeletonState();
}

class _ReportListSkeletonState extends State<ReportListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  Widget _bone({
    required double width,
    required double height,
    required Color color,
    double radius = 8,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final boneColor = Color.lerp(
          const Color(0xFFE3ECEB),
          const Color(0xFFF1F6F5),
          _shimmerController.value,
        )!;

        return Padding(
          padding: widget.padding,
          child: Column(
            children: List.generate(widget.itemCount, (index) {
              return Container(
                margin: EdgeInsets.only(
                  bottom: index == widget.itemCount - 1 ? 0 : 12,
                ),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _bone(width: 56, height: 56, color: boneColor, radius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _bone(width: 110, height: 11, color: boneColor),
                          const SizedBox(height: 8),
                          _bone(
                            width: double.infinity,
                            height: 14,
                            color: boneColor,
                          ),
                          const SizedBox(height: 7),
                          _bone(width: 145, height: 10, color: boneColor),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _bone(width: 58, height: 22, color: boneColor, radius: 20),
                  ],
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
