import 'package:flutter/material.dart';

import '../theme/worship_palette.dart';

/// Gradient backdrop shared by the worship screens (adhkar, misbaha).
class WorshipBackground extends StatelessWidget {
  const WorshipBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = WorshipPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.backgroundTop, palette.background],
        ),
      ),
      child: child,
    );
  }
}
