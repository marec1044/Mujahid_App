import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/mujahid_app.dart';
import 'features/adhkar/presentation/state/adhkar_completion_store.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SharedPreferences.getInstance();
  await AdhkarCompletionStore.instance.load();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const MujahidApp());
}
