import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../data/local/routine_settings_store.dart';
import '../state/routine_enable_controller.dart';
import 'routine_notification_permission_sheet.dart';

class IntelligentRemindersSettingsTile extends StatefulWidget {
  const IntelligentRemindersSettingsTile({super.key});

  @override
  State<IntelligentRemindersSettingsTile> createState() =>
      _IntelligentRemindersSettingsTileState();
}

class _IntelligentRemindersSettingsTileState
    extends State<IntelligentRemindersSettingsTile>
    with WidgetsBindingObserver {
  static const _logPrefix = '[RoutineReminders]';

  final _settings = RoutineSettingsStore.instance;
  final _controller = RoutineEnableController();

  Future<void> _toggle(bool value) async {
    debugPrint('$_logPrefix toggle changed: value=$value source=settings_tile');
    if (_controller.isBusy) {
      debugPrint('$_logPrefix toggle ignored: enable flow already in progress');
      return;
    }
    if (!value) {
      await _controller.disable();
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
      case RoutineEnableOutcome.failed:
        _showSnackBar('تعذّر التحقق من صلاحية الإشعارات. حاول مرة أخرى.');
      case RoutineEnableOutcome.enabled:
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings.load();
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
      builder: (context, _) => Container(
        margin: const EdgeInsets.only(top: 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: .55),
          ),
        ),
        child: ListTile(
          onTap: () => context.push(AppRoutes.intelligentRemindersInfo),
          contentPadding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          leading: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: scheme.onPrimaryContainer,
            ),
          ),
          title: const Text(
            'مجاهد يتعلم روتيني',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            _settings.enabled
                ? 'مجاهد يتعلم أوقات وردك بهدوء'
                : 'تذكيرات ذكية حسب عاداتك',
            textDirection: TextDirection.rtl,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chevron_left_rounded,
                color: scheme.onSurfaceVariant,
                size: 22,
              ),
              const SizedBox(width: 2),
              Switch.adaptive(value: _settings.enabled, onChanged: _toggle),
            ],
          ),
        ),
      ),
    );
  }
}
