import 'package:flutter/material.dart';
import '../state/adhkar_schedule_store.dart';
import '../../../../shared/widgets/app_page_chrome.dart';

class AdhkarScheduleControls extends StatelessWidget {
  const AdhkarScheduleControls({super.key, required this.store});
  final AdhkarScheduleStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إشعارات الأذكار العامة'),
                  subtitle: const Text('أذكار متنوعة خلال الفترة التي تختارها'),
                  value: store.generalEnabled,
                  onChanged: store.busy || !store.isLoaded
                      ? null
                      : store.setGeneralEnabled,
                ),
                if (store.generalEnabled) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    key: ValueKey(store.intervalMinutes),
                    initialValue: store.intervalMinutes,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'كثافة الإشعارات',
                      prefixIcon: const Icon(Icons.graphic_eq_rounded),
                      filled: true,
                      fillColor: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.35,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: scheme.outlineVariant),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: scheme.outlineVariant),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: scheme.primary,
                          width: 1.4,
                        ),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 90, child: Text('نادر')),
                      DropdownMenuItem(value: 30, child: Text('عادي')),
                      DropdownMenuItem(value: 10, child: Text('عالي')),
                    ],
                    onChanged: store.busy
                        ? null
                        : (value) {
                            if (value != null) store.setIntervalMinutes(value);
                          },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'الإشعارات تشتغل أثناء النهار وتتوقف تلقائيًا في وضع الهدوء من ١١ مساءً حتى ٧ صباحًا.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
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
                  value: store.enabled,
                  onChanged: store.busy || !store.isLoaded
                      ? null
                      : store.setEnabled,
                ),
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
