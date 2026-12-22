import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:mujahid/shared/theme/worship_palette.dart';
import 'package:mujahid/shared/utils/arabic_digits.dart';

/// The circular tap counter: gold progress arc, current repeat in the middle
/// and a subtle press animation.
class TasbihProgressRing extends StatefulWidget {
  const TasbihProgressRing({
    super.key,
    required this.count,
    required this.target,
    required this.onTap,
    this.size = 200,
    this.completed = false,
    this.enabled = true,
  });

  final int count;
  final int target;
  final VoidCallback onTap;
  final double size;
  final bool completed;
  final bool enabled;

  @override
  State<TasbihProgressRing> createState() => _TasbihProgressRingState();
}

class _TasbihProgressRingState extends State<TasbihProgressRing> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final unlimited = widget.target <= 0;
    final progress = unlimited
        ? 0.0
        : (widget.count / widget.target).clamp(0.0, 1.0);

    return Semantics(
      button: true,
      label: 'عداد التكرار',
      value: unlimited
          ? '${widget.count} تسبيحة'
          : '${widget.count} من ${widget.target}',
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => CustomPaint(
                painter: _RingPainter(
                  progress: value,
                  track: palette.track,
                  gold: palette.gold,
                  goldSoft: palette.goldSoft,
                  glowStrength: widget.completed ? 0.45 : 0.22,
                ),
                child: child,
              ),
              child: Center(
                child: Container(
                  width: widget.size - 30,
                  height: widget.size - 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.card,
                    border: Border.all(
                      color: palette.border.withValues(alpha: 0.9),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.shadow,
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.completed)
                        Icon(Icons.check_rounded, size: 54, color: palette.gold)
                      else
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(
                                scale: Tween(begin: 0.85, end: 1.0).animate(
                                  CurvedAnimation(
                                    parent: animation,
                                    curve: Curves.easeOut,
                                  ),
                                ),
                                child: FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                              ),
                          child: Text(
                            arabicDigits(widget.count),
                            key: ValueKey(widget.count),
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 52,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: palette.heading,
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        unlimited
                            ? 'بلا حدود'
                            : 'من ${arabicDigits(widget.target)}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.completed
                            ? 'تمّت التسبيحة'
                            : (widget.enabled ? 'اضغط للعد' : '...'),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5,
                          color: palette.muted.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.gold,
    required this.goldSoft,
    required this.glowStrength,
  });

  final double progress;
  final Color track;
  final Color gold;
  final Color goldSoft;
  final double glowStrength;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - 14) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = gold.withValues(alpha: glowStrength)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      glowPaint,
    );

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [goldSoft, gold, goldSoft],
        stops: const [0, 0.55, 1],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.gold != gold ||
      oldDelegate.goldSoft != goldSoft ||
      oldDelegate.glowStrength != glowStrength;
}
