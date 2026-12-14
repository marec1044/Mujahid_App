import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app_bootstrap.dart';
import 'app/mujahid_app.dart';
import 'core/database/adhkar_loader.dart';
import 'core/database/app_database.dart';
import 'core/database/quran_loader.dart';
import 'features/adhkar/presentation/state/adhkar_completion_store.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppBootstrap.ready = _initializeApp();
  AppBootstrap.ready.ignore();
  await Future<void>.delayed(const Duration(seconds: 1));
  runApp(const MujahidApp());
}

Future<void> _initializeApp() async {
  await SharedPreferences.getInstance();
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
  await AppBootstrap.connectToEmulatorsIfEnabled();
}
