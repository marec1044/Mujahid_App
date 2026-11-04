import 'dart:math';

import 'package:flutter/material.dart';

/// Google "G" logo drawn with a [CustomPainter] so no extra dependency or
/// asset is needed. Geometry is based on the official 24x24 Google logo:
/// a colored ring (red top, yellow left, green bottom, blue right) plus the
/// blue horizontal bar that closes the "G".
class GoogleGIcon extends StatelessWidget {
  const GoogleGIcon({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _GoogleGPainter(),
      child: const SizedBox.square(dimension: 0),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  static const Offset _center = Offset(12, 12);
  static const double _ringRadius = 9.55;
  static const double _strokeWidth = 4.9;

  void _arc(Canvas canvas, double startDeg, double sweepDeg, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.butt;
    final rect = Rect.fromCircle(center: _center, radius: _ringRadius);
    canvas.drawArc(
      rect,
      startDeg * pi / 180,
      sweepDeg * pi / 180,
      false,
      paint,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);

    // Yellow — left side.
    _arc(canvas, 153.4, 53.2, const Color(0xFFFBBC05));
    // Green — bottom.
    _arc(canvas, 48.8, 104.6, const Color(0xFF34A853));
    // Blue — right side + horizontal bar.
    final blue = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(const Rect.fromLTWH(12, 10, 11.4, 4.51), blue);
    _arc(canvas, -10, 58.8, const Color(0xFF4285F4));
    // Red — top (the mouth of the "G" stays open at the upper right).
    _arc(canvas, -153.4, 65.5, const Color(0xFFEA4335));
  }

  @override
  bool shouldRepaint(covariant _GoogleGPainter oldDelegate) => false;
}
