import 'package:flutter/material.dart';

import '../../app/app_assets.dart';

enum MujahidDestination { home, settings, prayerCompanions, ai, quran }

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
                            label: 'الإعدادات',
                            destination: MujahidDestination.settings,
                            currentDestination: currentDestination,
                            icon: Icons.settings_outlined,
                            selectedIcon: Icons.settings_rounded,
                            onTap: onDestinationSelected,
                          ),
                        ),
                        const SizedBox(width: 70),
                        Expanded(
                          child: _NavItem(
                            label: 'صحبة الصلاة',
                            destination: MujahidDestination.prayerCompanions,
                            currentDestination: currentDestination,
                            icon: Icons.groups_2_outlined,
                            selectedIcon: Icons.groups_2_rounded,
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: _QuranCenterButton(
                selected: currentDestination == MujahidDestination.quran,
                onTap: () => onDestinationSelected(MujahidDestination.quran),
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
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 62,
                height: 62,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: .14),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.secondary, width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Image.asset(AppAssets.logoEmblem, fit: BoxFit.contain),
                        Icon(
                          Icons.menu_book_rounded,
                          size: 25,
                          color: scheme.onPrimary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                'القرآن',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w800,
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
