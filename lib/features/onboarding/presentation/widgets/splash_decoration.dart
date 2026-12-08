import 'package:flutter/material.dart';
import 'package:mujahid/app/theme/app_colors.dart';

class SplashDecoration extends StatelessWidget {
  const SplashDecoration({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        children: [
          // Mihrab outline
          Positioned.fill(
            child: Image.asset(
              'assets/images/features/auth/Mihrab outline.png',
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          // Geometric ornament - Top Right
          Positioned(
            top: 20,
            right: 6,
            child: Image.asset(
              'assets/images/features/auth/Geometric ornament.png',
              width: 48,
              height: 48,
              color: AppColors.sand.withValues(alpha: 0.35),
            ),
          ),
          // Geometric ornament - Top Left
          Positioned(
            top: 20,
            left: 6,
            child: Image.asset(
              'assets/images/features/auth/Geometric ornament.png',
              width: 48,
              height: 48,
              color: AppColors.sand.withValues(alpha: 0.35),
            ),
          ),
          // Geometric ornament - Bottom Right
          Positioned(
            bottom: 72,
            right: 6,
            child: Image.asset(
              'assets/images/features/auth/Geometric ornament.png',
              width: 48,
              height: 48,
              color: AppColors.sand.withValues(alpha: 0.35),
            ),
          ),
          // Geometric ornament - Bottom Left
          Positioned(
            bottom: 72,
            left: 6,
            child: Image.asset(
              'assets/images/features/auth/Geometric ornament.png',
              width: 48,
              height: 48,
              color: AppColors.sand.withValues(alpha: 0.35),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
