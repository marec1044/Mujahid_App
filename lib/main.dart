import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app_bootstrap.dart';
import 'app/theme/theme_controller.dart';
import 'core/notifications/adhkar_notification_scheduler.dart';
import 'features/adhkar/presentation/state/adhkar_schedule_store.dart';
import 'app/mujahid_app.dart';
import 'core/database/adhkar_loader.dart';
import 'core/database/app_database.dart';
import 'core/database/quran_loader.dart';
import 'features/adhkar/presentation/state/adhkar_completion_store.dart';
import 'core/notifications/routine_notification_scheduler.dart';
import 'features/intelligent_reminders/data/local/routine_settings_store.dart';
import 'features/intelligent_reminders/domain/use_cases/refresh_routine_reminders.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeController.load();
  AppBootstrap.ready = _initializeApp();
  AppBootstrap.ready.ignore();
  await Future<void>.delayed(const Duration(seconds: 1));
  runApp(const MujahidApp());
}

Future<void> _initializeApp() async {
  await SharedPreferences.getInstance();
  final adhkarSchedule = AdhkarScheduleStore.instance;
  adhkarSchedule.onScheduleChanged = (requestPermission) =>
      AdhkarNotificationScheduler.instance.apply(
        adhkarSchedule,
        requestPermission: requestPermission,
      );
  await adhkarSchedule.load();
  try {
    await AdhkarNotificationScheduler.instance.apply(adhkarSchedule);
  } catch (error) {
    debugPrint('Adhkar reminder reconciliation failed: $error');
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );

  try {
    await AdhkarLoader(database: AppDatabase.instance).loadIfNeeded();
  } catch (error, stackTrace) {
    debugPrint('Adhkar load failed: $error\n$stackTrace');
  }

  try {
    await QuranLoader(database: AppDatabase.instance).loadIfNeeded();
  } catch (error, stackTrace) {
    debugPrint('Quran load failed: $error\n$stackTrace');
  }

  await AdhkarCompletionStore.instance.load();
  await RoutineSettingsStore.instance.load();
  if (RoutineSettingsStore.instance.enabled) {
    final allowed = await RoutineNotificationScheduler.instance
        .areNotificationsEnabled();
    debugPrint('[RoutineReminders] startup permission check: enabled=$allowed');
    if (allowed) {
      unawaited(RefreshRoutineReminders()(enabled: true));
    } else {
      debugPrint(
        '[RoutineReminders] startup without notification permission: '
        'turning routine reminders off',
      );
      await RoutineSettingsStore.instance.setEnabled(false);
      unawaited(RefreshRoutineReminders()(enabled: false));
    }
  }
  await AppBootstrap.connectToEmulatorsIfEnabled();
}
