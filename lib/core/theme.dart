import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// Design tokens derivati da Stitch (`docs/DESIGN.md`) per Chronos v2.0.
class ChronosColors {
  static const bgLowest = Color(0xFF090D21);
  static const bg = Color(0xFF0E1226);
  static const surfaceLow = Color(0xFF161A2F);
  static const surface = Color(0xFF1A1E33);
  static const surfaceHigh = Color(0xFF25293E);
  static const surfaceHighest = Color(0xFF30334A);

  static const text = Color(0xFFDEE1FE);
  static const textSecondary = Color(0xFFC6C5D6);
  static const textMuted = Color(0xFF908F9F);

  static const primary = Color(0xFF7C83FF);
  static const primaryLight = Color(0xFFBFC2FF);
  static const gold = Color(0xFFEEC063);
  static const goldWarm = Color(0xFFE6B85C);
  static const teal = Color(0xFF3CDDC7);
  static const tealDeep = Color(0xFF2DD4BF);
  static const rose = Color(0xFFFFB4AB);
  static const danger = Color(0xFFF87171);
  static const milanRed = Color(0xFFE11D48);
  static const milanBlack = Color(0xFF18181B);

  static Color ghostBorder([double opacity = 0.12]) =>
      textSecondary.withValues(alpha: opacity);

  static Color accentFor(String section) {
    switch (section) {
      case 'home':
        return primary;
      case 'calendar':
        return primaryLight;
      case 'gym':
        return const Color(0xFF60A5FA);
      case 'study':
        return gold;
      case 'work':
        return teal;
      case 'health':
        return tealDeep;
      case 'atlas':
        return goldWarm;
      case 'finances':
        return gold;
      case 'profile':
        return primaryLight;
      default:
        return primary;
    }
  }
}

class ChronosText {
  static TextStyle serif(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color color = ChronosColors.text,
    double letterSpacing = -0.3,
    double? height,
  }) =>
      TextStyle(
        fontFamily: 'Georgia',
        fontFamilyFallback: const ['serif'],
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );

  static TextStyle sans(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color color = ChronosColors.text,
    double? letterSpacing,
    double? height,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );

  static TextStyle mono(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color color = ChronosColors.text,
    double? letterSpacing,
  }) =>
      TextStyle(
        fontFamily: 'monospace',
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

class ChronosTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: ChronosColors.primary,
      secondary: ChronosColors.gold,
      tertiary: ChronosColors.teal,
      error: ChronosColors.rose,
      surface: ChronosColors.surface,
      onSurface: ChronosColors.text,
      onPrimary: ChronosColors.bgLowest,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: ChronosColors.bg,
      canvasColor: ChronosColors.bg,
      cardColor: ChronosColors.surface,
      dividerColor: ChronosColors.ghostBorder(0.10),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: ChronosColors.text),
        bodyMedium: TextStyle(color: ChronosColors.text),
        bodySmall: TextStyle(color: ChronosColors.textSecondary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ChronosColors.surfaceLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: ChronosColors.ghostBorder(0.14)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: ChronosColors.surfaceLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ChronosColors.surfaceHigh,
        labelStyle: const TextStyle(color: ChronosColors.textSecondary, fontSize: 13),
        hintStyle: const TextStyle(color: ChronosColors.textMuted, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: ChronosColors.ghostBorder(0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: ChronosColors.ghostBorder(0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ChronosColors.primary, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ChronosColors.primary,
          foregroundColor: ChronosColors.bgLowest,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ChronosColors.text,
          side: BorderSide(color: ChronosColors.ghostBorder(0.2)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        ),
      ),
    );
  }
}

/// Catalogo completo 11 gruppi muscolari + Cardio per Palestra (Solo Leveling).
class MuscleGroupDef {
  const MuscleGroupDef(this.id, this.label, {this.isCardio = false});
  final String id;
  final String label;
  final bool isCardio;
}

const List<MuscleGroupDef> kMuscleGroups = [
  MuscleGroupDef('chest', 'Pettorali'),
  MuscleGroupDef('shoulders', 'Spalle / Deltoidi'),
  MuscleGroupDef('biceps', 'Bicipiti'),
  MuscleGroupDef('triceps', 'Tricipiti'),
  MuscleGroupDef('back', 'Dorsali'),
  MuscleGroupDef('lower_back', 'Lombari'),
  MuscleGroupDef('abs', 'Addome'),
  MuscleGroupDef('quads', 'Quadricipiti'),
  MuscleGroupDef('hamstrings', 'Femorali'),
  MuscleGroupDef('glutes', 'Glutei'),
  MuscleGroupDef('calves', 'Polpacci'),
  MuscleGroupDef('cardio', 'Cardio', isCardio: true),
];

String muscleLabelFor(String id) {
  for (final m in kMuscleGroups) {
    if (m.id == id) return m.label;
  }
  return id;
}

/// Etichette italiane per gli offset di notifica Android.
const Map<int?, String> kReminderOffsets = {
  null: 'Nessuna notifica',
  0: "All'orario esatto",
  15: '15 minuti prima',
  30: '30 minuti prima',
  60: '1 ora prima',
  1440: '1 giorno prima',
};
