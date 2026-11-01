import 'package:flutter/material.dart';

import 'theme_factory.dart';

abstract final class DarkTheme {
  static ThemeData get data => ThemeFactory.build(Brightness.dark);
}
