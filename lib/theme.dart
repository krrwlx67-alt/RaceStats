import 'package:flutter/material.dart';

// Палитра в духе Material 3 (та же, что в программе на ПК)
const kBg = Color(0xFF1A1111);
const kSurf = Color(0xFF271D1D);
const kSurfHi = Color(0xFF322828);
const kOn = Color(0xFFF1DEDC);
const kOnVar = Color(0xFFD8C2BF);
const kOutline = Color(0xFF534341);
const kPri = Color(0xFFFFB4A9);
const kPriC = Color(0xFF930006);
const kPriCOn = Color(0xFFFFDAD5);
const kSec = Color(0xFF5C3F3B);
const kSecOn = Color(0xFFFFDAD5);
const kOkC = Color(0xFF0F5132);
const kOkOn = Color(0xFFB7F0C8);
const kErrC = Color(0xFF93000A);
const kErrOn = Color(0xFFFFDAD6);
const kGood = Color(0xFF4ADE80);
const kBad = Color(0xFFFF4D4D);
const kWearOk = Color(0xFF8BD99B);
const kWearMid = Color(0xFFFFD479);
const kWearBad = Color(0xFFFF8A80);

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFFE10600),
        brightness: Brightness.dark,
      ).copyWith(
        surface: kBg,
        onSurface: kOn,
        onSurfaceVariant: kOnVar,
        primary: kPri,
        primaryContainer: kPriC,
        onPrimaryContainer: kPriCOn,
        secondaryContainer: kSec,
        onSecondaryContainer: kSecOn,
        outline: kOutline,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      foregroundColor: kOn,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: kOn,
        fontSize: 26,
        fontWeight: FontWeight.w800,
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: kSurf,
      indicatorColor: kSec,
      surfaceTintColor: Colors.transparent,
    ),
  );
}
