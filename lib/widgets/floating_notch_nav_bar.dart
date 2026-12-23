import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FloatingNotchItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const FloatingNotchItem({
    required this.icon,
    IconData? activeIcon,
    required this.label,
  }) : activeIcon = activeIcon ?? icon;
}

class FloatingNotchNavBar extends StatefulWidget {
  final List<FloatingNotchItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  // Palet warm felt / cream linen agar hidup & tidak menyatu dengan halaman putih
  final Color barColorTop;
  final Color barColorMiddle;
  final Color barColorBottom;
  final Color outerBorderColor;
  final Color stitchColor;
  final Color activeButtonTopColor;
  final Color activeButtonBottomColor;
  final Color activeIconColor;
  final Color inactiveIconColor;
  final Color activeLabelColor;
  final Color notchTintColor;
  final Color shadowColor;

  final double barHeight;
  final double buttonSize;
  final double notchGap;
  final double cornerRadius;
  final double shoulderRadius;
  final double stitchInset;
  final double innerHorizontalPadding;
  final EdgeInsetsGeometry margin;
  final bool showDashedBorder;

  const FloatingNotchNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    this.barColorTop = const Color(0xFFFBF8F2),
    this.barColorMiddle = const Color(0xFFF2ECE0),
    this.barColorBottom = const Color(0xFFE5DDD0),
    this.outerBorderColor = const Color(0xFFCFC5B4),
    this.stitchColor = const Color(0xFF9C9282),
    this.activeButtonTopColor = const Color(0xFF1E847B),
    this.activeButtonBottomColor = const Color(0xFF0E4A45),
    this.activeIconColor = Colors.white,
    this.inactiveIconColor = const Color(0xFF706A5F),
    this.activeLabelColor = const Color(0xFF134E4A),
    this.notchTintColor = const Color(0xFF134E4A),
    this.shadowColor = const Color(0x36241F17),
    this.barHeight = 58,
    this.buttonSize = 40,
    this.notchGap = 4.0,
    this.cornerRadius = 20,
    this.shoulderRadius = 8.0,
    this.stitchInset = 4.0,
    this.innerHorizontalPadding = 16,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.showDashedBorder = true,
  });

  @override
  State<FloatingNotchNavBar> createState() => _FloatingNotchNavBarState();
}

class _FloatingNotchNavBarState extends State<FloatingNotchNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late double _fromIndex;
  late double _toIndex;
  late int _fromIconIndex;
  late int _lastSelectedIndex;

  // 0.0 = titik tengah tombol tepat di tepi atas bar (50% di luar, 50% di dalam)
  static const double _restingCenterDy = 0.0;
  // Ruang transparan di atas bar agar lompatan tinggi tidak terpotong (tembus sentuhan)
  static const double _topOffset = 60.0;

  @override
  void initState() {
    super.initState();
    _fromIndex = widget.selectedIndex.toDouble();
    _toIndex = widget.selectedIndex.toDouble();
    _fromIconIndex = widget.selectedIndex;
    _lastSelectedIndex = widget.selectedIndex;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: 1.0,
    );
  }

  double get _currentAnimatedPos {
    final slideT = Curves.easeInOutCubic.transform(_controller.value);
    return lerpDouble(_fromIndex, _toIndex, slideT) ?? _toIndex;
  }

  @override
  void didUpdateWidget(covariant FloatingNotchNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _fromIndex = _currentAnimatedPos;
      _toIndex = widget.selectedIndex.toDouble();
      _fromIconIndex = _lastSelectedIndex;
      _lastSelectedIndex = widget.selectedIndex;

      final distance = (_toIndex - _fromIndex).abs();
      final durationMs = (420 + (distance * 40)).round().clamp(420, 520);
      _controller.duration = Duration(milliseconds: durationMs);
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap(int index) {
    HapticFeedback.selectionClick();
    widget.onItemSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final buttonRadius = widget.buttonSize / 2;
    final activeIconSize = (widget.buttonSize * 0.48).clamp(18.0, 21.0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: widget.margin,
        child: SizedBox(
          height: _topOffset + widget.barHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final barWidth = constraints.maxWidth;
              final innerPad = widget.innerHorizontalPadding;
              final usableWidth = math.max(1.0, barWidth - (innerPad * 2));
              final slotWidth = usableWidth / widget.items.length;

              double centerXForIndex(double idx) {
                return innerPad + (slotWidth * (idx + 0.5));
              }

              return RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;
                    final slideT = Curves.easeInOutCubic.transform(t);
                    final posIndex =
                        lerpDouble(_fromIndex, _toIndex, slideT) ?? _toIndex;
                    final notchCenterX = centerXForIndex(posIndex);

                    final jumpDistance = (_toIndex - _fromIndex).abs();
                    // Lompatan lebih tinggi & terasa lebih hidup
                    final maxHopHeight = (20.0 + jumpDistance * 6.5).clamp(
                      22.0,
                      35.0,
                    );

                    double hopOffsetY = 0.0;
                    double scaleX = 1.0;
                    double scaleY = 1.0;

                    if (t < 1.0 && jumpDistance > 0.01) {
                      if (t <= 0.76) {
                        final flightT = t / 0.76;
                        final arc = math.sin(flightT * math.pi);
                        hopOffsetY = -arc * maxHopHeight;
                        scaleX = 1.0 - (0.08 * arc);
                        scaleY = 1.0 + (0.10 * arc);
                      } else {
                        final settleT = (t - 0.76) / 0.24;
                        final bounce = math.sin(settleT * math.pi);
                        hopOffsetY = bounce * 4.0;
                        scaleX = 1.0 + (0.12 * bounce);
                        scaleY = 1.0 - (0.10 * bounce);
                      }
                    }

                    final bool showNewIcon = t >= 0.42;
                    final int activeIconIdx =
                        (showNewIcon ? widget.selectedIndex : _fromIconIndex)
                            .clamp(0, widget.items.length - 1);

                    double iconOpacity = 1.0;
                    double iconScale = 1.0;
                    if (t < 1.0 && jumpDistance > 0.01) {
                      if (!showNewIcon) {
                        final p = 1.0 - (t / 0.42);
                        iconOpacity = p.clamp(0.0, 1.0);
                        iconScale = 0.65 + (0.35 * iconOpacity);
                      } else {
                        final p = ((t - 0.42) / 0.38).clamp(0.0, 1.0);
                        iconOpacity = p;
                        iconScale = 0.65 + (0.35 * p);
                      }
                    }

                    final buttonCenterY =
                        _topOffset + _restingCenterDy + hopOffsetY;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 1. Body bar warm cream dengan cekungan & garis jahitan
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _FloatingNotchBarPainter(
                              notchCenterX: notchCenterX,
                              topOffset: _topOffset,
                              barHeight: widget.barHeight,
                              buttonRadius: buttonRadius,
                              notchGap: widget.notchGap,
                              restingCenterDy: _restingCenterDy,
                              shoulderRadius: widget.shoulderRadius,
                              cornerRadius: widget.cornerRadius,
                              stitchInset: widget.stitchInset,
                              barColorTop: widget.barColorTop,
                              barColorMiddle: widget.barColorMiddle,
                              barColorBottom: widget.barColorBottom,
                              outerBorderColor: widget.outerBorderColor,
                              stitchColor: widget.stitchColor,
                              notchTintColor: widget.notchTintColor,
                              shadowColor: widget.shadowColor,
                              showDashedBorder: widget.showDashedBorder,
                            ),
                          ),
                        ),

                        // 2. Slot ikon tidak aktif, label aktif & area sentuh (full height bar!)
                        Positioned(
                          left: innerPad,
                          right: innerPad,
                          top: _topOffset,
                          height: widget.barHeight,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: List.generate(widget.items.length, (i) {
                              final item = widget.items[i];
                              final isSelected = i == widget.selectedIndex;

                              final proximity = (1.0 - (posIndex - i).abs())
                                  .clamp(0.0, 1.0);
                              final inactiveOpacity = (1.0 - proximity * 1.45)
                                  .clamp(0.0, 1.0);
                              final inactiveScale =
                                  0.65 + (0.35 * inactiveOpacity);

                              final double labelOpacity = isSelected
                                  ? (t >= 1.0
                                        ? 1.0
                                        : ((t - 0.42) / 0.44).clamp(0.0, 1.0))
                                  : 0.0;

                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _handleTap(i),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      // Ikon tidak aktif di tengah vertikal bar
                                      Center(
                                        child: Opacity(
                                          opacity: inactiveOpacity,
                                          child: Transform.scale(
                                            scale: inactiveScale,
                                            child: Icon(
                                              item.icon,
                                              size: 21,
                                              color: widget.inactiveIconColor,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Label aktif tepat di bawah jahitan notch (jauh dari tombol)
                                      if (isSelected)
                                        Positioned(
                                          bottom: 9.0,
                                          left: 2,
                                          right: 2,
                                          child: Opacity(
                                            opacity: labelOpacity,
                                            child: Transform.translate(
                                              offset: Offset(
                                                0,
                                                (1.0 - labelOpacity) * 3.0,
                                              ),
                                              child: Text(
                                                item.label.toUpperCase(),
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 8.8,
                                                  height: 1.0,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 0.55,
                                                  color:
                                                      widget.activeLabelColor,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),

                        // 3. Tombol lingkaran aktif (50% luar / 50% dalam + jahitan melingkar)
                        Positioned(
                          left: notchCenterX - buttonRadius,
                          top: buttonCenterY - buttonRadius,
                          width: widget.buttonSize,
                          height: widget.buttonSize,
                          child: IgnorePointer(
                            child: Transform.scale(
                              scaleX: scaleX,
                              scaleY: scaleY,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      widget.activeButtonTopColor,
                                      widget.activeButtonBottomColor,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: widget.activeButtonBottomColor
                                          .withValues(alpha: 0.34),
                                      blurRadius: 9,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (widget.showDashedBorder)
                                      CustomPaint(
                                        size: Size(
                                          widget.buttonSize,
                                          widget.buttonSize,
                                        ),
                                        painter: _DashedCirclePainter(
                                          color: Colors.white.withValues(
                                            alpha: 0.52,
                                          ),
                                        ),
                                      ),
                                    Opacity(
                                      opacity: iconOpacity,
                                      child: Transform.scale(
                                        scale: iconScale,
                                        child: Icon(
                                          widget
                                              .items[activeIconIdx]
                                              .activeIcon,
                                          color: widget.activeIconColor,
                                          size: activeIconSize,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FloatingNotchBarPainter extends CustomPainter {
  final double notchCenterX;
  final double topOffset;
  final double barHeight;
  final double buttonRadius;
  final double notchGap;
  final double restingCenterDy;
  final double shoulderRadius;
  final double cornerRadius;
  final double stitchInset;
  final Color barColorTop;
  final Color barColorMiddle;
  final Color barColorBottom;
  final Color outerBorderColor;
  final Color stitchColor;
  final Color notchTintColor;
  final Color shadowColor;
  final bool showDashedBorder;

  _FloatingNotchBarPainter({
    required this.notchCenterX,
    required this.topOffset,
    required this.barHeight,
    required this.buttonRadius,
    required this.notchGap,
    required this.restingCenterDy,
    required this.shoulderRadius,
    required this.cornerRadius,
    required this.stitchInset,
    required this.barColorTop,
    required this.barColorMiddle,
    required this.barColorBottom,
    required this.outerBorderColor,
    required this.stitchColor,
    required this.notchTintColor,
    required this.shadowColor,
    required this.showDashedBorder,
  });

  Path _buildRoundedNotchPath({
    required double left,
    required double right,
    required double top,
    required double bottom,
    required double cr,
    required double r,
    required double s,
    required double dy,
  }) {
    final safeCr = cr.clamp(2.0, (bottom - top) / 2);
    final safeS = math.max(1.5, s);

    // Titik singgung G1 antara bahu cembung dan cekungan setengah lingkaran
    final dist = r + safeS;
    final vDelta = safeS - dy;
    final filletDx = math.sqrt(math.max(0.0, dist * dist - vDelta * vDelta));
    final alpha = r / dist;
    final txOffset = filletDx * alpha;
    final ty = (top + dy) + vDelta * alpha;

    final minCx = left + safeCr + 4;
    final maxCx = right - safeCr - 4;
    final cx = notchCenterX.clamp(minCx, math.max(minCx, maxCx));
    final leftStart = cx - filletDx;
    final leftTx = cx - txOffset;
    final rightTx = cx + txOffset;
    final rightEnd = cx + filletDx;

    final path = Path()
      ..moveTo(left, top + safeCr)
      ..arcToPoint(
        Offset(left + safeCr, top),
        radius: Radius.circular(safeCr),
        clockwise: true,
      );

    if (leftStart >= left + safeCr) {
      path
        ..lineTo(leftStart, top)
        ..arcToPoint(
          Offset(leftTx, ty),
          radius: Radius.circular(safeS),
          clockwise: true,
        );
    } else {
      final targetX = math.max(left + safeCr, leftTx);
      path.quadraticBezierTo((left + safeCr + targetX) * 0.5, top, targetX, ty);
    }

    final cradleRightX = rightEnd <= right - safeCr
        ? rightTx
        : math.min(right - safeCr, rightTx);
    path.arcToPoint(
      Offset(cradleRightX, ty),
      radius: Radius.circular(r),
      clockwise: false,
      largeArc: false,
    );

    if (rightEnd <= right - safeCr) {
      path
        ..arcToPoint(
          Offset(rightEnd, top),
          radius: Radius.circular(safeS),
          clockwise: true,
        )
        ..lineTo(right - safeCr, top);
    } else {
      path.quadraticBezierTo(
        (cradleRightX + (right - safeCr)) * 0.5,
        top,
        right - safeCr,
        top,
      );
    }

    path
      ..arcToPoint(
        Offset(right, top + safeCr),
        radius: Radius.circular(safeCr),
        clockwise: true,
      )
      ..lineTo(right, bottom - safeCr)
      ..arcToPoint(
        Offset(right - safeCr, bottom),
        radius: Radius.circular(safeCr),
        clockwise: true,
      )
      ..lineTo(left + safeCr, bottom)
      ..arcToPoint(
        Offset(left, bottom - safeCr),
        radius: Radius.circular(safeCr),
        clockwise: true,
      )
      ..close();

    return path;
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const double dashLength = 4.5;
    const double gapLength = 3.5;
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
  void paint(Canvas canvas, Size size) {
    final top = topOffset;
    final bottom = top + barHeight;
    final rNotch = buttonRadius + notchGap;
    final barRect = Rect.fromLTWH(0, top, size.width, barHeight);

    final outerPath = _buildRoundedNotchPath(
      left: 0,
      right: size.width,
      top: top,
      bottom: bottom,
      cr: cornerRadius,
      r: rNotch,
      s: shoulderRadius,
      dy: restingCenterDy,
    );

    // 1. Bayangan hardware-accelerated agar bar terangkat jelas dari halaman putih
    canvas.drawShadow(outerPath, shadowColor, 7.5, false);

    // 2. Gradasi krem hangat (gaya felt/linen card)
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [barColorTop, barColorMiddle, barColorBottom],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(barRect);
    canvas.drawPath(outerPath, bgPaint);

    // 3. Aksen kedalaman ringan di dalam bar
    canvas.save();
    canvas.clipPath(outerPath);

    // Kilau lembut di area tepi kiri & kanan agar permukaan tidak flat
    final highlightArcPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.34)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.14, top - barHeight * 0.35),
      barHeight * 0.95,
      highlightArcPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.88, top + barHeight * 1.35),
      barHeight * 0.95,
      highlightArcPaint,
    );

    // Efek bayangan cekungan halus tepat di bawah tombol aktif
    final tintCenter = Offset(notchCenterX, top + barHeight * 0.36);
    final tintPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          notchTintColor.withValues(alpha: 0.085),
          notchTintColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: tintCenter, radius: 46));
    canvas.drawCircle(tintCenter, 46, tintPaint);

    // Bevel tipis terang di sisi atas untuk kesan tebal seperti bahan felt
    final innerRimPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.save();
    canvas.translate(0, 1.2);
    canvas.drawPath(outerPath, innerRimPaint);
    canvas.restore();

    canvas.restore();

    // 4. Garis tepi luar lembut agar tidak menyatu dengan background halaman
    final borderPaint = Paint()
      ..color = outerBorderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(outerPath, borderPaint);

    // 5. Garis jahitan putus-putus sejajar persis mengikuti lengkungan notch
    if (showDashedBorder) {
      final inset = stitchInset.clamp(2.0, 6.0);
      final stitchPath = _buildRoundedNotchPath(
        left: inset,
        right: size.width - inset,
        top: top + inset,
        bottom: bottom - inset,
        cr: math.max(2.0, cornerRadius - inset),
        r: rNotch + inset,
        s: math.max(2.0, shoulderRadius - inset),
        dy: restingCenterDy - inset,
      );

      final stitchPaint = Paint()
        ..color = stitchColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;

      _drawDashedPath(canvas, stitchPath, stitchPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingNotchBarPainter oldDelegate) {
    return oldDelegate.notchCenterX != notchCenterX ||
        oldDelegate.barHeight != barHeight ||
        oldDelegate.buttonRadius != buttonRadius ||
        oldDelegate.notchGap != notchGap ||
        oldDelegate.cornerRadius != cornerRadius ||
        oldDelegate.shoulderRadius != shoulderRadius ||
        oldDelegate.stitchInset != stitchInset ||
        oldDelegate.barColorTop != barColorTop ||
        oldDelegate.outerBorderColor != outerBorderColor ||
        oldDelegate.stitchColor != stitchColor ||
        oldDelegate.showDashedBorder != showDashedBorder ||
        oldDelegate.shadowColor != shadowColor;
  }
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;

  _DashedCirclePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()..addOval(rect.deflate(3.5));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    const dashLength = 3.5;
    const gapLength = 3.0;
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
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
