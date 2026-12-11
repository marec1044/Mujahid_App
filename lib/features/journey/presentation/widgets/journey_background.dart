import 'package:flutter/material.dart';

import '../../../../app/app_assets.dart';
import '../../../../app/theme/app_colors.dart';

// Shared neutral Dark Mode canvas. Keeping this here avoids page-local
// background overrides and gives every Journey screen the same base.
const _darkCanvasOverlay = Color(0xEB0B1010);

/// Subtle, calm Islamic-themed background for Journey screens.
/// Uses existing assets/icons only (no new image assets).
class JourneyBackground extends StatefulWidget {
  const JourneyBackground({super.key, this.child});

  final Widget? child;

  @override
  State<JourneyBackground> createState() => _JourneyBackgroundState();
}

class _JourneyBackgroundState extends State<JourneyBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final bgColors = isDark
        ? <Color>[
            scheme.surface,
            scheme.surfaceContainerHighest,
            scheme.surface,
          ]
        : <Color>[
            scheme.surface,
            scheme.surfaceContainerHighest,
            scheme.surface,
          ];
    final motifColor = isDark ? AppColors.sand : AppColors.primary;

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgColors,
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),
        if (isDark)
          const DecoratedBox(
            decoration: BoxDecoration(color: _darkCanvasOverlay),
          ),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_controller.value);
            return IgnorePointer(
              child: Stack(
                children: [
                  Positioned(
                    top: -40 + (t * 10),
                    left: -30,
                    child: Opacity(
                      opacity: isDark ? 0.05 : 0.035,
                      child: Image.asset(
                        AppAssets.logoEmblem,
                        width: 220,
                        height: 220,
                        color: motifColor,
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 120 - (t * 8),
                    right: -26,
                    child: Opacity(
                      opacity: isDark ? 0.055 : 0.045,
                      child: Transform.rotate(
                        angle: -0.08 + (t * 0.03),
                        child: Icon(
                          Icons.mosque_rounded,
                          size: 170,
                          color: motifColor,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 120 + (t * 6),
                    left: -10,
                    child: Opacity(
                      opacity: isDark ? 0.05 : 0.03,
                      child: Transform.rotate(
                        angle: t * 0.05,
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: 90,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 260,
                    left: 40 + (t * 12),
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (isDark ? AppColors.gold : AppColors.sand)
                            .withValues(
                              alpha: (isDark ? 0.05 : 0.10) + (t * 0.03),
                            ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}
