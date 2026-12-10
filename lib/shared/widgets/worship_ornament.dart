import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/worship_palette.dart';

class WorshipOrnament extends StatelessWidget {
  const WorshipOrnament({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    final ornamentColor = color ?? palette.gold.withValues(alpha: 0.55);
    return Row(
      children: [
        Expanded(child: _line(ornamentColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                border: Border.all(color: ornamentColor, width: 1),
              ),
            ),
          ),
        ),
        Expanded(child: _line(ornamentColor)),
      ],
    );
  }

  Widget _line(Color color) => Container(height: 1, color: color);
}
