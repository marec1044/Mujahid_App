import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'dart:async';

import 'package:adhan/adhan.dart' as adhan;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/app_assets.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/hafs_text.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../../../features/hadith/domain/entities/hadith.dart';
import '../../../../features/hadith/data/repositories/hadith_repository_provider.dart';

abstract final class _HomePalette {
  static const primary = Color(0xFF153D32);
  static const secondary = Color(0xFF28634F);
  static const softGreen = Color(0xFFEEF4F0);
  static const background = AppColors.lightBackground;
  static const card = Color(0xFFFFFFFF);
  static const primaryText = Color(0xFF193A31);
  static const secondaryText = Color(0xFF788A82);
  static const border = Color(0xFFE7ECE8);
  static const gold = Color(0xFFD9B65B);
}

// ─────────────────────────────────────────────────────────────
// Alexandria prayer times, calculated each local day with Egypt's method.
// ─────────────────────────────────────────────────────────────

class _PrayerTime {
  const _PrayerTime(
    this.name,
    this.icon,
    this.hour,
    this.minute, {
    this.isPrayer = true,
    this.bannerImage = '',
  });

  final String name;
  final IconData icon;
  final int hour;
  final int minute;
  final bool isPrayer;
  final String bannerImage;

  DateTime on(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);
}

List<_PrayerTime> _prayerScheduleFor(DateTime date) {
  final parameters = adhan.CalculationMethod.egyptian.getParameters()
    ..madhab = adhan.Madhab.shafi;
  final calculated = adhan.PrayerTimes(
    adhan.Coordinates(31.2001, 29.9187),
    adhan.DateComponents.from(date),
    parameters,
  );

  return [
    _PrayerTime(
      'الفجر',
      Icons.nights_stay_rounded,
      calculated.fajr.hour,
      calculated.fajr.minute,
      bannerImage: AppAssets.fajrPrayerBanner,
    ),
    _PrayerTime(
      'الشروق',
      Icons.wb_twilight_rounded,
      calculated.sunrise.hour,
      calculated.sunrise.minute,
      isPrayer: false,
    ),
    _PrayerTime(
      'الظهر',
      Icons.wb_sunny_rounded,
      calculated.dhuhr.hour,
      calculated.dhuhr.minute,
      bannerImage: AppAssets.dhuhrPrayerBanner,
    ),
    _PrayerTime(
      'العصر',
      Icons.wb_sunny_outlined,
      calculated.asr.hour,
      calculated.asr.minute,
      bannerImage: AppAssets.asrPrayerBanner,
    ),
    _PrayerTime(
      'المغرب',
      Icons.wb_twilight_outlined,
      calculated.maghrib.hour,
      calculated.maghrib.minute,
      bannerImage: AppAssets.maghribPrayerBanner,
    ),
    _PrayerTime(
      'العشاء',
      Icons.dark_mode_rounded,
      calculated.isha.hour,
      calculated.isha.minute,
      bannerImage: AppAssets.ishaPrayerBanner,
    ),
  ];
}

({_PrayerTime prayer, DateTime at, DateTime previous}) _resolveNext(
  DateTime now,
  List<_PrayerTime> schedule,
  List<_PrayerTime> previousSchedule,
  List<_PrayerTime> nextSchedule,
) {
  final prayers = schedule.where((p) => p.isPrayer).toList();
  final previousPrayers = previousSchedule.where((p) => p.isPrayer).toList();
  final nextPrayers = nextSchedule.where((p) => p.isPrayer).toList();
  for (var i = 0; i < prayers.length; i++) {
    final at = prayers[i].on(now);
    if (at.isAfter(now)) {
      final previous = i == 0
          ? previousPrayers.last.on(DateTime(now.year, now.month, now.day - 1))
          : prayers[i - 1].on(now);
      return (prayer: prayers[i], at: at, previous: previous);
    }
  }
  return (
    prayer: nextPrayers.first,
    at: nextPrayers.first.on(DateTime(now.year, now.month, now.day + 1)),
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

class _PrayerClock extends StatelessWidget {
  const _PrayerClock({
    required this.prayer,
    required this.numberStyle,
    required this.periodStyle,
  });

  final _PrayerTime prayer;
  final TextStyle numberStyle;
  final TextStyle periodStyle;

  @override
  Widget build(BuildContext context) {
    final hour = prayer.hour % 12 == 0 ? 12 : prayer.hour % 12;
    final period = prayer.hour < 12 ? 'ص' : 'م';

    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '$hour:${prayer.minute.toString().padLeft(2, '0')}',
          textDirection: TextDirection.ltr,
          style: numberStyle,
        ),
        const SizedBox(width: 4),
        Text(period, textDirection: TextDirection.rtl, style: periodStyle),
      ],
    );
  }
}

String _arabicDate(DateTime date) {
  const weekdays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  const months = [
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
  return '${weekdays[date.weekday - 1]}، ${_ar(date.day.toString())} ${months[date.month - 1]} ${_ar(date.year.toString())}';
}

String _hijriDate(DateTime date) {
  const months = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];
  final hijri = HijriCalendar.fromDate(date);
  return '${_ar(hijri.hDay.toString())} ${months[hijri.hMonth - 1]} ${_ar(hijri.hYear.toString())} هـ';
}

String _countdownClock(Duration duration) {
  final remaining = duration.isNegative ? Duration.zero : duration;
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(remaining.inHours)}:${two(remaining.inMinutes % 60)}:${two(remaining.inSeconds % 60)}';
}

// ─────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? _timer;
  late final ValueNotifier<DateTime> _now;
  late List<_PrayerTime> _prayerSchedule;
  late List<_PrayerTime> _yesterdaySchedule;
  late List<_PrayerTime> _tomorrowSchedule;
  late DateTime _scheduleDay;
  bool _selfDisciplineActive = false;
  Hadith? _dailyHadith;
  bool _dailyHadithLoading = false;
  String? _dailyHadithError;
  int _dailyHadithVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _now = ValueNotifier(DateTime.now());
    _refreshPrayerSchedules(_now.value);
    _loadSelfDisciplinePreference();
    _computeDailyHadith();
    _startHomeClock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateHomeClock();
      _startHomeClock();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _startHomeClock() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateHomeClock();
    });
  }

  void _updateHomeClock() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final current = DateTime.now();
    final dateChanged =
        current.year != _scheduleDay.year ||
        current.month != _scheduleDay.month ||
        current.day != _scheduleDay.day;
    if (dateChanged) {
      _refreshPrayerSchedules(current);
      _computeDailyHadith();
    }
    _now.value = current;
  }

  Future<void> _computeDailyHadith() async {
    if (!mounted) return;
    final version = ++_dailyHadithVersion;
    setState(() {
      _dailyHadithLoading = true;
      _dailyHadithError = null;
      _dailyHadith = null;
    });
    try {
      final repo = await HadithRepositoryProvider.instance;
      final hadith = await repo.getDailyHadith(DateTime.now());
      if (!mounted || version != _dailyHadithVersion) return;
      setState(() {
        _dailyHadith = hadith;
        _dailyHadithLoading = false;
      });
    } catch (e) {
      if (!mounted || version != _dailyHadithVersion) return;
      setState(() {
        _dailyHadithLoading = false;
        _dailyHadithError = e.toString();
      });
    }
  }

  void _refreshPrayerSchedules(DateTime date) {
    _scheduleDay = DateTime(date.year, date.month, date.day);
    _yesterdaySchedule = _prayerScheduleFor(
      DateTime(date.year, date.month, date.day - 1),
    );
    _prayerSchedule = _prayerScheduleFor(date);
    _tomorrowSchedule = _prayerScheduleFor(
      DateTime(date.year, date.month, date.day + 1),
    );
  }

  Future<void> _loadSelfDisciplinePreference() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _selfDisciplineActive =
          preferences.getBool('self_discipline_active') ?? false;
    });
  }

  Future<void> _openSelfDiscipline() async {
    await context.push(AppRoutes.musicChallenge);
    await _loadSelfDisciplinePreference();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final isDark = baseTheme.brightness == Brightness.dark;
    final homeTheme = isDark
        ? baseTheme
        : baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: _HomePalette.primary,
              onPrimary: _HomePalette.card,
              secondary: _HomePalette.gold,
              onSecondary: _HomePalette.primaryText,
              secondaryContainer: _HomePalette.softGreen,
              onSecondaryContainer: _HomePalette.primaryText,
              tertiary: _HomePalette.secondary,
              onTertiary: _HomePalette.card,
              surface: _HomePalette.card,
              onSurface: _HomePalette.primaryText,
              onSurfaceVariant: _HomePalette.secondaryText,
              outline: _HomePalette.border,
              outlineVariant: _HomePalette.border,
              surfaceContainerHighest: _HomePalette.softGreen,
            ),
            scaffoldBackgroundColor: _HomePalette.background,
            dividerColor: _HomePalette.border,
          );

    return Theme(
      data: homeTheme,
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 104),
            children: [
              ValueListenableBuilder<DateTime>(
                valueListenable: _now,
                builder: (context, now, child) {
                  final next = _resolveNext(
                    now,
                    _prayerSchedule,
                    _yesterdaySchedule,
                    _tomorrowSchedule,
                  );
                  return _PrayerDashboard(
                    now: now,
                    next: next,
                    schedule: _prayerSchedule,
                    onPrayerTap: () => context.push(AppRoutes.prayer),
                  );
                },
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _HomeSectionHeading(title: 'مساحتك اليومية'),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _PatternedHomeCard(
                        backgroundAsset: AppAssets.homeQuranRecitation,
                        eyebrow: 'تلاوتك الأخيرة',
                        title: 'سورة البقرة',
                        description: 'أكمل من الصفحة ٢',
                        onTap: () => context.push(AppRoutes.quran),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PatternedHomeCard(
                        backgroundAsset: AppAssets.adhkarPattern,
                        eyebrow: 'ركن الأحاديث',
                        title: 'أحاديث نبوية',
                        description: 'اقرأ ما يلهم قلبك',
                        onTap: () => context.push(AppRoutes.hadith),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _HomeSectionHeading(title: 'أدواتك اليومية'),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _ServicesGrid(onTap: (route) => context.push(route)),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _SelfDisciplineCard(
                  isActive: _selfDisciplineActive,
                  onTap: _openSelfDiscipline,
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _DailyQuoteCard(
                  hadith: _dailyHadith,
                  loading: _dailyHadithLoading,
                  error: _dailyHadithError,
                  onTap: () {
                    final hadith = _dailyHadith;
                    if (hadith == null) {
                      context.push(AppRoutes.hadith);
                    } else {
                      context.pushNamed(
                        'hadith-detail',
                        pathParameters: {'hadithId': hadith.id},
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: MujahidBottomNavigationBar(
          currentDestination: MujahidDestination.home,
          onDestinationSelected: (destination) =>
              appNavigate(context, switch (destination) {
                MujahidDestination.home => AppRoutes.home,
                MujahidDestination.settings => AppRoutes.settings,
                MujahidDestination.prayer => AppRoutes.prayer,
                MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
                MujahidDestination.ai => AppRoutes.aiAssistant,
                MujahidDestination.quran => AppRoutes.quran,
              }),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Prayer dashboard: the next prayer and today's illustrated schedule
// ─────────────────────────────────────────────────────────────

class _PrayerDashboard extends StatelessWidget {
  const _PrayerDashboard({
    required this.now,
    required this.next,
    required this.schedule,
    required this.onPrayerTap,
  });

  final DateTime now;
  final ({_PrayerTime prayer, DateTime at, DateTime previous}) next;
  final List<_PrayerTime> schedule;
  final VoidCallback onPrayerTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF172C2B) : _HomePalette.card;
    final headingColor = isDark
        ? AppColors.darkOnSurface
        : _HomePalette.primaryText;
    final mutedColor = isDark
        ? AppColors.secondaryText
        : _HomePalette.secondaryText;
    final accentColor = isDark ? AppColors.primaryDark : _HomePalette.primary;
    final prayers = schedule.where((prayer) => prayer.isPrayer).toList();
    final sunrise = schedule.firstWhere((prayer) => !prayer.isPrayer);

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1B3532), Color(0xFF132725)],
              )
            : null,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(25)),
        border: isDark
            ? Border.all(color: AppColors.darkBorder.withValues(alpha: .8))
            : null,
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : _HomePalette.primaryText)
                .withValues(alpha: isDark ? .22 : .10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _NextPrayerBanner(
            next: next,
            now: now,
            sunrise: sunrise,
            onTap: onPrayerTap,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'مواقيت الصلاة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: headingColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 14,
                              color: accentColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _hijriDate(now),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: accentColor,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _arabicDate(now),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: mutedColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var index = 0; index < prayers.length; index++) ...[
                      if (index > 0) const SizedBox(width: 4),
                      Expanded(
                        child: _PrayerMiniTile(
                          prayer: prayers[index],
                          isNext: prayers[index].name == next.prayer.name,
                          isPassed: prayers[index].on(now).isBefore(now),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextPrayerBanner extends StatelessWidget {
  const _NextPrayerBanner({
    required this.next,
    required this.now,
    required this.sunrise,
    required this.onTap,
  });

  final ({_PrayerTime prayer, DateTime at, DateTime previous}) next;
  final DateTime now;
  final _PrayerTime sunrise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = next.at.difference(now);
    final interval = next.at.difference(next.previous).inSeconds;
    final progress = interval <= 0
        ? 0.0
        : (remaining.inSeconds / interval).clamp(0.0, 1.0).toDouble();

    return SizedBox(
      height: 180,
      child: ClipPath(
        clipper: _PrayerBannerCurveClipper(),
        child: Material(
          color: _HomePalette.primary,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  next.prayer.bannerImage,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  cacheWidth: 1400,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(color: _HomePalette.primary),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0x77102626), Color(0xB0102626)],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: .12,
                    child: Image.asset(
                      AppAssets.adhkarPattern,
                      fit: BoxFit.cover,
                      alignment: Alignment.centerLeft,
                      cacheWidth: 900,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(17, 11, 17, 11),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Text(
                            'الصلاة القادمة',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.wb_twilight_rounded,
                                size: 13,
                                color: AppColors.sand,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'الشروق',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              _PrayerClock(
                                prayer: sunrise,
                                numberStyle: const TextStyle(
                                  color: AppColors.sand,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                                periodStyle: const TextStyle(
                                  color: AppColors.sand,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  next.prayer.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: AppColors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                        height: 1.05,
                                      ),
                                ),
                                const SizedBox(height: 14),
                                _PrayerClock(
                                  prayer: next.prayer,
                                  numberStyle: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  periodStyle: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          _PrayerCountdownTimer(
                            remaining: remaining,
                            progress: progress,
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
      ),
    );
  }
}

class _PrayerBannerCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 18)
      ..cubicTo(
        size.width * .75,
        size.height - 3,
        size.width * .25,
        size.height - 3,
        0,
        size.height - 18,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _PrayerCountdownTimer extends StatelessWidget {
  const _PrayerCountdownTimer({
    required this.remaining,
    required this.progress,
  });

  final Duration remaining;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        color: AppColors.darkBackground.withValues(alpha: .28),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white.withValues(alpha: .25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 4.5,
                strokeCap: StrokeCap.round,
                backgroundColor: AppColors.white.withValues(alpha: .32),
                valueColor: const AlwaysStoppedAnimation(_HomePalette.gold),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'متبقي على الصلاة',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.white.withValues(alpha: .9),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _countdownClock(remaining),
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                    letterSpacing: .2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'ث : د : س',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.sand,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerMiniTile extends StatelessWidget {
  const _PrayerMiniTile({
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
    final isDark = theme.brightness == Brightness.dark;
    final headingColor = isDark
        ? AppColors.darkOnSurface
        : _HomePalette.primaryText;
    final mutedColor = isDark
        ? AppColors.secondaryText
        : _HomePalette.secondaryText;

    return Opacity(
      opacity: isPassed && !isNext ? .58 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
          decoration: BoxDecoration(
            color: isDark
                ? (isNext ? const Color(0xFF24433E) : const Color(0xFF1A302E))
                : (isNext ? _HomePalette.softGreen : Colors.transparent),
            borderRadius: BorderRadius.circular(13),
            border: isNext
                ? Border.all(
                    color: isDark
                        ? AppColors.primaryDark.withValues(alpha: .5)
                        : const Color(0xFFDCE9E0),
                  )
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                prayer.icon,
                size: 25,
                color: isNext
                    ? (isDark ? AppColors.gold : _HomePalette.gold)
                    : (isDark ? AppColors.primaryDark : _HomePalette.primary),
              ),
              const SizedBox(height: 8),
              Text(
                prayer.name,
                maxLines: 1,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  color: isNext
                      ? (isDark ? AppColors.gold : _HomePalette.primary)
                      : headingColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              _PrayerClock(
                prayer: prayer,
                numberStyle: TextStyle(
                  color: isNext
                      ? (isDark
                            ? AppColors.darkOnSurface
                            : _HomePalette.primary)
                      : mutedColor,
                  fontSize: 10.5,
                  fontWeight: isNext ? FontWeight.w900 : FontWeight.w700,
                ),
                periodStyle: TextStyle(
                  color: isNext
                      ? (isDark
                            ? AppColors.darkOnSurface
                            : _HomePalette.primary)
                      : mutedColor,
                  fontSize: 8.5,
                  fontWeight: isNext ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Feature shortcuts
// ─────────────────────────────────────────────────────────────

class _ServicesGrid extends StatelessWidget {
  const _ServicesGrid({required this.onTap});

  final ValueChanged<String> onTap;

  static const _items = <({String title, IconData icon, String route})>[
    (title: 'القرآن', icon: Icons.menu_book_rounded, route: AppRoutes.quran),
    (title: 'الأذكار', icon: Icons.spa_outlined, route: AppRoutes.adhkar),
    (title: 'القبلة', icon: Icons.explore_outlined, route: AppRoutes.prayer),
    (title: 'جاهد نفسك', icon: Icons.flag_outlined, route: AppRoutes.journey),
    (title: 'السبحة', icon: Icons.toll_outlined, route: AppRoutes.goodDeeds),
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
    padding: EdgeInsets.zero,
    itemCount: _items.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 4,
      crossAxisSpacing: 8,
      mainAxisSpacing: 12,
      mainAxisExtent: 84,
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
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(
                    alpha: theme.brightness == Brightness.dark ? .20 : .07,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 24, color: scheme.primary),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PatternedHomeCard extends StatelessWidget {
  const _PatternedHomeCard({
    required this.backgroundAsset,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String backgroundAsset;
  final String eyebrow;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDarkTheme = theme.brightness == Brightness.dark;
    final surfaceTint = isDarkTheme ? .9 : .3;

    return Material(
      color: scheme.surface,
      elevation: 1.5,
      shadowColor: _HomePalette.primaryText.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 112,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                backgroundAsset,
                fit: BoxFit.cover,
                alignment: Alignment.centerLeft,
                cacheWidth: 600,
                errorBuilder: (context, error, stackTrace) =>
                    ColoredBox(color: scheme.surface),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      scheme.surface.withValues(alpha: surfaceTint),
                      scheme.surface.withValues(alpha: isDarkTheme ? .96 : .86),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: .65),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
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

class _HomeSectionHeading extends StatelessWidget {
  const _HomeSectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.onSurface,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _SelfDisciplineCard extends StatelessWidget {
  const _SelfDisciplineCard({required this.isActive, required this.onTap});

  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: _HomePalette.primary,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 190,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                AppAssets.homeMusicChoice,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: 1000,
                errorBuilder: (context, error, stackTrace) =>
                    const ColoredBox(color: _HomePalette.primary),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: .5,
                  heightFactor: 1,
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Transform.translate(
                            offset: const Offset(0, -4),
                            child: Text(
                              'جاهد نفسك',
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: _HomePalette.gold,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'كل اختيار للقرآن انتصار',
                            textAlign: TextAlign.right,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'لو اشتغلت أغنية، هنبعتلك تنبيه تبدّلها بالقرآن. جزاك الله خيرًا على مجاهدتك.',
                            textAlign: TextAlign.right,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.white.withValues(alpha: .92),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _HomePalette.gold,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              isActive ? 'التحدّي مفعّل' : 'فعّل التحدّي الآن',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: _HomePalette.primaryText,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyQuoteCard extends StatelessWidget {
  const _DailyQuoteCard({
    required this.hadith,
    required this.onTap,
    this.loading = false,
    this.error,
  });

  final Hadith? hadith;
  final VoidCallback onTap;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final h = hadith;

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(21),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              AppAssets.adhkarPattern,
              fit: BoxFit.cover,
              alignment: Alignment.centerLeft,
            ),
          ),
          Positioned.fill(
            child: ColoredBox(
              color: scheme.surface.withValues(
                alpha: theme.brightness == Brightness.dark ? .89 : .79,
              ),
            ),
          ),
          InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: _HomePalette.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'حديث اليوم',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (h != null) ...[
                        Text(
                          h.book.name,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ] else ...[
                        Text(
                          'جديد كل يوم',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 1,
                    color: _HomePalette.gold.withValues(alpha: .8),
                  ),
                  const SizedBox(height: 12),
                  // Loading state
                  if (loading) ...[
                    const Center(
                      child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ] else if (error != null) ...[
                    // Error state
                    Text(
                      'تعذّر تحميل الحديث',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else if (h != null) ...[
                    // Success state
                    HafsText(
                      h.text,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        height: 1.75,
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            h.source,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'نسخ',
                          child: IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: '${h.text}\n\n${h.source}'),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم النسخ')),
                              );
                            },
                          ),
                        ),
                        Tooltip(
                          message: 'مشاركة',
                          child: IconButton(
                            icon: const Icon(Icons.share_outlined, size: 16),
                            onPressed: () async {
                              final box =
                                  context.findRenderObject() as RenderBox?;
                              final origin = box != null && box.hasSize
                                  ? box.localToGlobal(Offset.zero) & box.size
                                  : null;
                              try {
                                await SharePlus.instance.share(
                                  ShareParams(
                                    title: 'حديث نبوي',
                                    text: '${h.text}\n\n${h.source}',
                                    sharePositionOrigin: origin,
                                  ),
                                );
                              } catch (_) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تعذرت المشاركة الآن'),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    // Null/placeholder state
                    const Text(
                      'سيظهر الحديث عند فتح الميزة',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
