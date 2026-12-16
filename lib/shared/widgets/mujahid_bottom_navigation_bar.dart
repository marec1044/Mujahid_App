import 'package:flutter/material.dart';

import '../../app/app_assets.dart';

enum MujahidDestination { home, settings, prayer, prayerCompanions, ai, quran }

class MujahidBottomNavigationBar extends StatelessWidget {
  const MujahidBottomNavigationBar({
    super.key,
    required this.currentDestination,
    required this.onDestinationSelected,
  });

  final MujahidDestination? currentDestination;
  final ValueChanged<MujahidDestination> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: 96,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 72,
              child: ClipPath(
                clipper: const _BottomBarNotchClipper(centerOffset: -2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.shadow.withValues(alpha: .10),
                        blurRadius: 22,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 12, 5, 2),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Row(
                        children: [
                          Expanded(
                            child: _NavItem(
                              label: 'الرئيسية',
                              destination: MujahidDestination.home,
                              currentDestination: currentDestination,
                              icon: Icons.home_outlined,
                              selectedIcon: Icons.home_rounded,
                              onTap: onDestinationSelected,
                            ),
                          ),
                          Expanded(
                            child: _NavItem(
                              label: 'AI',
                              destination: MujahidDestination.ai,
                              currentDestination: currentDestination,
                              icon: Icons.auto_awesome_outlined,
                              selectedIcon: Icons.auto_awesome_rounded,
                              onTap: onDestinationSelected,
                            ),
                          ),
                          const SizedBox(width: 80),
                          Expanded(
                            child: _NavItem(
                              label: 'الصلاة',
                              destination: MujahidDestination.prayer,
                              currentDestination: currentDestination,
                              icon: Icons.mosque_outlined,
                              selectedIcon: Icons.mosque_rounded,
                              onTap: onDestinationSelected,
                            ),
                          ),
                          Expanded(
                            child: _NavItem(
                              label: 'الإعدادات',
                              destination: MujahidDestination.settings,
                              currentDestination: currentDestination,
                              icon: Icons.settings_outlined,
                              selectedIcon: Icons.settings_rounded,
                              onTap: onDestinationSelected,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Transform.translate(
                offset: const Offset(-2, 0),
                child: _QuranCenterButton(
                  selected: currentDestination == MujahidDestination.quran,
                  onTap: () => onDestinationSelected(MujahidDestination.quran),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.destination,
    required this.currentDestination,
    required this.icon,
    required this.selectedIcon,
    required this.onTap,
  });

  final String label;
  final MujahidDestination destination;
  final MujahidDestination? currentDestination;
  final IconData icon;
  final IconData selectedIcon;
  final ValueChanged<MujahidDestination> onTap;

  @override
  Widget build(BuildContext context) {
    final selected = currentDestination == destination;
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onTap(destination),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? selectedIcon : icon, size: 23, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuranCenterButton extends StatelessWidget {
  const _QuranCenterButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'القرآن الكريم',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: .65)
                  : scheme.outlineVariant.withValues(alpha: .55),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: .10),
                blurRadius: 8,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: ClipOval(
            child: Center(
              child: Image.asset(
                AppAssets.quranLogo,
                width: 68,
                height: 68,
                cacheWidth: 275,
                cacheHeight: 275,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                errorBuilder: (context, error, stackTrace) => SizedBox.expand(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: scheme.primary),
                    child: Center(
                      child: Icon(
                        Icons.menu_book_rounded,
                        color: scheme.onPrimary,
                        size: 32,
                      ),
                    ),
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

class _BottomBarNotchClipper extends CustomClipper<Path> {
  const _BottomBarNotchClipper({required this.centerOffset});

  final double centerOffset;

  @override
  Path getClip(Size size) {
    final center = size.width / 2 + centerOffset;
    const cornerRadius = 24.0;
    final path = Path()
      ..moveTo(0, cornerRadius)
      ..quadraticBezierTo(0, 0, cornerRadius, 0);
    path.lineTo(center - 50, 0);
    path.cubicTo(center - 44, 0, center - 41, 10, center - 39, 15);
    path.cubicTo(center - 17.46, 15, center, 32.46, center, 54);
    path.cubicTo(center, 32.46, center + 17.46, 15, center + 39, 15);
    path.cubicTo(center + 41, 10, center + 44, 0, center + 50, 0);
    path
      ..lineTo(size.width - cornerRadius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, cornerRadius)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant _BottomBarNotchClipper oldClipper) =>
      oldClipper.centerOffset != centerOffset;
}
