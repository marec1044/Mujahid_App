import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mujahid/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:mujahid/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';

import '../../../../app/app_assets.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/theme_controller.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AuthRepositoryImpl _authRepository = AuthRepositoryImpl(
    dataSource: FirebaseAuthDataSource(
      firebaseAuth: FirebaseAuth.instance,
      googleSignIn: GoogleSignIn.instance,
    ),
  );

  Future<void> _handleLogout() async {
    try {
      await _authRepository.logout();
      if (mounted) context.go(AppRoutes.login);
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تسجيل الخروج، حاولي مرة أخرى.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 126),
          children: [
            _HomeHeader(isDark: isDark, onLogoutTap: _handleLogout),
            const SizedBox(height: 15),
            _WelcomeHero(
              isDark: isDark,
              onPrayerTap: () => context.go(AppRoutes.prayer),
            ),
            const SizedBox(height: 14),
            const _PrayerScheduleCard(),
            const SizedBox(height: 22),
            const _SectionHeading(
              title: 'كمّلي يومك',
              subtitle: 'خطواتك الصغيرة تصنع فرقًا',
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: _HighlightCard(
                    title: 'القرآن الكريم',
                    subtitle: 'ابدئي وردك الآن',
                    icon: Icons.menu_book_rounded,
                    background: Theme.of(
                      context,
                    ).colorScheme.secondaryContainer,
                    foreground: Theme.of(
                      context,
                    ).colorScheme.onSecondaryContainer,
                    onTap: () => context.go(AppRoutes.quran),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HighlightCard(
                    title: 'وردك اليومي',
                    subtitle: 'على قدر استطاعتك',
                    icon: Icons.auto_awesome_rounded,
                    background: Theme.of(context).colorScheme.tertiary,
                    foreground: Theme.of(context).colorScheme.onTertiary,
                    onTap: () => context.go(AppRoutes.challenge),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const _SectionHeading(
              title: 'مساحات مُجاهد',
              subtitle: 'كل ما تحتاجينه قريب',
            ),
            const SizedBox(height: 10),
            _ServicesGrid(onTap: (route) => context.go(route)),
            const SizedBox(height: 16),
            _DailyDhikrPanel(onTap: () => context.go(AppRoutes.adhkar)),
          ],
        ),
      ),
      bottomNavigationBar: MujahidBottomNavigationBar(
        currentDestination: MujahidDestination.home,
        onDestinationSelected: (destination) =>
            context.go(switch (destination) {
              MujahidDestination.home => AppRoutes.home,
              MujahidDestination.settings => AppRoutes.settings,
              MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
              MujahidDestination.ai => AppRoutes.aiAssistant,
              MujahidDestination.quran => AppRoutes.quran,
            }),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.isDark, required this.onLogoutTap});

  final bool isDark;
  final VoidCallback onLogoutTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: .08),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Image.asset(AppAssets.logoEmblem, fit: BoxFit.contain),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'السلام عليكم',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text(
                'مُجاهد',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'الحساب',
          onSelected: (value) {
            if (value == 'logout') onLogoutTap();
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'logout',
              child: Row(
                children: [
                  const Icon(Icons.logout_rounded, size: 19),
                  const SizedBox(width: 9),
                  Text('تسجيل الخروج', style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          child: CircleAvatar(
            radius: 20,
            backgroundColor: scheme.surfaceContainerHighest,
            child: Icon(Icons.person_outline_rounded, color: scheme.primary),
          ),
        ),
        const SizedBox(width: 5),
        _RoundAction(
          icon: Icons.notifications_none_rounded,
          tooltip: 'التنبيهات',
          onTap: () => context.go(AppRoutes.intelligentReminders),
        ),
        const SizedBox(width: 7),
        _RoundAction(
          icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
          onTap: () => AppThemeController.toggleFrom(theme.brightness),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: scheme.primary),
      ),
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({required this.isDark, required this.onPrayerTap});

  final bool isDark;
  final VoidCallback onPrayerTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      height: 211,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .19),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            isDark ? AppAssets.homeDark : AppAssets.homeLight,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.primary.withValues(alpha: isDark ? .38 : .12),
                  AppColors.darkBackground.withValues(alpha: .90),
                ],
              ),
            ),
          ),
          Positioned(
            top: 14,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'يوم جديد • نية جميلة',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.darkText,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          Positioned(
            right: 18,
            bottom: 17,
            left: 18,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'صلاتك أول الحكاية',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                          shadows: const [
                            Shadow(
                              color: AppColors.darkBackground,
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'واطمئنان قلبك يبدأ بخطوة',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.white.withValues(alpha: .9),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 11),
                      FilledButton.tonalIcon(
                        onPressed: onPrayerTap,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.white,
                          foregroundColor: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text(
                          'مواقيت الصلاة',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 78,
                  height: 78,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: .14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: .95),
                      width: 1.5,
                    ),
                  ),
                  child: Image.asset(AppAssets.logoEmblem, fit: BoxFit.contain),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerScheduleCard extends StatelessWidget {
  const _PrayerScheduleCard();

  static const _prayers = <({String name, String time})>[
    (name: 'الفجر', time: '٠٤:٣٢ ص'),
    (name: 'الشروق', time: '٠٥:٥٨ ص'),
    (name: 'الظهر', time: '١٢:١٥ م'),
    (name: 'العصر', time: '٠٣:٥٢ م'),
    (name: 'المغرب', time: '٠٦:٤٧ م'),
    (name: 'العشاء', time: '٠٨:١٥ م'),
  ];

  static const _weekdays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static String _arabicDigits(int value) {
    const western = '0123456789';
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    return value.toString().split('').map((digit) {
      final index = western.indexOf(digit);
      return index < 0 ? digit : eastern[index];
    }).join();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final date =
        '${_weekdays[now.weekday - 1]}، ${_arabicDigits(now.day)} ${_months[now.month - 1]} ${_arabicDigits(now.year)}';

    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .7)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: .05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 19,
                color: scheme.primary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'القاهرة · معاينة',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w800,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 9, bottom: 8),
            child: Row(
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 16,
                  color: scheme.primary,
                ),
                const SizedBox(width: 5),
                Text(
                  'مواقيت الصلاة',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                Text(
                  'أوقات معاينة',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var index = 0; index < _prayers.length; index++)
                Expanded(
                  child: _PrayerTimeTile(
                    prayer: _prayers[index],
                    emphasized: index == 0,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'الأوقات توضيحية للتصميم، وتُربط بموقع المستخدم لاحقًا.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 9,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerTimeTile extends StatelessWidget {
  const _PrayerTimeTile({required this.prayer, required this.emphasized});

  final ({String name, String time}) prayer;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = emphasized ? scheme.primary : scheme.onSurfaceVariant;

    return Column(
      children: [
        Text(
          prayer.name,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontSize: 9,
            fontWeight: emphasized ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          prayer.time,
          maxLines: 1,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurface,
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (emphasized) ...[
          const SizedBox(height: 4),
          Container(
            width: 16,
            height: 3,
            decoration: BoxDecoration(
              color: scheme.secondary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Text(
          subtitle,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 9.5,
          ),
        ),
      ],
    );
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: SizedBox(
          height: 116,
          child: Stack(
            children: [
              PositionedDirectional(
                end: -18,
                top: -19,
                child: Opacity(
                  opacity: .12,
                  child: Image.asset(
                    AppAssets.logoEmblem,
                    width: 90,
                    height: 90,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: foreground, size: 24),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foreground.withValues(alpha: .78),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServicesGrid extends StatelessWidget {
  const _ServicesGrid({required this.onTap});

  final ValueChanged<String> onTap;

  static const _items = <({String title, IconData icon, String route})>[
    (title: 'القرآن', icon: Icons.menu_book_rounded, route: AppRoutes.quran),
    (title: 'الأذكار', icon: Icons.spa_outlined, route: AppRoutes.adhkar),
    (title: 'القبلة', icon: Icons.explore_outlined, route: AppRoutes.prayer),
    (
      title: 'أقرب مسجد',
      icon: Icons.mosque_outlined,
      route: AppRoutes.goodDeeds,
    ),
    (title: 'السبحة', icon: Icons.toll_outlined, route: AppRoutes.adhkar),
    (
      title: 'صحبة الصلاة',
      icon: Icons.groups_2_outlined,
      route: AppRoutes.fajrCompanions,
    ),
    (
      title: 'تحدي ٣٠ يوم',
      icon: Icons.calendar_month_outlined,
      route: AppRoutes.challenge,
    ),
    (
      title: 'مساعد AI',
      icon: Icons.auto_awesome_outlined,
      route: AppRoutes.aiAssistant,
    ),
  ];

  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: _items.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 4,
      crossAxisSpacing: 7,
      mainAxisSpacing: 10,
      childAspectRatio: .76,
    ),
    itemBuilder: (context, index) {
      final item = _items[index];
      return _ServiceItem(
        title: item.title,
        icon: item.icon,
        onTap: () => onTap(item.route),
      );
    },
  );
}

class _ServiceItem extends StatelessWidget {
  const _ServiceItem({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 57,
            height: 57,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: .07),
                  blurRadius: 9,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(icon, color: scheme.primary, size: 25),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyDhikrPanel extends StatelessWidget {
  const _DailyDhikrPanel({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(23),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.spa_rounded, color: scheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الأذكار اليومية',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_back_rounded, color: scheme.primary),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'لحظات قصيرة تملأ يومك بالسكينة',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: const [
                  _DhikrChip(label: 'أذكار الصباح'),
                  _DhikrChip(label: 'أذكار المساء'),
                  _DhikrChip(label: 'بعد الصلاة'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DhikrChip extends StatelessWidget {
  const _DhikrChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
