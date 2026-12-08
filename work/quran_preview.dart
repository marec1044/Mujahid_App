// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;

import 'package:flutter/material.dart';

import 'package:mujahid/features/quran/presentation/pages/quran_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: QuranPage(),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    html.document.getElementById('splash')?.remove();
    html.document.getElementById('splash-branding')?.remove();
    html.document.body?.style.background = 'transparent';
  });
}
