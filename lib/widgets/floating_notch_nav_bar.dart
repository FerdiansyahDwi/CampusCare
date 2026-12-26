import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// - [FloatingNotchVariant.deepTeal]  : Hijau sesuai header CampusCare (#134E4A)
/// - [FloatingNotchVariant.darkGray]  : Abu gelap netral (cool charcoal)
/// - [FloatingNotchVariant.lightGray] : Abu terang netral (cool mist)
enum FloatingNotchVariant { deepTeal, darkGray, lightGray }

class _NotchPalette {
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
  final double notchTintAlpha;
  final double highlightArcAlpha;
  final double innerRimAlpha;
  final Color buttonShadowColor;
  final Color barShadowColor;

  const _NotchPalette({
    required this.barColorTop,
    required this.barColorMiddle,
    required this.barColorBottom,
    required this.outerBorderColor,
    required this.stitchColor,
    required this.activeButtonTopColor,
    required this.activeButtonBottomColor,
    required this.activeIconColor,
    required this.inactiveIconColor,
    required this.activeLabelColor,
    required this.notchTintColor,
    required this.notchTintAlpha,
    required this.highlightArcAlpha,
    required this.innerRimAlpha,
    required this.buttonShadowColor,
    required this.barShadowColor,
  });

  factory _NotchPalette.fromVariant(FloatingNotchVariant variant) {
    switch (variant) {
      case FloatingNotchVariant.deepTeal:
        return const _NotchPalette(
          barColorTop: Color(0xFF175B56),
          barColorMiddle: Color(0xFF134E4A), // Sama persis dengan header
          barColorBottom: Color(0xFF0D3835),
          outerBorderColor: Color(0xFF0A2E2B),
          stitchColor: Color(0x5CCFE8E5),
          activeButtonTopColor: Color(0xFF229489),
          activeButtonBottomColor: Color(0xFF0F5B54),
          activeIconColor: Colors.white,
          inactiveIconColor: Color(0xFFB9D5D2),
          activeLabelColor: Color(0xFFF0FDFA),
          notchTintColor: Color(0xFF5EEAD4),
          notchTintAlpha: 0.14,
          highlightArcAlpha: 0.055,
          innerRimAlpha: 0.18,
          buttonShadowColor: Color(0x66072220),
          barShadowColor: Color(0x4D082422),
        );

      case FloatingNotchVariant.darkGray:
        return const _NotchPalette(
          barColorTop: Color(0xFF4A545B),
          barColorMiddle: Color(0xFF3A4349),
          barColorBottom: Color(0xFF2C3338),
          outerBorderColor: Color(0xFF22282C),
          stitchColor: Color(0x94C8D0D5),
          activeButtonTopColor: Color(0xFF23968B),
          activeButtonBottomColor: Color(0xFF0F5E57),
          activeIconColor: Colors.white,
          inactiveIconColor: Color(0xFFBAC4CA),
          activeLabelColor: Color(0xFFF1F5F7),
          notchTintColor: Color(0xFF2DD4BF),
          notchTintAlpha: 0.14,
          highlightArcAlpha: 0.055,
          innerRimAlpha: 0.14,
          buttonShadowColor: Color(0x5A0A2624),
          barShadowColor: Color(0x4711181C),
        );

      case FloatingNotchVariant.lightGray:
        return const _NotchPalette(
          barColorTop: Color(0xFFEDF0F2),
          barColorMiddle: Color(0xFFDFE5E9),
          barColorBottom: Color(0xFFD0D7DC),
          outerBorderColor: Color(0xFFB8C2C8),
          stitchColor: Color(0xC27B878F),
          activeButtonTopColor: Color(0xFF1E847B),
          activeButtonBottomColor: Color(0xFF0E4A45),
          activeIconColor: Colors.white,
          inactiveIconColor: Color(0xFF5A646B),
          activeLabelColor: Color(0xFF134E4A),
          notchTintColor: Color(0xFF134E4A),
          notchTintAlpha: 0.075,
          highlightArcAlpha: 0.36,
          innerRimAlpha: 0.68,
          buttonShadowColor: Color(0x520E4A45),
          barShadowColor: Color(0x361C262B),
        );
    }
  }
}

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
  final FloatingNotchVariant variant;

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
    this.variant = FloatingNotchVariant.deepTeal,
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

  static const double _restingCenterDy = 0.0;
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
    final palette = _NotchPalette.fromVariant(widget.variant);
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
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _FloatingNotchBarPainter(
                              variant: widget.variant,
                              palette: palette,
                              notchCenterX: notchCenterX,
                              topOffset: _topOffset,
                              barHeight: widget.barHeight,
                              buttonRadius: buttonRadius,
                              notchGap: widget.notchGap,
                              restingCenterDy: _restingCenterDy,
                              shoulderRadius: widget.shoulderRadius,
                              cornerRadius: widget.cornerRadius,
                              stitchInset: widget.stitchInset,
                              showDashedBorder: widget.showDashedBorder,
                            ),
                          ),
                        ),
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
                                      Center(
                                        child: Opacity(
                                          opacity: inactiveOpacity,
                                          child: Transform.scale(
                                            scale: inactiveScale,
                                            child: Icon(
                                              item.icon,
                                              size: 21,
                                              color: palette.inactiveIconColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Positioned(
                                          top:
                                              (_restingCenterDy +
                                                      buttonRadius +
                                                      widget.notchGap +
                                                      widget.stitchInset)
                                                  .clamp(
                                                    0.0,
                                                    widget.barHeight -
                                                        widget.stitchInset,
                                                  ),
                                          bottom: widget.stitchInset + 1.0,
                                          left: 2,
                                          right: 2,
                                          child: Center(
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 8.8,
                                                    height: 1.0,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.55,
                                                    color: palette
                                                        .activeLabelColor,
                                                  ),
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
                                      palette.activeButtonTopColor,
                                      palette.activeButtonBottomColor,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: palette.buttonShadowColor,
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
                                            alpha: 0.55,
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
                                          color: palette.activeIconColor,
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
  final FloatingNotchVariant variant;
  final _NotchPalette palette;
  final double notchCenterX;
  final double topOffset;
  final double barHeight;
  final double buttonRadius;
  final double notchGap;
  final double restingCenterDy;
  final double shoulderRadius;
  final double cornerRadius;
  final double stitchInset;
  final bool showDashedBorder;

  _FloatingNotchBarPainter({
    required this.variant,
    required this.palette,
    required this.notchCenterX,
    required this.topOffset,
    required this.barHeight,
    required this.buttonRadius,
    required this.notchGap,
    required this.restingCenterDy,
    required this.shoulderRadius,
    required this.cornerRadius,
    required this.stitchInset,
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

    canvas.drawShadow(outerPath, palette.barShadowColor, 7.5, false);

    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          palette.barColorTop,
          palette.barColorMiddle,
          palette.barColorBottom,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(barRect);
    canvas.drawPath(outerPath, bgPaint);

    canvas.save();
    canvas.clipPath(outerPath);

    final highlightArcPaint = Paint()
      ..color = Colors.white.withValues(alpha: palette.highlightArcAlpha)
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

    final tintCenter = Offset(notchCenterX, top + barHeight * 0.36);
    final tintPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          palette.notchTintColor.withValues(alpha: palette.notchTintAlpha),
          palette.notchTintColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: tintCenter, radius: 46));
    canvas.drawCircle(tintCenter, 46, tintPaint);

    final innerRimPaint = Paint()
      ..color = Colors.white.withValues(alpha: palette.innerRimAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.save();
    canvas.translate(0, 1.2);
    canvas.drawPath(outerPath, innerRimPaint);
    canvas.restore();

    canvas.restore();

    final borderPaint = Paint()
      ..color = palette.outerBorderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(outerPath, borderPaint);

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
        ..color = palette.stitchColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;

      _drawDashedPath(canvas, stitchPath, stitchPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingNotchBarPainter oldDelegate) {
    return oldDelegate.variant != variant ||
        oldDelegate.notchCenterX != notchCenterX ||
        oldDelegate.barHeight != barHeight ||
        oldDelegate.buttonRadius != buttonRadius ||
        oldDelegate.notchGap != notchGap ||
        oldDelegate.cornerRadius != cornerRadius ||
        oldDelegate.shoulderRadius != shoulderRadius ||
        oldDelegate.stitchInset != stitchInset ||
        oldDelegate.showDashedBorder != showDashedBorder;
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
