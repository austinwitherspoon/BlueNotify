/// Light and dark themes for the app.
library;

import 'package:flutter/material.dart';

const _blueskyBlue = Color.fromARGB(255, 32, 139, 254);

/// Theme used when the system is in light mode.
final lightTheme = ThemeData(
  colorScheme: const ColorScheme.light(
    primary: _blueskyBlue,
    onPrimary: Colors.white,
    secondary: Color.fromARGB(255, 240, 240, 240),
    onSecondary: Colors.black,
    surface: Color.fromARGB(255, 255, 255, 255),
  ),
  useMaterial3: true,
);

/// Theme used when the system is in dark mode.
final darkTheme = ThemeData(
  colorScheme: const ColorScheme.dark(
    primary: _blueskyBlue,
    onPrimary: Colors.white,
    secondary: Color.fromARGB(255, 30, 41, 54),
    onSecondary: Colors.white,
    surface: Color.fromARGB(255, 22, 30, 39),
    outlineVariant: Color.fromARGB(255, 30, 41, 54),
  ),
  useMaterial3: true,
);
