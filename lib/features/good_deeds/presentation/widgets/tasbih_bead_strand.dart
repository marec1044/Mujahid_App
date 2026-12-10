import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/utils/arabic_digits.dart';

/// A curved misbaha strand. Counted beads are tinted, the next bead glows
/// gold, and the string slides to keep the active bead over the centre of
/// the arc on every tap.
class TasbihBeadStrand extends StatefulWidget {
  const TasbihBeadStrand({
    super.key,
    required this.count,
    required this.target,
    this.onTap,
    this.enabled = true,
  });

  final int count;
  final int target;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  State<TasbihBeadStrand> createState() => _TasbihBeadStrandState();
}

class _TasbihBeadStrandState extends State<TasbihBeadStrand>
    with SingleTickerProviderStateMixin {
  static const _beadSize = 18.0;
  static const _extent = 26.0;
  static const _strandHeight = 118.0;
  static const _threadTop = 56.0;
  static const _arcDepth = 18.0;
  static const _slotHeight = _beadSize + _arcDepth * 2 + 40;

  final ScrollController _scrollController = ScrollController();
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerOnActive(false));
  }

  @override
  void didUpdateWidget(covariant TasbihBeadStrand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.count != widget.count) {
      if (widget.count > oldWidget.count) {
        _pulseController.forward(from: 0);
      }
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _centerOnActive(true),
      );
    } else if (oldWidget.target != widget.target) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _centerOnActive(false),
      );
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  bool get _isUnlimited => widget.target <= 0;

  int get _activeIndex {
    if (_isUnlimited) return widget.count;
    return widget.count >= widget.target ? widget.target - 1 : widget.count;
  }

  int get _beadCount {
    if (!_isUnlimited) return widget.target;
    return math.max(widget.count + 21, 33);
  }

  void _handleScroll() {
    if (mounted) setState(() {});
  }

  void _centerOnActive(bool animate) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final target = (_activeIndex * _extent).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if (!animate) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// Vertical distance from the edge of the arc to a bead whose centre sits
  /// [dx] pixels away from the middle of the strand.
  double _arcOffset(double dx, double halfWidth) {
    if (halfWidth <= 0) return _arcDepth;
    final normalised = (dx / halfWidth).clamp(-1.0, 1.0);
    return _arcDepth * (1 - normalised * normalised);
  }

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final halfWidth = width / 2;
        final edgePadding = (width - _extent) / 2;
        final scrollOffset = _scrollController.hasClients
            ? _scrollController.offset
            : 0.0;
        final threadMidpoint = _threadTop + _arcDepth;

        return Semantics(
          button: widget.onTap != null,
          label: 'خيط السبحة',
          value: _isUnlimited
              ? '${widget.count} تسبيحة'
              : '${widget.count} من ${widget.target}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.enabled ? widget.onTap : null,
            child: SizedBox(
              height: _strandHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ThreadPainter(
                          top: _threadTop,
                          depth: _arcDepth,
                          color: palette.strongBorder.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: _threadTop - _slotHeight / 2,
                    left: 0,
                    right: 0,
                    height: _slotHeight,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: ShaderMask(
                        shaderCallback: (rect) => const LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.black,
                            Colors.black,
                            Colors.transparent,
                          ],
                          stops: [0, 0.08, 0.92, 1],
                        ).createShader(rect),
                        blendMode: BlendMode.dstIn,
                        child: ListView.builder(
                          controller: _scrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            horizontal: edgePadding,
                          ),
                          itemExtent: _extent,
                          itemCount: _beadCount,
                          itemBuilder: (context, index) {
                            final contentCentre =
                                edgePadding + index * _extent + _extent / 2;
                            final dx = contentCentre - scrollOffset - width / 2;
                            final dy = _arcOffset(dx, halfWidth);
                            return Transform.translate(
                              offset: Offset(0, dy),
                              child: Center(
                                child: _Bead(
                                  counted: index < widget.count,
                                  active:
                                      index == _activeIndex && widget.enabled,
                                  palette: palette,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: threadMidpoint + 12,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Transform.rotate(
                          angle: math.pi / 4,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: palette.gold,
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: threadMidpoint - 46,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          final t = Curves.easeOut.transform(
                            _pulseController.value,
                          );
                          return Opacity(
                            opacity: _pulseController.isAnimating ? 1 - t : 0,
                            child: Transform.translate(
                              offset: Offset(0, -14 * t),
                              child: Text(
                                '+${arabicDigits(1)}',
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: palette.gold,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ThreadPainter extends CustomPainter {
  const _ThreadPainter({
    required this.top,
    required this.depth,
    required this.color,
  });

  final double top;
  final double depth;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color;
    final path = Path()
      ..moveTo(0, top)
      ..quadraticBezierTo(size.width / 2, top + depth * 2, size.width, top);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ThreadPainter oldDelegate) =>
      oldDelegate.top != top ||
      oldDelegate.depth != depth ||
      oldDelegate.color != color;
}

class _Bead extends StatelessWidget {
  const _Bead({
    required this.counted,
    required this.active,
    required this.palette,
  });

  final bool counted;
  final bool active;
  final WorshipPalette palette;

  @override
  Widget build(BuildContext context) {
    final size = active ? 22.0 : 16.0;
    final fill = counted ? palette.button : palette.goldSoft;
    final highlight = counted
        ? Colors.white.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.55);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? palette.gold : null,
        border: Border.all(
          color: active || counted
              ? palette.gold.withValues(alpha: active ? 0.9 : 0.25)
              : palette.strongBorder.withValues(alpha: 0.55),
          width: 1,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: palette.gold.withValues(alpha: 0.55),
                  blurRadius: 14,
                  spreadRadius: 3,
                ),
              ]
            : null,
        gradient: active
            ? null
            : RadialGradient(
                center: const Alignment(-0.35, -0.4),
                radius: 0.9,
                colors: [highlight, fill],
              ),
      ),
      foregroundDecoration: active
          ? BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.4),
                radius: 0.9,
                colors: [
                  Colors.white.withValues(alpha: 0.45),
                  Colors.transparent,
                ],
              ),
            )
          : null,
    );
  }
}
