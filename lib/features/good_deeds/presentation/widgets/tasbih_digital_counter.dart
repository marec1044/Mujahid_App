import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A digital misbaha that reproduces the reference handheld device: a warm
/// brown body with a light tan rim, a cream six-digit LCD and one large cream
/// press button. The silhouette, rim width and part placement are traced from
/// the reference at a constant scale.
class TasbihDigitalCounter extends StatelessWidget {
  const TasbihDigitalCounter({
    super.key,
    required this.count,
    required this.onTap,
    this.enabled = true,
  });

  final int count;
  final VoidCallback onTap;
  final bool enabled;

  static const _rim = Color(0xFFCEA996);
  static const _body = Color(0xFF3D2219);
  static const _lcd = Color(0xFFEDE8E2);
  static const _ghostDigit = Color(0xFFE2DDD7);
  static const _activeDigit = Color(0xFF342017);
  static const _button = Color(0xFFECE3DE);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(constraints.maxWidth, 330.0);
          final height = width * _aspect;

          return SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: const _DevicePainter()),
                ),
                Positioned(
                  left: width * _lcdLeft,
                  top: height * _lcdTop,
                  width: width * _lcdWidth,
                  height: height * _lcdHeight,
                  child: _LcdPanel(value: count),
                ),
                Positioned(
                  left: width * _buttonCenterX - width * _buttonDiameter / 2,
                  top: height * _buttonCenterY - width * _buttonDiameter / 2,
                  width: width * _buttonDiameter,
                  height: width * _buttonDiameter,
                  child: _PressButton(enabled: enabled, onTap: onTap),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Device bounding box, in the reference's pixel space it is 826 x 1061.
const double _aspect = 1061 / 826;

// Part placement normalized to the device bounding box.
const double _lcdLeft = (205 - 36) / 826;
const double _lcdTop = (482 - 285) / 1061;
const double _lcdWidth = (693 - 205) / 826;
const double _lcdHeight = (677 - 482) / 1061;

const double _buttonCenterX = (448.5 - 36) / 826;
const double _buttonCenterY = (1035 - 285) / 1061;
const double _buttonDiameter = (623 - 274) / 826;

/// Outer silhouette traced from the reference image, normalized to the device
/// bounding box and sampled at a constant arc length.
const List<Offset> _outerPoints = [
  Offset(0.50000, 0.00000),
  Offset(0.54814, 0.00049),
  Offset(0.59620, 0.00150),
  Offset(0.64354, 0.00804),
  Offset(0.69083, 0.01507),
  Offset(0.73728, 0.02489),
  Offset(0.78242, 0.03787),
  Offset(0.82555, 0.05450),
  Offset(0.86587, 0.07492),
  Offset(0.90160, 0.09996),
  Offset(0.93140, 0.12932),
  Offset(0.95442, 0.16215),
  Offset(0.97154, 0.19711),
  Offset(0.98285, 0.23349),
  Offset(0.99097, 0.27038),
  Offset(0.99642, 0.30759),
  Offset(0.99879, 0.34497),
  Offset(1.00000, 0.38240),
  Offset(0.99699, 0.41976),
  Offset(0.99115, 0.45693),
  Offset(0.98229, 0.49372),
  Offset(0.97135, 0.53017),
  Offset(0.95791, 0.56611),
  Offset(0.94301, 0.60171),
  Offset(0.92629, 0.63682),
  Offset(0.91532, 0.67319),
  Offset(0.91162, 0.71051),
  Offset(0.90860, 0.74786),
  Offset(0.90186, 0.78491),
  Offset(0.88865, 0.82086),
  Offset(0.86858, 0.85485),
  Offset(0.84191, 0.88599),
  Offset(0.80945, 0.91362),
  Offset(0.77232, 0.93745),
  Offset(0.73131, 0.95703),
  Offset(0.68761, 0.97272),
  Offset(0.64211, 0.98494),
  Offset(0.59530, 0.99363),
  Offset(0.54814, 1.00017),
  Offset(0.50000, 1.00094),
  Offset(0.45186, 1.00017),
  Offset(0.40470, 0.99363),
  Offset(0.35789, 0.98494),
  Offset(0.31239, 0.97272),
  Offset(0.26869, 0.95703),
  Offset(0.22768, 0.93745),
  Offset(0.19055, 0.91362),
  Offset(0.15809, 0.88599),
  Offset(0.13142, 0.85485),
  Offset(0.11135, 0.82086),
  Offset(0.09814, 0.78491),
  Offset(0.09140, 0.74786),
  Offset(0.08838, 0.71051),
  Offset(0.08468, 0.67319),
  Offset(0.07371, 0.63682),
  Offset(0.05699, 0.60171),
  Offset(0.04209, 0.56611),
  Offset(0.02865, 0.53017),
  Offset(0.01771, 0.49372),
  Offset(0.00885, 0.45693),
  Offset(0.00301, 0.41976),
  Offset(0.00000, 0.38240),
  Offset(0.00121, 0.34497),
  Offset(0.00358, 0.30759),
  Offset(0.00903, 0.27038),
  Offset(0.01715, 0.23349),
  Offset(0.02846, 0.19711),
  Offset(0.04558, 0.16215),
  Offset(0.06860, 0.12932),
  Offset(0.09840, 0.09996),
  Offset(0.13413, 0.07492),
  Offset(0.17445, 0.05450),
  Offset(0.21758, 0.03787),
  Offset(0.26272, 0.02489),
  Offset(0.30917, 0.01507),
  Offset(0.35646, 0.00804),
  Offset(0.40380, 0.00150),
  Offset(0.45186, 0.00049),
];

/// Inner edge of the rim, obtained by offsetting the outer silhouette inward
/// by the reference rim width (33 px in the reference image).
const List<Offset> _innerPoints = [
  Offset(0.50000, 0.03110),
  Offset(0.54734, 0.03158),
  Offset(0.59216, 0.03244),
  Offset(0.63631, 0.03863),
  Offset(0.68184, 0.04538),
  Offset(0.72511, 0.05452),
  Offset(0.76662, 0.06643),
  Offset(0.80576, 0.08151),
  Offset(0.84153, 0.09959),
  Offset(0.87246, 0.12124),
  Offset(0.89808, 0.14648),
  Offset(0.91814, 0.17517),
  Offset(0.93338, 0.20632),
  Offset(0.94372, 0.23978),
  Offset(0.95142, 0.27477),
  Offset(0.95660, 0.31012),
  Offset(0.95887, 0.34613),
  Offset(0.96006, 0.38182),
  Offset(0.95721, 0.41689),
  Offset(0.95167, 0.45217),
  Offset(0.94319, 0.48731),
  Offset(0.93270, 0.52228),
  Offset(0.91973, 0.55695),
  Offset(0.90528, 0.59148),
  Offset(0.88804, 0.62784),
  Offset(0.87584, 0.66843),
  Offset(0.87177, 0.70834),
  Offset(0.86885, 0.74470),
  Offset(0.86278, 0.77844),
  Offset(0.85118, 0.81006),
  Offset(0.83370, 0.83968),
  Offset(0.81046, 0.86681),
  Offset(0.78193, 0.89107),
  Offset(0.74912, 0.91213),
  Offset(0.71246, 0.92960),
  Offset(0.67271, 0.94386),
  Offset(0.63096, 0.95507),
  Offset(0.58715, 0.96318),
  Offset(0.54422, 0.96922),
  Offset(0.50000, 0.96984),
  Offset(0.45578, 0.96922),
  Offset(0.41285, 0.96318),
  Offset(0.36904, 0.95507),
  Offset(0.32729, 0.94386),
  Offset(0.28754, 0.92960),
  Offset(0.25088, 0.91213),
  Offset(0.21807, 0.89107),
  Offset(0.18954, 0.86681),
  Offset(0.16630, 0.83968),
  Offset(0.14882, 0.81006),
  Offset(0.13722, 0.77844),
  Offset(0.13115, 0.74470),
  Offset(0.12823, 0.70834),
  Offset(0.12416, 0.66843),
  Offset(0.11196, 0.62784),
  Offset(0.09472, 0.59148),
  Offset(0.08027, 0.55695),
  Offset(0.06730, 0.52228),
  Offset(0.05681, 0.48731),
  Offset(0.04833, 0.45217),
  Offset(0.04279, 0.41689),
  Offset(0.03994, 0.38182),
  Offset(0.04113, 0.34613),
  Offset(0.04340, 0.31012),
  Offset(0.04858, 0.27477),
  Offset(0.05628, 0.23978),
  Offset(0.06662, 0.20632),
  Offset(0.08186, 0.17517),
  Offset(0.10192, 0.14648),
  Offset(0.12754, 0.12124),
  Offset(0.15847, 0.09959),
  Offset(0.19424, 0.08151),
  Offset(0.23338, 0.06643),
  Offset(0.27489, 0.05452),
  Offset(0.31816, 0.04538),
  Offset(0.36369, 0.03863),
  Offset(0.40784, 0.03244),
  Offset(0.45266, 0.03158),
];

class _DevicePainter extends CustomPainter {
  const _DevicePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rim = _closedSmoothPath(_outerPoints, size);
    final body = _closedSmoothPath(_innerPoints, size);

    canvas.drawPath(rim, Paint()..color = TasbihDigitalCounter._rim);
    canvas.drawPath(body, Paint()..color = TasbihDigitalCounter._body);
  }

  @override
  bool shouldRepaint(covariant _DevicePainter oldDelegate) => false;
}

/// Builds a closed Catmull-Rom spline through [points], scaled to [size].
Path _closedSmoothPath(List<Offset> points, Size size) {
  final scaled = [
    for (final point in points)
      Offset(point.dx * size.width, point.dy * size.height),
  ];

  final path = Path()..moveTo(scaled.first.dx, scaled.first.dy);
  final n = scaled.length;

  for (var i = 0; i < n; i++) {
    final p0 = scaled[(i - 1 + n) % n];
    final p1 = scaled[i];
    final p2 = scaled[(i + 1) % n];
    final p3 = scaled[(i + 2) % n];

    final c1 = p1 + (p2 - p0) / 6;
    final c2 = p2 - (p3 - p1) / 6;

    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }

  path.close();
  return path;
}

class _LcdPanel extends StatelessWidget {
  const _LcdPanel({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: width * 0.0645,
            vertical: height * 0.133,
          ),
          decoration: BoxDecoration(
            color: TasbihDigitalCounter._lcd,
            borderRadius: BorderRadius.circular(height * 0.135),
          ),
          child: _SevenSegmentNumber(value: value),
        );
      },
    );
  }
}

class _SevenSegmentNumber extends StatelessWidget {
  const _SevenSegmentNumber({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final text = value.clamp(0, 999999).toString().padLeft(6, '0');

    return SizedBox.expand(
      child: CustomPaint(painter: _SevenSegmentPainter(text: text)),
    );
  }
}

class _SevenSegmentPainter extends CustomPainter {
  const _SevenSegmentPainter({required this.text});

  final String text;

  static const _activeSegments = <int, Set<int>>{
    0: {0, 1, 2, 3, 4, 5},
    1: {1, 2},
    2: {0, 1, 6, 4, 3},
    3: {0, 1, 6, 2, 3},
    4: {5, 6, 1, 2},
    5: {0, 5, 6, 2, 3},
    6: {0, 5, 6, 4, 2, 3},
    7: {0, 1, 2},
    8: {0, 1, 2, 3, 4, 5, 6},
    9: {0, 1, 2, 3, 5, 6},
  };

  @override
  void paint(Canvas canvas, Size size) {
    var leadingZeros = 0;
    while (leadingZeros < text.length && text[leadingZeros] == '0') {
      leadingZeros++;
    }
    // Keep at least three digits lit, like the reference display.
    final activeDigits = math.max(3, text.length - leadingZeros);
    final ghostDigits = text.length - activeDigits;
    final cellWidth = size.width / text.length;

    for (var i = 0; i < text.length; i++) {
      final digit = int.tryParse(text[i]);
      if (digit == null) continue;

      final cell = Rect.fromLTWH(i * cellWidth, 0, cellWidth, size.height);
      final color = i < ghostDigits
          ? TasbihDigitalCounter._ghostDigit
          : TasbihDigitalCounter._activeDigit;
      _paintDigit(canvas, cell, digit, color);
    }
  }

  void _paintDigit(Canvas canvas, Rect cell, int digit, Color color) {
    final thickness = cell.height * 0.098;
    final gap = cell.height * 0.021;
    final sidePadding = cell.height * 0.042;

    final left = cell.left + sidePadding;
    final right = cell.right - sidePadding;
    final top = cell.top;
    final bottom = cell.bottom;
    final middle = cell.center.dy;

    final topBar = top + thickness / 2;
    final bottomBar = bottom - thickness / 2;
    final leftBar = left + thickness / 2;
    final rightBar = right - thickness / 2;

    final segments = <int, Path>{
      0: _horizontalSegment(leftBar, rightBar, topBar, thickness),
      1: _verticalSegment(rightBar, topBar + gap, middle - gap, thickness),
      2: _verticalSegment(rightBar, middle + gap, bottomBar - gap, thickness),
      3: _horizontalSegment(leftBar, rightBar, bottomBar, thickness),
      4: _verticalSegment(leftBar, middle + gap, bottomBar - gap, thickness),
      5: _verticalSegment(leftBar, topBar + gap, middle - gap, thickness),
      6: _horizontalSegment(leftBar, rightBar, middle, thickness),
    };

    final paint = Paint()..color = color;

    for (final segment in _activeSegments[digit] ?? const <int>{}) {
      final path = segments[segment];
      if (path != null) canvas.drawPath(path, paint);
    }
  }

  Path _horizontalSegment(
    double left,
    double right,
    double centerY,
    double thickness,
  ) {
    final half = thickness / 2;
    return Path()
      ..moveTo(left, centerY)
      ..lineTo(left + half, centerY - half)
      ..lineTo(right - half, centerY - half)
      ..lineTo(right, centerY)
      ..lineTo(right - half, centerY + half)
      ..lineTo(left + half, centerY + half)
      ..close();
  }

  Path _verticalSegment(
    double centerX,
    double top,
    double bottom,
    double thickness,
  ) {
    final half = thickness / 2;
    return Path()
      ..moveTo(centerX, top)
      ..lineTo(centerX + half, top + half)
      ..lineTo(centerX + half, bottom - half)
      ..lineTo(centerX, bottom)
      ..lineTo(centerX - half, bottom - half)
      ..lineTo(centerX - half, top + half)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _SevenSegmentPainter oldDelegate) =>
      oldDelegate.text != text;
}

class _PressButton extends StatefulWidget {
  const _PressButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<_PressButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: 'زر التسبيح',
      child: Tooltip(
        message: 'سبّح',
        child: GestureDetector(
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.enabled ? widget.onTap : null,
          child: AnimatedScale(
            scale: _pressed ? 0.95 : 1,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOut,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.enabled
                    ? TasbihDigitalCounter._button
                    : const Color(0xFFC9C0B5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
