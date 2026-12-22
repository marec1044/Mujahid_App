import 'package:flutter/material.dart';

/// Gives authentication forms a readable width and scrolls them above the
/// keyboard on compact screens.
class AuthResponsiveScroll extends StatelessWidget {
  const AuthResponsiveScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final compactHeight =
          constraints.maxHeight < 850 ||
          MediaQuery.viewInsetsOf(context).bottom > 0;
      final horizontalPadding = width < 360
          ? 16.0
          : width >= 700
          ? 32.0
          : 24.0;
      final verticalPadding = compactHeight ? 12.0 : 20.0;

      return SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: child,
          ),
        ),
      );
    },
  );
}
