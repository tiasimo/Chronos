import 'package:flutter/material.dart';

/// Palette ispirata direttamente al DNA visivo di tiasimo/Atlas (#080C18).
abstract final class ChronosColors {
  static const bg = Color(0xFF080C18);
  static const bgDeep = Color(0xFF050711);
  static const surface = Color(0xFF0F1529);
  static const surfaceHi = Color(0xFF19203B);
  static const stroke = Color(0x18FFFFFF);
  static const strokeHi = Color(0x36FFFFFF);
  static const text = Color(0xFFF2F4FF);
  static const textDim = Color(0xFFA6ADCC);
  static const textFaint = Color(0xFF656D92);

  static const accent = Color(0xFF8C7CFF);
  static const accentHot = Color(0xFFC77DFF);
  static const star = Color(0xFFFFC23A);
  static const sky = Color(0xFF38BDF8);
  static const cyan = Color(0xFF22D3EE);
  static const emerald = Color(0xFF34D399);
  static const rose = Color(0xFFFB7185);
  static const champagne = Color(0xFFE2C08D);
}

ThemeData buildChronosTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: ChronosColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: ChronosColors.accent,
      secondary: ChronosColors.sky,
      surface: ChronosColors.surface,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: ChronosColors.text,
      displayColor: ChronosColors.text,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.black.withValues(alpha: 0.36),
      hintStyle: const TextStyle(color: ChronosColors.textFaint, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChronosColors.stroke),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChronosColors.stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChronosColors.accent, width: 1.4),
      ),
    ),
  );
}
