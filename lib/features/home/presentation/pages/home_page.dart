import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mujahid/features/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:mujahid/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';
import 'package:mujahid/features/auth/domain/repositories/auth_repository.dart';
import 'package:mujahid/features/auth/presentation/widgets/auth_user_builder.dart';
import 'package:mujahid/features/auth/presentation/widgets/user_greeting.dart';

import '../../../../app/app_assets.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/theme_controller.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';

// ─────────────────────────────────────────────────────────────
// Prayer data (preview values — replace with real API/location later)
// ─────────────────────────────────────────────────────────────

class _PrayerTime {
  const _PrayerTime(
    this.name,
    this.icon,
    this.hour,
    this.minute, {
    this.isPrayer = true,
  });

  final String name;
  final IconData icon;
  final int hour;
  final int minute;
  final bool isPrayer;

  DateTime on(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);
}

const _schedule = <_PrayerTime>[
  _PrayerTime('الفجر', Icons.nights_stay_rounded, 4, 32),
  _PrayerTime('الشروق', Icons.wb_twilight_rounded, 5, 58, isPrayer: false),
  _PrayerTime('الظهر', Icons.wb_sunny_rounded, 12, 15),
  _PrayerTime('العصر', Icons.wb_sunny_outlined, 15, 52),
  _PrayerTime('المغرب', Icons.wb_twilight_outlined, 18, 47),
  _PrayerTime('العشاء', Icons.dark_mode_rounded, 20, 15),
];

class _PrayerAtmosphere {
  const _PrayerAtmosphere({
    required this.sky,
    required this.horizon,
    required this.glow,
    required this.skyIcon,
    this.showStars = false,
  });

  final Color sky;
  final Color horizon;
  final Color glow;
  final IconData skyIcon;
  final bool showStars;

  static _PrayerAtmosphere forPrayer(_PrayerTime prayer) =>
      switch (prayer.name) {
        'الفجر' => const _PrayerAtmosphere(
          sky: Color(0xFF203B62),
          horizon: Color(0xFF9B6075),
          glow: Color(0xFFF4C98B),
          skyIcon: Icons.nightlight_round,
          showStars: true,
        ),
        'الشروق' => const _PrayerAtmosphere(
          sky: Color(0xFF315B78),
          horizon: Color(0xFFC2765E),
          glow: Color(0xFFFFD083),
          skyIcon: Icons.wb_twilight_rounded,
        ),
        'الظهر' => const _PrayerAtmosphere(
          sky: Color(0xFF087E8B),
          horizon: Color(0xFF164A65),
          glow: Color(0xFFFFD46A),
          skyIcon: Icons.wb_sunny_rounded,
        ),
        'العصر' => const _PrayerAtmosphere(
          sky: Color(0xFF276D72),
          horizon: Color(0xFF9B684F),
          glow: Color(0xFFFFC56E),
          skyIcon: Icons.wb_sunny_outlined,
        ),
        'المغرب' => const _PrayerAtmosphere(
          sky: Color(0xFF59456F),
          horizon: Color(0xFFC26352),
          glow: Color(0xFFFFC078),
          skyIcon: Icons.wb_twilight_outlined,
        ),
        _ => const _PrayerAtmosphere(
          sky: Color(0xFF172849),
          horizon: Color(0xFF15565D),
          glow: Color(0xFFECCB85),
          skyIcon: Icons.nights_stay_rounded,
          showStars: true,
        ),
      };
}

class _DailyContent {
  const _DailyContent({
    required this.kind,
    required this.text,
    required this.source,
    required this.icon,
  });

  final String kind;
  final String text;
  final String source;
  final IconData icon;
}

const _dailyContents = <_DailyContent>[
  _DailyContent(
    kind: 'حديث اليوم',
    text:
        'كلمتان خفيفتان على اللسان، ثقيلتان في الميزان، حبيبتان إلى الرحمن: سبحان الله العظيم، سبحان الله وبحمده.',
    source: 'صحيح البخاري • ٦٤٠٦',
    icon: Icons.auto_awesome_rounded,
  ),
  _DailyContent(
    kind: 'ذكر اليوم',
    text: 'لا حول ولا قوة إلا بالله.',
    source: 'صحيح البخاري • ٦٣٨٤',
    icon: Icons.spa_rounded,
  ),
  _DailyContent(
    kind: 'آية اليوم',
    text: 'ألا بذكر الله تطمئن القلوب.',
    source: 'سورة الرعد • الآية ٢٨',
    icon: Icons.menu_book_rounded,
  ),
  _DailyContent(
    kind: 'آية اليوم',
    text: 'فاذكروني أذكركم واشكروا لي ولا تكفرون.',
    source: 'سورة البقرة • الآية ١٥٢',
    icon: Icons.menu_book_rounded,
  ),
];

({_PrayerTime prayer, DateTime at, DateTime previous}) _resolveNext(
  DateTime now,
) {
  final prayers = _schedule.where((p) => p.isPrayer).toList();
  for (var i = 0; i < prayers.length; i++) {
    final at = prayers[i].on(now);
    if (at.isAfter(now)) {
      final previous = i == 0
          ? prayers.last.on(now).subtract(const Duration(days: 1))
          : prayers[i - 1].on(now);
      return (prayer: prayers[i], at: at, previous: previous);
    }
  }
  return (
    prayer: prayers.first,
    at: prayers.first.on(now).add(const Duration(days: 1)),
    previous: prayers.last.on(now),
  );
}

String _ar(String value) {
  const western = '0123456789';
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  return value.split('').map((c) {
    final i = western.indexOf(c);
    return i < 0 ? c : eastern[i];
  }).join();
}

String _clock(_PrayerTime p) {
  final h = p.hour % 12 == 0 ? 12 : p.hour % 12;
  return _ar(
    '${h.toString().padLeft(2, '0')}:${p.minute.toString().padLeft(2, '0')}',
  );
}

String _period(_PrayerTime p) => p.hour < 12 ? 'ص' : 'م';

String _countdown(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return _ar(
    '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}',
  );
}

// ─────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────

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

  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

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
    final scheme = Theme.of(context).colorScheme;
    final next = _resolveNext(_now);

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 126),
          children: [
            _HomeHeader(
              isDark: isDark,
              onLogoutTap: _handleLogout,
              authRepository: _authRepository,
            ),
            const SizedBox(height: 14),
            _NextPrayerHero(
              isDark: isDark,
              now: _now,
              next: next,
              onTap: () => context.go(AppRoutes.prayer),
            ),
            const SizedBox(height: 14),
            _PrayerTimesCard(now: _now, nextName: next.prayer.name),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _HighlightCard(
                    title: 'وردك اليومي',
                    subtitle: 'إكمال القراءة',
                    icon: Icons.menu_book_rounded,
                    background: scheme.primary,
                    foreground: scheme.onPrimary,
                    onTap: () => context.go(AppRoutes.challenge),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HighlightCard(
                    title: 'القرآن الكريم',
                    subtitle: 'ابدئي وردك الآن',
                    icon: Icons.auto_stories_rounded,
                    background: scheme.secondaryContainer,
                    foreground: scheme.onSecondaryContainer,
                    onTap: () => context.go(AppRoutes.quran),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const _SectionHeading(
              title: 'مساحات مُجاهد',
              subtitle: 'كل ما تحتاجينه قريب',
            ),
            const SizedBox(height: 12),
            _ServicesGrid(onTap: (route) => context.go(route)),
            const SizedBox(height: 18),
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

// ─────────────────────────────────────────────────────────────
// Header
// ─────────────────────────────────────────────────────────────

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.isDark,
    required this.onLogoutTap,
    required this.authRepository,
  });

  final bool isDark;
  final VoidCallback onLogoutTap;
  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: .10),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Image.asset(AppAssets.logoEmblem, fit: BoxFit.contain),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AuthUserBuilder(
                repository: authRepository,
                builder: (context, user) => UserGreeting(
                  user: user,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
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
        _RoundAction(
          icon: Icons.notifications_none_rounded,
          tooltip: 'التنبيهات',
          onTap: () => context.go(AppRoutes.intelligentReminders),
        ),
        const SizedBox(width: 8),
        _RoundAction(
          icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
          onTap: () => AppThemeController.toggleFrom(theme.brightness),
        ),
        const SizedBox(width: 8),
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
                  const Icon(Icons.logout_rounded, size: 20),
                  const SizedBox(width: 10),
                  Text('تسجيل الخروج', style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          child: CircleAvatar(
            radius: 21,
            backgroundColor: scheme.primary,
            child: Icon(Icons.person_rounded, color: scheme.onPrimary),
          ),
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
        icon: Icon(icon, size: 22, color: scheme.primary),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Hero: next prayer + live countdown ring
// ─────────────────────────────────────────────────────────────

class _NextPrayerHero extends StatelessWidget {
  const _NextPrayerHero({
    required this.isDark,
    required this.now,
    required this.next,
    required this.onTap,
  });

  final bool isDark;
  final DateTime now;
  final ({_PrayerTime prayer, DateTime at, DateTime previous}) next;
  final VoidCallback onTap;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final remaining = next.at.difference(now);
    final total = next.at.difference(next.previous).inSeconds;
    final progress = total <= 0
        ? 0.0
        : (1 - remaining.inSeconds / total).clamp(0.0, 1.0);

    final date =
        '${_weekdays[now.weekday - 1]}، ${_ar(now.day.toString())} ${_months[now.month - 1]} ${_ar(now.year.toString())}';
    final atmosphere = _PrayerAtmosphere.forPrayer(next.prayer);
    final sky = isDark
        ? Color.lerp(atmosphere.sky, AppColors.darkBackground, .18)!
        : atmosphere.sky;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .22),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [sky, atmosphere.horizon, AppColors.darkBackground],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: -48,
            top: -75,
            child: Container(
              width: 225,
              height: 225,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    atmosphere.glow.withValues(alpha: .42),
                    atmosphere.glow.withValues(alpha: .08),
                    atmosphere.glow.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: 32,
            top: 30,
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: atmosphere.glow.withValues(alpha: .22),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: .38),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: atmosphere.glow.withValues(alpha: .25),
                    blurRadius: 30,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Icon(atmosphere.skyIcon, size: 39, color: atmosphere.glow),
            ),
          ),
          if (atmosphere.showStars)
            PositionedDirectional(
              end: 135,
              top: 28,
              child: Icon(
                Icons.auto_awesome,
                size: 34,
                color: AppColors.white.withValues(alpha: .55),
              ),
            ),
          PositionedDirectional(
            start: -32,
            bottom: -58,
            child: Icon(
              Icons.mosque_rounded,
              size: 190,
              color: AppColors.white.withValues(alpha: .10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              'الصلاة القادمة',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.darkText,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'صلاة ${next.prayer.name}',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: _clock(next.prayer),
                                  style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.gold,
                                  ),
                                ),
                                TextSpan(
                                  text: ' ${_period(next.prayer)}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white.withValues(
                                      alpha: .9,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 116,
                      height: 116,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 8,
                              strokeCap: StrokeCap.round,
                              backgroundColor: AppColors.white.withValues(
                                alpha: .18,
                              ),
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.gold,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'المتبقي',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.white.withValues(
                                        alpha: .85,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _countdown(remaining),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.white,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Material(
                  color: AppColors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: onTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.white.withValues(alpha: .28),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            size: 20,
                            color: AppColors.gold,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              date,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.location_on_rounded,
                            size: 18,
                            color: AppColors.gold,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'القاهرة',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Prayer times: 3 × 2 large tiles, next prayer highlighted
// ─────────────────────────────────────────────────────────────

class _PrayerTimesCard extends StatelessWidget {
  const _PrayerTimesCard({required this.now, required this.nextName});

  final DateTime now;
  final String nextName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget row(List<_PrayerTime> items) => Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 9),
          Expanded(
            child: _PrayerTile(
              prayer: items[i],
              isNext: items[i].name == nextName,
              isPassed: items[i].on(now).isBefore(now),
            ),
          ),
        ],
      ],
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .7)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: .07),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.access_time_filled_rounded,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'مواقيت الصلاة',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          row(_schedule.sublist(0, 3)),
          const SizedBox(height: 9),
          row(_schedule.sublist(3, 6)),
          const SizedBox(height: 10),
          Text(
            'الأوقات توضيحية، وتُربط بموقعك لاحقًا.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerTile extends StatelessWidget {
  const _PrayerTile({
    required this.prayer,
    required this.isNext,
    required this.isPassed,
  });

  final _PrayerTime prayer;
  final bool isNext;
  final bool isPassed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final atmosphere = _PrayerAtmosphere.forPrayer(prayer);

    return Opacity(
      opacity: isPassed && !isNext ? .62 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 104),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [atmosphere.sky, atmosphere.horizon],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isNext
                ? AppColors.gold
                : AppColors.white.withValues(alpha: .16),
            width: isNext ? 2 : 1,
          ),
          boxShadow: isNext
              ? [
                  BoxShadow(
                    color: atmosphere.glow.withValues(alpha: .22),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -14,
              top: -19,
              child: Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: atmosphere.glow.withValues(alpha: .17),
                ),
              ),
            ),
            PositionedDirectional(
              end: 7,
              top: 7,
              child: Icon(
                atmosphere.skyIcon,
                size: 15,
                color: atmosphere.glow.withValues(alpha: .9),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 15, 5, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    prayer.icon,
                    size: 22,
                    color: isNext ? AppColors.gold : AppColors.white,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    prayer.name,
                    maxLines: 1,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AppColors.white.withValues(alpha: .9),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: _clock(prayer),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.white,
                            ),
                          ),
                          TextSpan(
                            text: ' ${_period(prayer)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white.withValues(alpha: .82),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (isNext)
              PositionedDirectional(
                start: 7,
                top: 7,
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 15,
                  color: AppColors.gold,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Sections
// ─────────────────────────────────────────────────────────────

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
        Container(
          width: 4,
          height: 20,
          margin: const EdgeInsetsDirectional.only(end: 8),
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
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
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 12,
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
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 122,
          child: Stack(
            children: [
              PositionedDirectional(
                end: -20,
                top: -20,
                child: Opacity(
                  opacity: .12,
                  child: Image.asset(
                    AppAssets.logoEmblem,
                    width: 100,
                    height: 100,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: foreground.withValues(alpha: .14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: foreground, size: 22),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: foreground.withValues(alpha: .82),
                            fontSize: 12,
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
    (title: 'جاهد نفسك', icon: Icons.flag_rounded, route: AppRoutes.journey),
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
      crossAxisSpacing: 8,
      mainAxisSpacing: 12,
      childAspectRatio: .78,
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: .08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: scheme.primary, size: 28),
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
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
    final today = DateTime.now();
    final dayIndex = today.difference(DateTime(today.year)).inDays;
    final content = _dailyContents[dayIndex % _dailyContents.length];

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -28,
              top: -43,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.gold.withValues(alpha: .10),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 39,
                        height: 39,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          content.icon,
                          color: scheme.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              content.kind,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'وقفة إيمانية تتجدد كل يوم',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_back_rounded,
                        color: scheme.primary,
                        size: 21,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: 34,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    content.text,
                    textAlign: TextAlign.start,
                    style: theme.textTheme.titleMedium?.copyWith(
                      height: 1.7,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          content.source,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'اقرئي المزيد',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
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
    );
  }
}
