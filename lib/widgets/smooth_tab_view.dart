import 'package:flutter/material.dart';

class SmoothTabView extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;
  final Color backgroundColor;

  const SmoothTabView({
    super.key,
    required this.currentIndex,
    required this.children,
    this.backgroundColor = const Color(0xFFF6F8F8),
  });

  @override
  State<SmoothTabView> createState() => _SmoothTabViewState();
}

class _SmoothTabViewState extends State<SmoothTabView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;

  late int _activeIndex;
  int? _exitingIndex;
  late Animation<Offset> _enterOffset;
  late Animation<Offset> _exitOffset;

  @override
  void initState() {
    super.initState();
    _activeIndex = widget.currentIndex.clamp(0, widget.children.length - 1);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 415),
      value: 1.0,
    );

    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );

    _enterOffset = const AlwaysStoppedAnimation(Offset.zero);
    _exitOffset = const AlwaysStoppedAnimation(Offset.zero);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          mounted &&
          _exitingIndex != null) {
        setState(() {
          _exitingIndex = null;
          _enterOffset = const AlwaysStoppedAnimation(Offset.zero);
          _exitOffset = const AlwaysStoppedAnimation(Offset.zero);
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant SmoothTabView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final targetIndex = widget.currentIndex.clamp(
      0,
      widget.children.length - 1,
    );
    if (targetIndex != _activeIndex) {
      final previous = _activeIndex;
      _exitingIndex = previous;
      _activeIndex = targetIndex;

      final direction = targetIndex > previous ? 1.0 : -1.0;
      final distance = (targetIndex - previous).abs();
      // Sinkron persis dengan durasi lompatan FloatingNotchNavBar
      final durationMs = (380 + (distance * 35)).clamp(380, 485);
      _controller.duration = Duration(milliseconds: durationMs);

      _enterOffset = Tween<Offset>(
        begin: Offset(direction, 0.0),
        end: Offset.zero,
      ).animate(_curved);

      // Efek paralaks lembut pada halaman yang ditinggalkan
      _exitOffset = Tween<Offset>(
        begin: Offset.zero,
        end: Offset(-direction * 0.22, 0.0),
      ).animate(_curved);

      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Susun urutan gambar agar halaman baru selalu berada di atas halaman lama
    final List<int> paintOrder = [
      for (int i = 0; i < widget.children.length; i++)
        if (i != _activeIndex && i != _exitingIndex) i,
      if (_exitingIndex != null && _exitingIndex != _activeIndex)
        _exitingIndex!,
      _activeIndex,
    ];

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: paintOrder.map((i) {
          final isEntering = i == _activeIndex;
          final isExiting = i == _exitingIndex;
          final isVisible = isEntering || isExiting;

          final Animation<Offset> position = isEntering
              ? _enterOffset
              : isExiting
              ? _exitOffset
              : const AlwaysStoppedAnimation(Offset.zero);

          return KeyedSubtree(
            key: ValueKey<int>(i),
            child: Offstage(
              offstage: !isVisible,
              child: TickerMode(
                enabled: isVisible,
                child: IgnorePointer(
                  ignoring: !isEntering,
                  child: SlideTransition(
                    position: position,
                    child: RepaintBoundary(
                      child: ColoredBox(
                        color: widget.backgroundColor,
                        child: widget.children[i],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
