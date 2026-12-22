import 'package:flutter/material.dart';

Future<bool> showRoutineNotificationPermissionSheet(
  BuildContext context,
) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (sheetContext) {
      final scheme = Theme.of(sheetContext).colorScheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  size: 30,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'اسمح لمجاهد يذكّرك بروتينك',
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                'عشان نرسل تذكيرًا هادئًا في وقت وردك المعتاد بعد ما نتعلم نمطك.',
                textDirection: TextDirection.rtl,
                style: TextStyle(height: 1.65, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              _PermissionPoint(
                icon: Icons.auto_awesome_rounded,
                text: 'نتعلم من إكمال جلساتك فقط، من غير تتبع أو أسئلة.',
              ),
              _PermissionPoint(
                icon: Icons.notifications_none_rounded,
                text: 'ثلاثة تذكيرات روتين كحد أقصى يوميًا.',
              ),
              _PermissionPoint(
                icon: Icons.nightlight_outlined,
                text: 'لا نزعجك في ساعات الهدوء أو وقت الصلاة.',
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => Navigator.of(sheetContext).pop(true),
                icon: const Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(Icons.arrow_back_rounded),
                ),
                label: const Text('اسمح بالإشعارات'),
              ),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(false),
                child: const Text('ليس الآن'),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

class _PermissionPoint extends StatelessWidget {
  const _PermissionPoint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 19, color: scheme.primary),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              textDirection: TextDirection.rtl,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
