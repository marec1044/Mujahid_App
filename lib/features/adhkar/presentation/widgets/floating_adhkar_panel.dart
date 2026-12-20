import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../shared/widgets/app_page_chrome.dart';
import '../../../../shared/utils/arabic_text_formatters.dart';
import '../data/floating_daily_adhkar.dart';
import '../../domain/entities/adhkar_category.dart';
import '../state/adhkar_schedule_store.dart';

class FloatingAdhkarPanel extends StatefulWidget {
  const FloatingAdhkarPanel({
    super.key,
    required this.categories,
    required this.scheduleStore,
  });

  final List<AdhkarCategory> categories;
  final AdhkarScheduleStore scheduleStore;

  @override
  State<FloatingAdhkarPanel> createState() => _FloatingAdhkarPanelState();
}

class _FloatingAdhkarPanelState extends State<FloatingAdhkarPanel>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.example.mujahid/floating_adhkar');
  bool _available = defaultTargetPlatform == TargetPlatform.android;
  bool _hasPermission = false;
  bool _running = false;
  bool _waitingForPermission = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.scheduleStore.addListener(_onScheduleChanged);
    if (!widget.scheduleStore.isLoaded) widget.scheduleStore.load();
    _refreshState();
  }

  void _onScheduleChanged() {
    if (!mounted) return;
    setState(() {
      if (!widget.scheduleStore.generalEnabled) _running = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _refreshState().then((_) {
      if (_waitingForPermission && _hasPermission && mounted) {
        _waitingForPermission = false;
        _startOverlay();
      }
    });
  }

  @override
  void didUpdateWidget(covariant FloatingAdhkarPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scheduleStore != widget.scheduleStore) {
      oldWidget.scheduleStore.removeListener(_onScheduleChanged);
      widget.scheduleStore.addListener(_onScheduleChanged);
    }
    if (oldWidget.categories != widget.categories && _running) {
      _startOverlay();
    }
  }

  Future<void> _refreshState() async {
    if (!_available) return;
    try {
      final values = await Future.wait<Object?>([
        _channel.invokeMethod<bool>('hasOverlayPermission'),
        _channel.invokeMethod<bool>('isRunning'),
      ]);
      if (!mounted) return;
      setState(() {
        _hasPermission = values[0] as bool? ?? false;
        _running = values[1] as bool? ?? false;
      });
    } on MissingPluginException {
      if (mounted) setState(() => _available = false);
    } on PlatformException {
      if (mounted) setState(() => _available = false);
    }
  }

  List<String> _encodedItems() {
    return [
      for (final item in floatingDailyAdhkar)
        jsonEncode({
          'category': 'أذكار يومية',
          'text': normalizeUthmaniSukun(item).trim(),
        }),
    ];
  }

  String get _frequencyLabel => switch (widget.scheduleStore.intervalMinutes) {
    360 => 'كل ٦ ساعات',
    180 => 'كل ٣ ساعات',
    60 => 'كل ساعة',
    15 => 'كل ١٥ دقيقة',
    5 => 'كل ٥ دقائق',
    _ => 'كل ساعة',
  };

  Future<void> _onPressed() async {
    if (!_available || _busy) return;
    if (_running) {
      setState(() => _busy = true);
      try {
        await _channel.invokeMethod<void>('stop');
        if (mounted) setState(() => _running = false);
      } on PlatformException {
        _showMessage('تعذّر إيقاف الذكر العائم الآن');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (!_hasPermission) {
      _waitingForPermission = true;
      try {
        await _channel.invokeMethod<bool>('requestOverlayPermission');
      } on PlatformException {
        _waitingForPermission = false;
        _showMessage('تعذّر فتح إعداد إذن الظهور فوق التطبيقات');
      }
      return;
    }
    await _startOverlay();
  }

  Future<void> _startOverlay() async {
    if (!_available || _busy || floatingDailyAdhkar.isEmpty) return;
    setState(() => _busy = true);
    try {
      if (!widget.scheduleStore.isLoaded) await widget.scheduleStore.load();
      if (!widget.scheduleStore.generalEnabled) {
        await widget.scheduleStore.setGeneralEnabled(true);
      }
      if (!widget.scheduleStore.generalEnabled) {
        _showMessage(
          widget.scheduleStore.error ??
              'فعّلي إشعارات الأذكار العامة لتشغيل الذكر العائم',
        );
        return;
      }
      await _channel.invokeMethod<void>('start', {'items': _encodedItems()});
      if (mounted) setState(() => _running = true);
    } on PlatformException catch (error) {
      _showMessage(
        error.code == 'OVERLAY_PERMISSION_REQUIRED'
            ? 'اسمحي لمجاهد بالظهور فوق التطبيقات أولًا'
            : 'تعذّر تشغيل الذكر العائم الآن',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.scheduleStore.removeListener(_onScheduleChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPageColors.of(context);
    final active = _running;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: active
              ? [const Color(0xFF153D32), const Color(0xFF28634F)]
              : [colors.accentSoft, colors.card],
        ),
        border: Border.all(
          color: active ? const Color(0xFFD6B76A) : colors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: (active ? const Color(0xFF153D32) : colors.accent)
                .withValues(alpha: .09),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active
                  ? Colors.white.withValues(alpha: .12)
                  : colors.accent.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.spa_rounded,
              color: active ? const Color(0xFFF0D994) : colors.accent,
              size: 25,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'أذكار مجاهد العائمة',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: active ? Colors.white : colors.heading,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    active
                        ? 'يظهر الذكر ١٥ ثانية $_frequencyLabel ويختفي'
                        : !_available
                        ? 'متاحة على أجهزة أندرويد'
                        : !widget.scheduleStore.generalEnabled
                        ? 'تعمل على نفس كثافة إشعارات الأذكار العامة'
                        : !_hasPermission
                        ? 'تحتاج إذن الظهور فوق التطبيقات'
                        : 'ذكرٌ عائم $_frequencyLabel بتصميم مجاهد',
                    key: ValueKey((_available, _hasPermission, active)),
                    maxLines: 2,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: active
                          ? Colors.white.withValues(alpha: .76)
                          : colors.muted,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutBack,
              ),
              child: child,
            ),
            child: FilledButton.tonalIcon(
              key: ValueKey(active),
              onPressed: _busy ? null : _onPressed,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    ),
              label: Text(active ? 'إيقاف' : 'تشغيل'),
              style: FilledButton.styleFrom(
                foregroundColor: active
                    ? const Color(0xFF153D32)
                    : colors.onAccent,
                backgroundColor: active
                    ? const Color(0xFFF0D994)
                    : colors.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
