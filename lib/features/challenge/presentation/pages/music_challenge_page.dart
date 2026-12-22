import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/navigation/app_back_navigation.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../data/music_detection_platform.dart';

class MusicChallengePage extends StatefulWidget {
  const MusicChallengePage({super.key, this.action});

  final String? action;

  @override
  State<MusicChallengePage> createState() => _MusicChallengePageState();
}

class _MusicChallengePageState extends State<MusicChallengePage>
    with WidgetsBindingObserver {
  static const _surahNames = <String>[
    'الفاتحة',
    'البقرة',
    'آل عمران',
    'النساء',
    'المائدة',
    'الأنعام',
    'الأعراف',
    'الأنفال',
    'التوبة',
    'يونس',
    'هود',
    'يوسف',
    'الرعد',
    'إبراهيم',
    'الحجر',
    'النحل',
    'الإسراء',
    'الكهف',
    'مريم',
    'طه',
    'الأنبياء',
    'الحج',
    'المؤمنون',
    'النور',
    'الفرقان',
    'الشعراء',
    'النمل',
    'القصص',
    'العنكبوت',
    'الروم',
    'لقمان',
    'السجدة',
    'الأحزاب',
    'سبأ',
    'فاطر',
    'يس',
    'الصافات',
    'ص',
    'الزمر',
    'غافر',
    'فصلت',
    'الشورى',
    'الزخرف',
    'الدخان',
    'الجاثية',
    'الأحقاف',
    'محمد',
    'الفتح',
    'الحجرات',
    'ق',
    'الذاريات',
    'الطور',
    'النجم',
    'القمر',
    'الرحمن',
    'الواقعة',
    'الحديد',
    'المجادلة',
    'الحشر',
    'الممتحنة',
    'الصف',
    'الجمعة',
    'المنافقون',
    'التغابن',
    'الطلاق',
    'التحريم',
    'الملك',
    'القلم',
    'الحاقة',
    'المعارج',
    'نوح',
    'الجن',
    'المزمل',
    'المدثر',
    'القيامة',
    'الإنسان',
    'المرسلات',
    'النبأ',
    'النازعات',
    'عبس',
    'التكوير',
    'الانفطار',
    'المطففين',
    'الانشقاق',
    'البروج',
    'الطارق',
    'الأعلى',
    'الغاشية',
    'الفجر',
    'البلد',
    'الشمس',
    'الليل',
    'الضحى',
    'الشرح',
    'التين',
    'العلق',
    'القدر',
    'البينة',
    'الزلزلة',
    'العاديات',
    'القارعة',
    'التكاثر',
    'العصر',
    'الهمزة',
    'الفيل',
    'قريش',
    'الماعون',
    'الكوثر',
    'الكافرون',
    'النصر',
    'المسد',
    'الإخلاص',
    'الفلق',
    'الناس',
  ];

  Map<String, dynamic> _status = const {};
  int _selectedSurah = 1;
  bool _loading = true;
  bool _working = false;
  Set<int> _availableSurahs = const {};

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;
  bool get _hasAccess => _status['hasNotificationAccess'] == true;
  bool get _notificationsAllowed => _status['notificationsAllowed'] == true;
  bool get _isMonitoring => _status['monitoringEnabled'] == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus(playAfterRefresh: widget.action == 'play_quran');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  Future<void> _refreshStatus({bool playAfterRefresh = false}) async {
    if (!_isAndroid) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final status = await MusicDetectionPlatform.getStatus();
      final selected = status['selectedSurah'];
      final available =
          (status['availableSurahs'] as List<dynamic>? ?? const [])
              .map((value) => value is int ? value : int.tryParse('$value'))
              .whereType<int>()
              .toSet();
      if (!mounted) return;
      setState(() {
        _status = status;
        _selectedSurah = selected is int
            ? selected
            : int.tryParse('$selected') ?? 1;
        _availableSurahs = available;
        _loading = false;
      });

      if (status['setupPending'] == true &&
          status['hasNotificationAccess'] == true &&
          status['notificationsAllowed'] == true) {
        await _setMonitoring(true, showMessage: false);
      }
      if (playAfterRefresh) await _tryPlay(_selectedSurah);
    } on PlatformException {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _activate() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      var status = await MusicDetectionPlatform.getStatus();
      if (status['notificationsAllowed'] != true) {
        final granted =
            await MusicDetectionPlatform.requestNotificationPermission();
        if (!granted) {
          _showMessage('اسمح بإشعارات مُجاهد عشان توصلك التنبيهات.');
          await _refreshStatus();
          return;
        }
        status = await MusicDetectionPlatform.getStatus();
      }

      if (status['hasNotificationAccess'] == true) {
        await _setMonitoring(true);
        return;
      }

      await MusicDetectionPlatform.beginSetup();
      await MusicDetectionPlatform.openNotificationAccessSettings();
      _showMessage('فعّل «مُجاهد» من القائمة، وهنكمل التحدّي تلقائيًا.');
    } on PlatformException {
      _showMessage('تعذر فتح إعدادات الرصد على هذا الجهاز.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _setMonitoring(bool enabled, {bool showMessage = true}) async {
    await MusicDetectionPlatform.setMonitoringEnabled(enabled);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('self_discipline_active', enabled);
    if (!mounted) return;
    await _refreshStatus();
    if (showMessage) {
      _showMessage(
        enabled
            ? 'اتفعّل التحدّي! هنفكّرك بلُطف لما يبدأ تشغيل صوت.'
            : 'وقفنا التنبيهات. تقدر ترجعها وقت ما تحب.',
      );
    }
  }

  Future<void> _selectSurah(int number) async {
    setState(() => _selectedSurah = number);
    await MusicDetectionPlatform.selectSurah(number);
  }

  Future<void> _tryPlay(int number) async {
    final available = await MusicDetectionPlatform.playSurah(number);
    if (!mounted) return;
    if (available) {
      _showMessage('بدأ تشغيل سورة ${_surahNames[number - 1]} بدون إنترنت.');
    } else {
      _showMessage(
        'سورة ${_surahNames[number - 1]} هتشتغل أوفلاين أول ما تضيفوا ملف التلاوة.',
      );
    }
    await _refreshStatus();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unsupported = !_isAndroid;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'رجوع',
          onPressed: () =>
              appBack(context, fallbackLocation: AppRoutes.challenge),
          icon: const Directionality(
            textDirection: TextDirection.ltr,
            child: Icon(Icons.arrow_back_rounded),
          ),
        ),
        title: const Text('جاهد نفسك'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: _statusCard(theme, unsupported: unsupported),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'اختار السورة اللي تحب تسمعها',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${_availableSurahs.length} / 114 أوفلاين',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_availableSurahs.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.gold.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Text(
                          'قائمة السور جاهزة، والتلاوات هتتضاف بعدين. أول ما تتحط ملفاتها هنا، هتشتغل من غير إنترنت.',
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ),
                  ),
                SliverList.builder(
                  itemCount: _surahNames.length,
                  itemBuilder: (context, index) {
                    final number = index + 1;
                    final isSelected = number == _selectedSurah;
                    final isAvailable = _availableSurahs.contains(number);
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 3,
                      ),
                      child: Material(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: .08)
                            : theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          onTap: () => _selectSurah(number),
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: isSelected
                                ? AppColors.primary
                                : theme.colorScheme.surfaceContainerHighest,
                            foregroundColor: isSelected
                                ? Colors.white
                                : theme.colorScheme.onSurfaceVariant,
                            child: Text('$number'),
                          ),
                          title: Text(
                            _surahNames[index],
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            isAvailable
                                ? 'متاحة بدون إنترنت'
                                : 'التلاوة هتتوفر لاحقًا',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isAvailable
                                  ? AppColors.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: isAvailable
                                ? 'تشغيل السورة'
                                : 'اختيار السورة',
                            onPressed: () => isAvailable
                                ? _tryPlay(number)
                                : _selectSurah(number),
                            icon: Icon(
                              isAvailable
                                  ? Icons.play_circle_fill_rounded
                                  : Icons.check_circle_outline_rounded,
                              color: isSelected || isAvailable
                                  ? AppColors.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 22)),
              ],
            ),
      bottomNavigationBar: MujahidBottomNavigationBar(
        currentDestination: null,
        onDestinationSelected: (destination) =>
            context.go(switch (destination) {
              MujahidDestination.home => AppRoutes.home,
              MujahidDestination.settings => AppRoutes.settings,
              MujahidDestination.prayer => AppRoutes.prayer,
              MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
              MujahidDestination.ai => AppRoutes.aiAssistant,
              MujahidDestination.quran => AppRoutes.quran,
            }),
      ),
    );
  }

  Widget _statusCard(ThemeData theme, {required bool unsupported}) {
    final ready = _isMonitoring && _hasAccess && _notificationsAllowed;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: .1),
                foregroundColor: AppColors.primary,
                child: const Icon(Icons.headphones_rounded),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unsupported
                          ? 'الرصد متاح على أندرويد'
                          : ready
                          ? 'التحدّي شغّال'
                          : 'خلي اختيارك للقرآن أسهل',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      unsupported
                          ? 'النظام ده ما بيسمحش للتطبيقات برصد تشغيل التطبيقات الأخرى.'
                          : ready
                          ? 'هنبعتلك كلمة لطيفة لما يبدأ تشغيل صوت.'
                          : 'لما يبدأ تشغيل صوت، هيوصلك تنبيه فيه اختيار القرآن.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!unsupported)
                Switch.adaptive(
                  value: ready,
                  onChanged: _working
                      ? null
                      : (value) => value ? _activate() : _setMonitoring(false),
                  activeTrackColor: AppColors.primary,
                ),
            ],
          ),
          if (!unsupported && !ready) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _working ? null : _activate,
              icon: _working
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.notifications_active_outlined),
              label: Text(_hasAccess ? 'تفعيل التحدّي' : 'إعداد التحدّي'),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'الرصد يلاحظ حالة تشغيل الوسائط فقط. أسماء الإشعارات ومحتواها لا تُقرأ أو تُحفظ.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
