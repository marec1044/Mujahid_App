import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../shared/widgets/feature_page_shell.dart';
import '../../../../shared/widgets/mujahid_bottom_navigation_bar.dart';
import '../../../auth/data/datasources/firebase_auth_datasource.dart';
import '../../../auth/data/repositories/auth_repository_impl.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/presentation/widgets/auth_user_builder.dart';
import '../../../intelligent_reminders/presentation/widgets/intelligent_reminders_settings_tile.dart';
import '../widgets/user_account_section.dart';

/// Settings now only shows the signed-in account. Editing and sign-out are
/// intentionally absent; Home already owns sign-out.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.authRepository});

  /// Injectable for widget tests; production builds the Firebase repository.
  final AuthRepository? authRepository;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final AuthRepository _authRepository =
      widget.authRepository ??
      AuthRepositoryImpl(
        dataSource: FirebaseAuthDataSource(
          firebaseAuth: FirebaseAuth.instance,
          googleSignIn: GoogleSignIn.instance,
        ),
      );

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
                const IntelligentRemindersSettingsTile(),
              ],
            ),
          ),
        ),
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
