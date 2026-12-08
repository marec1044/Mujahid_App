import 'package:flutter/material.dart';

import 'theme_factory.dart';

abstract final class LightTheme {
  static ThemeData get data => ThemeFactory.build(Brightness.light);
}
