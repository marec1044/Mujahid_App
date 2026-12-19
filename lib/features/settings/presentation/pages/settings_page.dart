import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:share_plus/share_plus.dart';

import 'package:mujahid/features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'package:mujahid/features/adhkar/presentation/widgets/adhkar_schedule_controls.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/theme_controller.dart';
import '../../../../shared/widgets/feature_page_shell.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../../auth/data/datasources/firebase_auth_datasource.dart';
import '../../../auth/data/repositories/auth_repository_impl.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/presentation/widgets/auth_user_builder.dart';
import '../../../intelligent_reminders/presentation/widgets/intelligent_reminders_settings_tile.dart';
import '../../../prayer/data/prayer_reminder_settings.dart';
import '../widgets/user_account_section.dart';

/// Account, appearance, reminder, and session settings.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.authRepository});

  /// Injectable for widget tests; production builds the Firebase repository.
  final AuthRepository? authRepository;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _isSigningOut = false;
  late final AuthRepository _authRepository =
      widget.authRepository ??
      AuthRepositoryImpl(
        dataSource: FirebaseAuthDataSource(
          firebaseAuth: FirebaseAuth.instance,
          googleSignIn: GoogleSignIn.instance,
        ),
      );

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تسجيل الخروج؟'),
        content: const Text(
          'سيتم تسجيل الخروج من هذا الجهاز، ويمكنك العودة في أي وقت بحسابك.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isSigningOut = true);
    try {
      await _authRepository.logout();
      if (mounted) context.go(AppRoutes.login);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('تعذّر تسجيل الخروج: $error')));
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  Future<void> _shareApp() async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    const text = 'مُجاهد — تطبيق الأذكار والصلاة والقرآن';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: 'مشاركة التطبيق',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تعذّر فتح نافذة المشاركة')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FeaturePageShell(
      currentDestination: MujahidDestination.settings,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                const _SettingsHeader(),
                const SizedBox(height: 18),
                AuthUserBuilder(
                  repository: _authRepository,
                  builder: (context, user) => UserAccountSection(user: user),
                ),
                const SizedBox(height: 12),
                _SettingsCard(
                  title: 'مظهر التطبيق',
                  subtitle: 'اختَر المظهر الأنسب لقراءتك',
                  icon: Icons.palette_outlined,
                  child: ValueListenableBuilder<ThemeMode>(
                    valueListenable: AppThemeController.mode,
                    builder: (context, mode, _) => SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        mode == ThemeMode.dark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                      ),
                      title: Text(
                        mode == ThemeMode.dark
                            ? 'الوضع الداكن'
                            : 'الوضع الفاتح',
                      ),
                      subtitle: const Text(
                        'يمكن تغييره من أيقونة المظهر أيضًا',
                      ),
                      value: mode == ThemeMode.dark,
                      onChanged: (_) => AppThemeController.toggleFrom(
                        mode == ThemeMode.dark
                            ? Brightness.dark
                            : Brightness.light,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _NotificationsCenter(),
                const SizedBox(height: 12),
                _ShareAppCard(onShare: _shareApp),
                const SizedBox(height: 12),
                _SettingsCard(
                  title: 'الحساب',
                  subtitle: 'إدارة جلسة الحساب على هذا الجهاز',
                  icon: Icons.manage_accounts_outlined,
                  child: OutlinedButton.icon(
                    onPressed: _isSigningOut ? null : _signOut,
                    icon: _isSigningOut
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout_rounded),
                    label: Text(
                      _isSigningOut ? 'جارٍ تسجيل الخروج…' : 'تسجيل الخروج',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: schemeError(context),
                      side: BorderSide(color: schemeError(context)),
                    ),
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

class _NotificationsCenter extends StatefulWidget {
  const _NotificationsCenter();

  @override
  State<_NotificationsCenter> createState() => _NotificationsCenterState();
}

class _NotificationsCenterState extends State<_NotificationsCenter> {
  @override
  void initState() {
    super.initState();
    AdhkarScheduleStore.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsCard(
      title: 'مركز الإشعارات',
      subtitle: 'كل الإشعارات في مكان واحد',
      icon: Icons.notifications_active_outlined,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const IntelligentRemindersSettingsTile(),
          const SizedBox(height: 12),
          const _AdhanSettingsCard(),
          const SizedBox(height: 12),
          AdhkarScheduleControls(store: AdhkarScheduleStore.instance),
        ],
      ),
    );
  }
}

class _ShareAppCard extends StatelessWidget {
  const _ShareAppCard({required this.onShare});

  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _SettingsCard(
      title: 'مشاركة التطبيق',
      subtitle: 'شارك التطبيق مع أصدقائك',
      icon: Icons.share_outlined,
      child: OutlinedButton.icon(
        onPressed: onShare,
        icon: const Icon(Icons.share_outlined),
        label: const Text('مشاركة التطبيق'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary),
        ),
      ),
    );
  }
}

class _AdhanSettingsCard extends StatefulWidget {
  const _AdhanSettingsCard();

  @override
  State<_AdhanSettingsCard> createState() => _AdhanSettingsCardState();
}

class _AdhanSettingsCardState extends State<_AdhanSettingsCard> {
  static const _voices = <(String, String)>[
    ('abdulbasit', 'عبدالباسط عبدالصمد'),
    ('abdulbasit_2', 'عبدالباسط عبدالصمد · تسجيل ٢'),
    ('mishary', 'مشاري العفاسي'),
    ('nasser', 'ناصر القطامي'),
    ('minshawi', 'محمد صديق المنشاوي'),
    ('hussary', 'محمود خليل الحصري · أذان القاهرة، مصر'),
    ('refaat', 'محمد رفعت · أذان القاهرة، مصر'),
    ('naqshabandi', 'سيد النقشبندي'),
    ('muhammad_ramadan', 'محمد رمضان سعد · أذان الحرم المكي السعودي'),
    ('haram_makki_saudi', 'أذان الحرم المكي السعودي'),
  ];

  PrayerReminderSettings? _settings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await PrayerReminderSettings.load();
    if (mounted) setState(() => _settings = settings);
  }

  Future<void> _save(PrayerReminderSettings settings) async {
    setState(() => _settings = settings);
    await settings.save();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = _settings;
    return _SettingsCard(
      title: 'صوت الأذان',
      subtitle: 'نفس إعدادات الأذان المستخدمة في صفحة الصلاة',
      icon: Icons.volume_up_outlined,
      child: settings == null
          ? const SizedBox(
              height: 54,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: ValueKey(settings.defaultMuadhdhinId),
                  isExpanded: true,
                  initialValue:
                      _voices.any(
                        (voice) => voice.$1 == settings.defaultMuadhdhinId,
                      )
                      ? settings.defaultMuadhdhinId
                      : _voices.first.$1,
                  decoration: InputDecoration(
                    labelText: 'المؤذن الافتراضي',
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
                      borderSide: BorderSide(color: scheme.primary, width: 1.4),
                    ),
                  ),
                  items: [
                    for (final voice in _voices)
                      DropdownMenuItem(value: voice.$1, child: Text(voice.$2)),
                  ],
                  onChanged: (voiceId) {
                    if (voiceId == null) return;
                    // Keep per-prayer voices the user picked explicitly; only
                    // prayers still following the old default move with it.
                    final previousDefault = settings.defaultMuadhdhinId;
                    final voices = [
                      for (final id in settings.muadhdhinIdsByPrayer)
                        id == previousDefault ? voiceId : id,
                    ];
                    _save(
                      settings.copyWith(
                        defaultMuadhdhinId: voiceId,
                        muadhdhinIdsByPrayer: voices,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.volume_down_rounded),
                    Expanded(
                      child: Slider(
                        value: settings.volumePercent.toDouble(),
                        min: 0,
                        max: 100,
                        divisions: 100,
                        label: '${settings.volumePercent}%',
                        onChanged: (value) {
                          final current = _settings;
                          if (current == null) return;
                          setState(
                            () => _settings = current.copyWith(
                              volumePercent: value.round(),
                            ),
                          );
                        },
                        onChangeEnd: (value) {
                          final current = _settings;
                          if (current != null) _save(current);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 42,
                      child: Text('${settings.volumePercent}%'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'يتم تطبيق الصوت والمستوى على تذكيرات الصلاة القادمة.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
    );
  }
}

Color schemeError(BuildContext context) => Theme.of(context).colorScheme.error;

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Divider(color: scheme.outlineVariant.withValues(alpha: .45)),
          child,
        ],
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(Icons.settings_rounded, color: scheme.onPrimaryContainer),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الإعدادات',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'معلومات حسابك الأساسية',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
