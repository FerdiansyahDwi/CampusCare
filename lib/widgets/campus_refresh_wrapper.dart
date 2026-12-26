import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import 'campus_care_loader.dart';

class CampusRefreshWrapper extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final double topOffset;
  final double indicatorSize;
  final String logoAsset;

  const CampusRefreshWrapper({
    super.key,
    required this.child,
    required this.onRefresh,
    this.topOffset = 10,
    this.indicatorSize = 46,
    this.logoAsset = CampusCareLoader.defaultLogoAsset,
  });

  @override
  State<CampusRefreshWrapper> createState() => _CampusRefreshWrapperState();
}

class _CampusRefreshWrapperState extends State<CampusRefreshWrapper>
    with TickerProviderStateMixin {
  static const double _triggerDistance = 68.0;
  static const double _maxPull = 108.0;
  static const double _restingDistance = 58.0;

  double _dragOffset = 0.0;
  bool _isRefreshing = false;

  late final AnimationController _spinController;
  late final AnimationController _settleController;
  double _settleStart = 0.0;
  double _settleTarget = 0.0;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _settleController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 240),
        )..addListener(() {
          final t = Curves.easeOutCubic.transform(_settleController.value);
          setState(() {
            _dragOffset = _settleStart + (_settleTarget - _settleStart) * t;
          });
        });
  }

  @override
  void dispose() {
    _spinController.dispose();
    _settleController.dispose();
    super.dispose();
  }

  void _animateOffsetTo(double target) {
    _settleStart = _dragOffset;
    _settleTarget = target;
    _settleController.forward(from: 0.0);
  }

  Future<void> _triggerRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    _animateOffsetTo(_restingDistance);
    _spinController.repeat();

    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        _spinController.stop();
        _spinController.reset();
        setState(() => _isRefreshing = false);
        _animateOffsetTo(0.0);
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        _isRefreshing) {
      return false;
    }

    if (notification is OverscrollNotification) {
      if (notification.dragDetails != null &&
          notification.overscroll < 0 &&
          notification.metrics.pixels <=
              notification.metrics.minScrollExtent + 0.5) {
        if (_settleController.isAnimating) {
          _settleController.stop();
        }
        setState(() {
          _dragOffset = (_dragOffset - notification.overscroll * 0.55).clamp(
            0.0,
            _maxPull,
          );
        });
      }
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null && _dragOffset > 0) {
        final delta = notification.scrollDelta ?? 0.0;
        if (delta > 0) {
          setState(() {
            _dragOffset = (_dragOffset - delta).clamp(0.0, _maxPull);
          });
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (_dragOffset >= _triggerDistance) {
        _triggerRefresh();
      } else if (_dragOffset > 0) {
        _animateOffsetTo(0.0);
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final showIndicator = _isRefreshing || _dragOffset > 0.5;
    final progress = (_dragOffset / _triggerDistance).clamp(0.0, 1.0);
    final pullVisual =
        math.min(_dragOffset, _restingDistance) +
        math.max(0.0, _dragOffset - _restingDistance) * 0.45;
    final outerSize = widget.indicatorSize + 8;
    final top = widget.topOffset + pullVisual - outerSize;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: widget.child,
        ),
        if (showIndicator)
          Positioned(
            top: top,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: _isRefreshing ? 1.0 : progress,
                  child: Transform.scale(
                    scale: _isRefreshing ? 1.0 : (0.78 + 0.22 * progress),
                    child: Container(
                      width: outerSize,
                      height: outerSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primaryTeal.withValues(
                              alpha: 0.18,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: AnimatedBuilder(
                        animation: _spinController,
                        builder: (context, child) {
                          final sweepAngle = _isRefreshing
                              ? math.pi * 0.72
                              : (math.pi * 1.85 * progress);
                          final rotation = _isRefreshing
                              ? _spinController.value * 2 * math.pi
                              : (progress * math.pi * 0.5);

                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(2.5),
                                child: Transform.rotate(
                                  angle: rotation,
                                  child: CustomPaint(
                                    size: Size(
                                      widget.indicatorSize,
                                      widget.indicatorSize,
                                    ),
                                    painter: CampusCareArcPainter(
                                      sweepAngle: sweepAngle,
                                      trackColor: AppColors.primaryTeal
                                          .withValues(alpha: 0.12),
                                      arcColor: AppColors.primaryTeal,
                                      strokeWidth: 2.8,
                                    ),
                                  ),
                                ),
                              ),
                              child!,
                            ],
                          );
                        },
                        child: CampusCareLogoBadge(
                          size: widget.indicatorSize - 8,
                          logoAsset: widget.logoAsset,
                        ),
                      ),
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

class CampusScrollBehavior extends MaterialScrollBehavior {
  const CampusScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
