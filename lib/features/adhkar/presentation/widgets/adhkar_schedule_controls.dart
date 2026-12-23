import 'package:flutter/material.dart';
import '../../../../core/notifications/routine_notification_scheduler.dart';
import '../state/adhkar_schedule_store.dart';
import '../../../../shared/widgets/app_page_chrome.dart';

class AdhkarScheduleControls extends StatelessWidget {
  const AdhkarScheduleControls({super.key, required this.store});
  final AdhkarScheduleStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const Text('تنبيه الصلاة على النبي ﷺ'),
                  subtitle: Text(
                    store.salawatEnabled
                        ? 'كل ${store.salawatIntervalMinutes} دقيقة'
                        : 'التنبيه متوقف',
                  ),
                  trailing: const Icon(Icons.tune_rounded),
                  onTap: store.busy || !store.isLoaded
                      ? null
                      : () => showDialog<void>(
                          context: context,
                          builder: (_) => _SalawatSettingsDialog(store: store),
                        ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: store.busy || !store.isLoaded
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            builder: (_) =>
                                _SalawatSettingsDialog(store: store),
                          ),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('إعداد التنبيه'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('أذكار الصباح والمساء'),
                  subtitle: const Text('تذكير يومي بوقت مستقل لكل ورد'),
                  value: store.enabled && store.notificationsAllowed,
                  onChanged: store.busy || !store.isLoaded
                      ? null
                      : store.setEnabled,
                ),
                if (!store.notificationsAllowed) ...[
                  const Text('فعّل الإشعارات لاستقبال تذكير الصباح والمساء.'),
                  TextButton(
                    onPressed: () => RoutineNotificationScheduler.instance
                        .openNotificationSettings(),
                    child: const Text('فتح إعدادات الإشعارات'),
                  ),
                ],
                if (store.hasLegacyPartialSchedule)
                  const Text(
                    'إعدادك السابق يفعّل وردًا واحدًا فقط. تشغيل المفتاح يفعّل الصباح والمساء معًا.',
                  ),
                if (store.enabled || store.hasLegacyPartialSchedule) ...[
                  _timeTile(
                    context,
                    'وقت أذكار الصباح',
                    store.morningTime,
                    store.setMorningTime,
                  ),
                  _timeTile(
                    context,
                    'وقت أذكار المساء',
                    store.eveningTime,
                    store.setEveningTime,
                  ),
                ],
              ],
            ),
          ),
          if (store.busy)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (store.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                store.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Widget _timeTile(
    BuildContext context,
    String label,
    String value,
    Future<void> Function(String) update,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(formatAdhkarTime(value)),
    trailing: const Icon(Icons.schedule_outlined),
    enabled: !store.busy,
    onTap: store.busy
        ? null
        : () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: parseAdhkarTime(value) ?? TimeOfDay.now(),
            );
            if (picked != null) await update(adhkarTimeToHhmm(picked));
          },
  );
}

class _SalawatSettingsDialog extends StatefulWidget {
  const _SalawatSettingsDialog({required this.store});

  final AdhkarScheduleStore store;

  @override
  State<_SalawatSettingsDialog> createState() => _SalawatSettingsDialogState();
}

class _SalawatSettingsDialogState extends State<_SalawatSettingsDialog> {
  late bool _enabled;
  late final TextEditingController _intervalController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _enabled = widget.store.salawatEnabled;
    _intervalController = TextEditingController(
      text: widget.store.salawatIntervalMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _intervalController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final interval = int.tryParse(_intervalController.text);
    if (interval == null || interval < 1 || interval > 1440) return;
    setState(() => _saving = true);
    final saved = await widget.store.saveSalawatSettings(
      enabled: _enabled,
      intervalMinutes: interval,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final interval = int.tryParse(_intervalController.text);
    final intervalInvalid = interval == null || interval < 1 || interval > 1440;
    return AlertDialog(
      title: const Text('إعداد تنبيه الصلاة على النبي ﷺ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل التنبيه'),
              value: _enabled,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _enabled = value),
            ),
            TextField(
              controller: _intervalController,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'التكرار بالدقائق',
                suffixText: 'دقيقة',
                errorText: intervalInvalid ? 'أدخل رقما من ١ إلى ١٤٤٠' : null,
              ),
            ),
            if (widget.store.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  widget.store.error!,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            if (_saving) const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving || intervalInvalid ? null : _save,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
