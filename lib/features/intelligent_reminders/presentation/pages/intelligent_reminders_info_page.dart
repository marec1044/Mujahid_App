import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/navigation/app_back_navigation.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../data/local/routine_settings_store.dart';
import '../../../../core/notifications/routine_notification_scheduler.dart';
import '../../domain/entities/routine_activity_type.dart';
import '../../domain/entities/routine_pattern.dart';
import '../../domain/use_cases/get_routine_patterns.dart';
import '../state/routine_enable_controller.dart';
import '../widgets/routine_notification_permission_sheet.dart';

class IntelligentRemindersInfoPage extends StatefulWidget {
  const IntelligentRemindersInfoPage({super.key});

  @override
  State<IntelligentRemindersInfoPage> createState() =>
      _IntelligentRemindersInfoPageState();
}

class _IntelligentRemindersInfoPageState
    extends State<IntelligentRemindersInfoPage>
    with WidgetsBindingObserver {
  static const _logPrefix = '[RoutineReminders]';

  final _settings = RoutineSettingsStore.instance;
  final _patternsLoader = GetRoutinePatterns();
  final _controller = RoutineEnableController();
  late Future<List<RoutinePattern>> _patterns;

  Future<void> _toggle(bool value) async {
    debugPrint('$_logPrefix toggle changed: value=$value source=info_page');
    if (_controller.isBusy) {
      debugPrint('$_logPrefix toggle ignored: enable flow already in progress');
      return;
    }
    if (!value) {
      await _controller.disable();
      _reloadPatterns();
      return;
    }
    if (!mounted) return;
    final accepted = await showRoutineNotificationPermissionSheet(context);
    debugPrint('$_logPrefix bottom sheet result: $accepted');
    if (!accepted) {
      debugPrint('$_logPrefix permission sheet dismissed without enabling');
      return;
    }
    final outcome = await _controller.startEnable();
    debugPrint('$_logPrefix enable flow result: $outcome');
    if (!mounted) return;
    switch (outcome) {
      case RoutineEnableOutcome.awaitingSettings:
        _showSnackBar(
          'اسمح بإشعارات Mujahid من إعدادات الجهاز لإكمال التفعيل.',
        );
      case RoutineEnableOutcome.failed:
        _showSnackBar('تعذّر فتح إعدادات الإشعارات. حاول مرة أخرى.');
      case RoutineEnableOutcome.enabled:
        _reloadPatterns();
      case RoutineEnableOutcome.denied:
      case RoutineEnableOutcome.ignored:
        break;
    }
  }

  Future<void> _handleResume() async {
    final outcome = await _controller.handleAppResumed();
    debugPrint('$_logPrefix resume flow result: $outcome');
    if (!mounted) return;
    switch (outcome) {
      case RoutineEnableOutcome.denied:
        _showSnackBar(
          'لم يتم السماح بالإشعارات، لذلك لم نفعّل تذكيرات الروتين.',
        );
        _reloadPatterns();
      case RoutineEnableOutcome.failed:
        _showSnackBar('تعذّر التحقق من صلاحية الإشعارات. حاول مرة أخرى.');
        _reloadPatterns();
      case RoutineEnableOutcome.enabled:
        _reloadPatterns();
      case RoutineEnableOutcome.awaitingSettings:
      case RoutineEnableOutcome.ignored:
        break;
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _reloadPatterns() {
    if (!mounted) return;
    setState(() {
      _patterns = _patternsLoader();
    });
  }

  Future<void> _openSettingsManually() async {
    debugPrint('$_logPrefix opening settings from info page button');
    final opened = await RoutineNotificationScheduler.instance
        .openNotificationSettings();
    debugPrint('$_logPrefix manual settings open result: $opened');
    if (!opened && mounted) {
      _showSnackBar('تعذّر فتح إعدادات الإشعارات. حاول مرة أخرى.');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings.load();
    _patterns = _patternsLoader();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleAlreadyEnabledFeature();
    });
  }

  Future<void> _handleAlreadyEnabledFeature() async {
    await _settings.load();
    if (!mounted || !_settings.enabled) return;
    final allowed = await RoutineNotificationScheduler.instance
        .areNotificationsEnabled();
    debugPrint(
      '$_logPrefix already-enabled feature permission check: enabled=$allowed',
    );
    if (allowed) return;
    debugPrint(
      '$_logPrefix existing enabled feature has no notification permission: '
      'turning off',
    );
    await _controller.disable();
    _reloadPatterns();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    debugPrint(
      '$_logPrefix app resumed: waitingForNotificationPermission='
      '${_controller.waitingForSettings}',
    );
    if (_controller.waitingForSettings) {
      unawaited(_handleResume());
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _settings,
      builder: (context, _) => FeaturePageShell(
        currentDestination: MujahidDestination.settings,
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Row(
                children: [
                  _RoutineBackButton(onTap: () => appBack(context)),
                  const SizedBox(width: 10),
                  Text(
                    'مجاهد يتعلم روتيني',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _HeroCard(enabled: _settings.enabled),
              const SizedBox(height: 14),
              _InfoCard(
                icon: Icons.auto_awesome_rounded,
                title: 'كيف تعمل الميزة؟',
                body:
                    'مجاهد يلاحظ أوقات إكمالك للأذكار والمسبحة والقراءة من غير ما يسألك أو يتتبعك. بعد ما يظهر نمط واضح، يقترح عليك وردك في وقته المعتاد.',
              ),
              const SizedBox(height: 10),
              FutureBuilder<List<RoutinePattern>>(
                future: _patterns,
                builder: (context, snapshot) => _LearningStatusCard(
                  patterns: snapshot.data,
                  isLoading:
                      snapshot.connectionState == ConnectionState.waiting,
                ),
              ),
              const SizedBox(height: 10),
              _InfoCard(
                icon: Icons.shield_outlined,
                title: 'خصوصيتك أولًا',
                body:
                    'التعلم يتم على جهازك. لا نرسل سجل عاداتك إلى خادم، ولا نسجل كل ضغطة؛ نسجل إكمال الجلسات المهمة فقط.',
              ),
              const SizedBox(height: 10),
              _InfoCard(
                icon: Icons.notifications_none_rounded,
                title: 'إشعارات قليلة وفي وقتها',
                body:
                    'إشعارات الروتين محدودة بثلاثة يوميًا، مع ساعات هدوء من 10:30 مساءً حتى 6 صباحًا، ونؤجلها إذا تعارضت مع وقت الصلاة.',
              ),
              const SizedBox(height: 18),
              SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                value: _settings.enabled,
                onChanged: _toggle,
                title: const Text(
                  'تفعيل مجاهد يتعلم روتيني',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  _settings.enabled ? 'الميزة مفعّلة' : 'الميزة غير مفعّلة',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: _openSettingsManually,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('فتح إعدادات إشعارات الجهاز'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoutineBackButton extends StatelessWidget {
  const _RoutineBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'رجوع',
      child: Material(
        color: isDark
            ? scheme.onSurface.withValues(alpha: 0.06)
            : scheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Icon(
                Icons.arrow_back_rounded,
                size: 18,
                color: isDark ? AppColors.sand : scheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LearningStatusCard extends StatelessWidget {
  const _LearningStatusCard({this.patterns, required this.isLoading});

  final List<RoutinePattern>? patterns;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <RoutineActivityType, RoutinePattern>{
      for (final pattern in patterns ?? const <RoutinePattern>[])
        pattern.activityType: pattern,
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, color: scheme.primary),
              const SizedBox(width: 10),
              const Text(
                'حالة التعلّم',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (isLoading)
            const LinearProgressIndicator(minHeight: 3)
          else
            for (final type in RoutineActivityType.values)
              _TrackRow(pattern: rows[type] ?? _emptyPattern(type)),
        ],
      ),
    );
  }

  static RoutinePattern _emptyPattern(RoutineActivityType type) =>
      RoutinePattern(
        activityType: type,
        activityKey: '',
        anchorMinutes: 0,
        sampleCount: 0,
        distinctDays: 0,
        confidence: 0,
        isEligible: false,
      );
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({required this.pattern});

  final RoutinePattern pattern;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = switch (pattern.activityType) {
      RoutineActivityType.adhkar => 'الأذكار',
      RoutineActivityType.tasbih => 'المسبحة',
      RoutineActivityType.quran => 'القرآن',
    };
    final status = pattern.isEligible
        ? 'اتعلمنا نمطًا واضحًا'
        : '${pattern.sampleCount} من 5 أحداث • ${pattern.distinctDays} من 3 أيام';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            pattern.isEligible
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 19,
            color: pattern.isEligible
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  status,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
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

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primary.withValues(alpha: .78)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule_rounded, size: 42, color: scheme.onPrimary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enabled ? 'مجاهد يتعلم روتيني بهدوء' : 'روتينك بإيدك',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  enabled
                      ? 'هنبدأ نفهم أوقات وردك من استخدامك الطبيعي.'
                      : 'فعّل الميزة لما تحب نبدأ نتعلم مواعيد وردك.',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: scheme.onPrimary.withValues(alpha: .85),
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

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                Text(
                  body,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    height: 1.55,
                    color: scheme.onSurfaceVariant,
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
