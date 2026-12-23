import 'package:flutter/material.dart';

/// Page backdrop shared by the worship screens.
class WorshipBackground extends StatelessWidget {
  const WorshipBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    );
  }
}
