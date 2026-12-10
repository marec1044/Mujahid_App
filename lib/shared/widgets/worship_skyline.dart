import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:mujahid/shared/theme/worship_palette.dart';

class WorshipSkyline extends StatelessWidget {
  const WorshipSkyline({super.key, this.height = 82, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _SkylinePainter(baseColor: color ?? palette.goldSoft),
      ),
    );
  }
}

/// Mosque skyline silhouette traced from the adhkar reference art: a low
/// podium carrying prayer halls with pointed domes, two lantern-topped
/// minarets and two slender spires.
class _SkylinePainter extends CustomPainter {
  const _SkylinePainter({required this.baseColor});

  /// The reference silhouette is 343 units wide by 57 units tall.
  static const double _aspectRatio = 57 / 343;

  /// Height of the continuous podium, as a fraction of the silhouette height.
  static const double _podiumTop = 13 / 57;

  final Color baseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final drawHeight = math.min(size.height, size.width * _aspectRatio);
    final baseY = size.height;

    double x(double fraction) => size.width * fraction;

    // Fractions are measured from the podium bottom (0) to the tallest point (1).
    double y(double fraction) => baseY - drawHeight * fraction;

    final path = Path()
      ..addRect(Rect.fromLTRB(0, y(_podiumTop), size.width, baseY));

    void block(double left, double right, double top) {
      path.addRect(Rect.fromLTRB(x(left), y(top), x(right), y(_podiumTop)));
    }

    void dome(double left, double right, double apex) {
      final center = (left + right) / 2;
      final halfWidth = center - left;
      final bodyHeight = apex - _podiumTop;

      path.moveTo(x(left), y(_podiumTop));
      path.cubicTo(
        x(left),
        y(_podiumTop + bodyHeight * 0.70),
        x(center - halfWidth * 0.20),
        y(apex - bodyHeight * 0.45),
        x(center),
        y(apex),
      );
      path.cubicTo(
        x(center + halfWidth * 0.20),
        y(apex - bodyHeight * 0.45),
        x(right),
        y(_podiumTop + bodyHeight * 0.70),
        x(right),
        y(_podiumTop),
      );
      path.close();
    }

    /// Slender tower ending in a small pointed crown.
    void spire(double left, double right, double shoulder, double apex) {
      final center = (left + right) / 2;
      path.addRect(
        Rect.fromLTRB(x(left), y(shoulder), x(right), y(_podiumTop)),
      );
      path
        ..moveTo(x(left), y(shoulder))
        ..lineTo(x(center), y(apex))
        ..lineTo(x(right), y(shoulder))
        ..close();
    }

    /// Minaret with a narrower lantern block at its top.
    void lantern(
      double left,
      double right,
      double capLeft,
      double capRight,
      double shoulder,
      double capTop,
    ) {
      path.addRect(
        Rect.fromLTRB(x(left), y(shoulder), x(right), y(_podiumTop)),
      );
      path.addRect(
        Rect.fromLTRB(x(capLeft), y(capTop), x(capRight), y(shoulder)),
      );
    }

    // Left to right, mirroring the reference art.
    block(0.038, 0.061, 0.386);
    spire(0.096, 0.125, 0.660, 0.719);
    dome(0.157, 0.190, 0.421);
    dome(0.230, 0.341, 0.825);
    lantern(0.373, 0.402, 0.382, 0.399, 0.842, 1.000);
    dome(0.440, 0.551, 0.702);
    spire(0.580, 0.612, 0.620, 0.684);
    dome(0.650, 0.749, 0.754);
    lantern(0.784, 0.825, 0.802, 0.813, 0.842, 0.965);
    dome(0.854, 0.924, 0.491);
    block(0.956, 1.000, 0.316);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = baseColor.withValues(alpha: 0.70),
    );
  }

  @override
  bool shouldRepaint(covariant _SkylinePainter oldDelegate) =>
      oldDelegate.baseColor != baseColor;
}
