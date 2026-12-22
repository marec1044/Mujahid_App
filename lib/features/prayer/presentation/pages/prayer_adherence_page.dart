import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/navigation/app_back_navigation.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../data/prayer_tracker.dart';
import '../widgets/commitment_percentage_card.dart';

enum _Period { week, month, year }

class PrayerAdherencePage extends StatefulWidget {
  const PrayerAdherencePage({super.key});

  @override
  State<PrayerAdherencePage> createState() => _PrayerAdherencePageState();
}

class _PrayerAdherencePageState extends State<PrayerAdherencePage> {
  _Period _period = _Period.week;
  DateTime _start = DateTime.now();
  DateTime _referenceDate = DateUtils.dateOnly(DateTime.now());
  List<int> _dailyCounts = const [];
  bool _loading = true;
  int _loadGeneration = 0;

  static const _weekdays = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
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
  void initState() {
    super.initState();
    _selectPeriod(_Period.week, initial: true);
  }

  DateTime _firstDay(_Period period) {
    final now = _referenceDate;
    return switch (period) {
      _Period.week => DateTime(
        now.year,
        now.month,
        now.day - ((now.weekday + 1) % 7),
      ),
      _Period.month => DateTime(now.year, now.month),
      _Period.year => DateTime(now.year),
    };
  }

  int _daysIn(_Period period, DateTime start) {
    return switch (period) {
      // Load the whole selected period so the range and calendar always show
      // every day in chronological order, including days after today.
      _Period.week => 7,
      _Period.month => DateTime(start.year, start.month + 1, 0).day,
      _Period.year => DateTime(
        start.year + 1,
      ).difference(DateTime(start.year)).inDays,
    };
  }

  Future<void> _selectPeriod(_Period period, {bool initial = false}) async {
    final start = _firstDay(period);
    final generation = ++_loadGeneration;
    if (initial) {
      _start = start;
    } else {
      setState(() {
        _period = period;
        _start = start;
        _loading = true;
      });
    }
    final counts = await PrayerTracker.loadDailyCounts(
      start,
      _daysIn(period, start),
    );
    if (generation != _loadGeneration) return;
    if (!mounted) return;
    setState(() {
      _period = period;
      _start = start;
      _dailyCounts = counts;
      _loading = false;
    });
  }

  Future<void> _movePeriod(int delta) async {
    final date = _referenceDate;
    setState(() {
      _referenceDate = switch (_period) {
        _Period.week => date.add(Duration(days: 7 * delta)),
        _Period.month => DateTime(date.year, date.month + delta, 1),
        _Period.year => DateTime(date.year + delta, date.month, 1),
      };
    });
    await _selectPeriod(_period);
  }

  int get _completed => _dailyCounts.fold<int>(0, (sum, count) => sum + count);
  int get _possible => _dailyCounts.length * 5;
  double get _progress => _possible == 0 ? 0 : _completed / _possible;
  int get _streak {
    var count = 0;
    var index = DateUtils.dateOnly(DateTime.now()).difference(_start).inDays;
    if (index < 0) return 0;
    if (index >= _dailyCounts.length) index = _dailyCounts.length - 1;
    if (index >= 0 && _dailyCounts[index] == 0) index--;
    for (var i = index; i >= 0; i--) {
      if (_dailyCounts[i] == 0) break;
      count++;
    }
    return count;
  }

  String get _periodName => switch (_period) {
    _Period.week => 'الأسبوع',
    _Period.month => 'الشهر',
    _Period.year => 'السنة',
  };

  String _periodRange() {
    switch (_period) {
      case _Period.week:
        final end = _start.add(const Duration(days: 6));
        final startText =
            '${_start.day} ${_months[_start.month - 1]} ${_start.year}';
        final endText = '${end.day} ${_months[end.month - 1]} ${end.year}';
        return 'من $startText إلى $endText';
      case _Period.month:
        return '${_months[_start.month - 1]} ${_start.year}';
      case _Period.year:
        return '${_start.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).copyWith(
      textTheme: Theme.of(
        context,
      ).textTheme.apply(fontFamily: 'IBMPlexSansArabic'),
      colorScheme: Theme.of(context).colorScheme.copyWith(
        onSurface: Theme.of(context).brightness == Brightness.dark
            ? AppColors.white
            : AppColors.darkText,
        onSurfaceVariant: Theme.of(context).brightness == Brightness.dark
            ? AppColors.white
            : AppColors.secondaryText,
      ),
    );
    return Scaffold(
      backgroundColor: _pageBackground(theme),
      bottomNavigationBar: MujahidBottomNavigationBar(
        currentDestination: null,
        onDestinationSelected: (destination) {
          final route = switch (destination) {
            MujahidDestination.home => AppRoutes.home,
            MujahidDestination.settings => AppRoutes.settings,
            MujahidDestination.prayer => AppRoutes.prayer,
            MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
            MujahidDestination.ai => AppRoutes.aiAssistant,
            MujahidDestination.quran => AppRoutes.quran,
          };
          context.go(route);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _header(theme)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              sliver: SliverList.list(
                children: [
                  _periodPicker(theme),
                  const SizedBox(height: 12),
                  _periodNavigator(theme),
                  const SizedBox(height: 14),
                  _summaryCard(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _stat(
                          theme,
                          Icons.local_fire_department_rounded,
                          '$_streak',
                          'يوم متتالي',
                          gold: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _stat(
                          theme,
                          Icons.check_circle_outline_rounded,
                          '$_completed / $_possible',
                          'صلاة في $_periodName',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _detailCard(theme),
                  const SizedBox(height: 14),
                  _encouragementCard(theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(ThemeData theme) => SizedBox(
    height: 248,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            AppColors.primary.withValues(
              alpha: theme.brightness == Brightness.dark ? .16 : .28,
            ),
            BlendMode.srcATop,
          ),
          child: Image.asset(
            'assets/images/features/prayer/prayer_header.jpg',
            fit: BoxFit.cover,
            alignment: const Alignment(0, -.32),
            errorBuilder: (context, error, stack) =>
                ColoredBox(color: _pageBackground(theme)),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.brightness == Brightness.dark
                    ? AppColors.primary.withValues(alpha: .30)
                    : AppColors.primary.withValues(alpha: .62),
                theme.brightness == Brightness.dark
                    ? AppColors.primary.withValues(alpha: .96)
                    : AppColors.white.withValues(alpha: .94),
              ],
              stops: const [.20, 1],
            ),
          ),
        ),
        Positioned(
          top: 5,
          left: 8,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: IconButton(
              tooltip: 'العودة إلى مواقيت الصلاة',
              onPressed: () =>
                  appBack(context, fallbackLocation: AppRoutes.prayer),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.white,
              ),
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, .38),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'الالتزام بالصلاة',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.white,
                  shadows: const [
                    Shadow(color: Color(0x99000000), blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: .66),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.gold, width: 1),
                ),
                child: Text(
                  'متابعة صلاتك خطوة نحو القرب من الله',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _periodPicker(ThemeData theme) => Row(
    children:
        [
          (_Period.week, 'أسبوع', Icons.calendar_today_outlined),
          (_Period.month, 'شهر', Icons.calendar_month_outlined),
          (_Period.year, 'سنة', Icons.bar_chart_rounded),
        ].map((entry) {
          final selected = _period == entry.$1;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(
                  color: selected ? _accent(theme) : _cardColor(theme),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.shadow.withValues(alpha: .12),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _selectPeriod(entry.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              entry.$3,
                              size: 19,
                              color: selected
                                  ? AppColors.white
                                  : _accent(theme),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              entry.$2,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: selected
                                    ? AppColors.white
                                    : theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
  );

  Widget _periodNavigator(ThemeData theme) => Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      children: [
        _roundArrow(theme, Icons.chevron_left_rounded, () => _movePeriod(-1)),
        const SizedBox(width: 9),
        Expanded(
          child: _card(
            theme,
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _pickReferenceDate,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      color: _accent(theme),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _periodRange(),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        _roundArrow(theme, Icons.chevron_right_rounded, () => _movePeriod(1)),
      ],
    ),
  );

  Widget _roundArrow(ThemeData theme, IconData icon, VoidCallback onTap) =>
      Material(
        color: _cardColor(theme),
        shape: const CircleBorder(),
        elevation: 1,
        child: IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onTap,
          icon: Icon(icon, color: _accent(theme)),
        ),
      );

  Future<void> _pickReferenceDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _referenceDate.isAfter(today) ? today : _referenceDate,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: 'تحديد يوم لمراجعة سجل الالتزام',
    );
    if (picked == null || !mounted) return;
    setState(() => _referenceDate = DateUtils.dateOnly(picked));
    await _selectPeriod(_period);
  }

  Widget _summaryCard() => CommitmentPercentageCard(
    progress: _progress,
    loading: _loading,
    progressKey: ValueKey((_period, _start)),
  );
  Widget _detailCard(ThemeData theme) => _card(
    theme,
    Padding(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, color: _accent(theme)),
              const SizedBox(width: 8),
              Text(
                'تفصيل $_periodName',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else
            switch (_period) {
              _Period.week => _weekDetail(theme),
              _Period.month => _monthDetail(theme),
              _Period.year => _yearDetail(theme),
            },
        ],
      ),
    ),
  );

  Widget _weekDetail(ThemeData theme) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: List.generate(7, (index) {
      final date = _start.add(Duration(days: index));
      final count = index < _dailyCounts.length ? _dailyCounts[index] : 0;
      final today = DateUtils.isSameDay(date, DateTime.now());
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: today ? _accent(theme) : _cardColor(theme),
              border: today
                  ? Border.all(color: AppColors.gold, width: 1.4)
                  : null,
              borderRadius: BorderRadius.circular(11),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.shadow.withValues(alpha: .07),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  _weekdays[index],
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: today ? AppColors.white : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${date.day}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: today ? AppColors.white : null,
                  ),
                ),
                const SizedBox(height: 5),
                Icon(
                  count == 5
                      ? Icons.check_circle_rounded
                      : count > 0
                      ? Icons.radio_button_checked_rounded
                      : Icons.circle_outlined,
                  size: 17,
                  color: today
                      ? AppColors.white
                      : (count == 0
                            ? theme.colorScheme.outline
                            : _accent(theme)),
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );

  Widget _monthDetail(ThemeData theme) {
    final firstWeekdayOffset = (_start.weekday + 1) % 7;
    final itemCount = firstWeekdayOffset + _dailyCounts.length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          Row(
            children: _weekdays
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 7),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: itemCount,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
            ),
            itemBuilder: (context, i) {
              if (i < firstWeekdayOffset) return const SizedBox.shrink();
              final dayIndex = i - firstWeekdayOffset;
              final count = _dailyCounts[dayIndex];
              final date = _start.add(Duration(days: dayIndex));
              final selected = DateUtils.isSameDay(date, _referenceDate);
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () async {
                    setState(() => _referenceDate = date);
                    await _selectPeriod(_period);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: count == 5
                          ? _accent(theme).withValues(alpha: .18)
                          : count > 0
                          ? AppColors.gold.withValues(alpha: .15)
                          : _cardColor(theme),
                      borderRadius: BorderRadius.circular(9),
                      border: selected
                          ? Border.all(color: AppColors.gold, width: 2)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${dayIndex + 1}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(
                theme,
                _accent(theme).withValues(alpha: .6),
                '٥ صلوات',
              ),
              const SizedBox(width: 15),
              _legendDot(theme, AppColors.gold, 'بعض الصلوات'),
              const SizedBox(width: 15),
              _legendDot(theme, theme.colorScheme.outline, 'لا يوجد تسجيل'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _yearDetail(ThemeData theme) => Column(
    children: List.generate(12, (monthIndex) {
      final start = DateTime(_start.year, monthIndex + 1);
      final days = DateTime(_start.year, monthIndex + 2, 0).day;
      final firstIndex = start.difference(_start).inDays;
      final futureMonth = start.isAfter(DateUtils.dateOnly(DateTime.now()));
      final monthCounts = _dailyCounts.skip(firstIndex).take(days).toList();
      final completed = monthCounts.fold<int>(0, (sum, count) => sum + count);
      final possible = monthCounts.length * 5;
      final ratio = possible == 0 ? 0.0 : completed / possible;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 65,
              child: Text(
                _months[monthIndex],
                style: theme.textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: futureMonth
                  ? const SizedBox(height: 9)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 9,
                        backgroundColor: _cardColor(theme),
                        color: _accent(theme),
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 38,
              child: Text(
                futureMonth ? '—' : '${(ratio * 100).round()}%',
                textAlign: TextAlign.end,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }),
  );

  Widget _legendDot(ThemeData theme, Color color, String label) => Row(
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(label, style: theme.textTheme.labelSmall?.copyWith(fontSize: 9)),
    ],
  );

  Widget _stat(
    ThemeData theme,
    IconData icon,
    String value,
    String label, {
    bool gold = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
    decoration: BoxDecoration(
      color: gold && theme.brightness == Brightness.light
          ? const Color(0xFFF4EADB)
          : (!gold && theme.brightness == Brightness.light
                ? const Color(0xFFE5F1EC)
                : _cardColor(theme)),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(
        color: (gold ? AppColors.gold : _accent(theme)).withValues(alpha: .20),
      ),
      boxShadow: [
        BoxShadow(
          color: theme.colorScheme.shadow.withValues(alpha: .12),
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Row(
      children: [
        Icon(icon, color: gold ? AppColors.gold : _accent(theme), size: 23),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _encouragementCard(ThemeData theme) => Container(
    height: 124,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: AppColors.gold.withValues(alpha: .35)),
      boxShadow: [
        BoxShadow(
          color: theme.colorScheme.shadow.withValues(alpha: .14),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/features/prayer/adherence_banner.jpg',
          fit: BoxFit.cover,
          cacheWidth: 1000,
          errorBuilder: (_, _, _) => ColoredBox(color: _cardColor(theme)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                AppColors.primary.withValues(alpha: .02),
                AppColors.primary.withValues(alpha: .30),
                AppColors.primary.withValues(alpha: .94),
              ],
              stops: const [0, .34, 1],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: .58,
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 20, left: 6),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.format_quote_rounded,
                      color: AppColors.gold,
                      size: 24,
                    ),
                    Text(
                      'كل يوم خطوة جديدة نحو المواظبة',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'فالصلاة عماد حياتك',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      width: 82,
                      height: 2,
                      margin: const EdgeInsets.only(top: 5),
                      color: AppColors.gold,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _card(ThemeData theme, Widget child) => Container(
    decoration: BoxDecoration(
      color: _cardColor(theme),
      borderRadius: BorderRadius.circular(19),
      border: Border.all(
        color: theme.colorScheme.outlineVariant.withValues(alpha: .6),
      ),
      boxShadow: [
        BoxShadow(
          color: theme.colorScheme.shadow.withValues(alpha: .05),
          blurRadius: 18,
          offset: const Offset(0, 7),
        ),
      ],
    ),
    child: child,
  );

  Color _accent(ThemeData theme) =>
      theme.brightness == Brightness.dark ? AppColors.gold : AppColors.primary;

  Color _cardColor(ThemeData theme) => theme.brightness == Brightness.dark
      ? AppColors.cardTeal
      : AppColors.white;

  Color _pageBackground(ThemeData theme) =>
      theme.brightness == Brightness.dark ? AppColors.primary : AppColors.white;
}
