import 'package:flutter/material.dart';

import '../../contexts/preferences/domain/reading.dart';

/// Mixes two colours; `w` is the weight of `a` (0–1).
Color mix(Color a, Color b, double w) => Color.lerp(b, a, w)!;

/// Colour tokens for a reading palette (mirrors the web's paletteVars).
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.dark,
    required this.bg,
    required this.card,
    required this.line,
    required this.muted,
    required this.fg,
    required this.accent,
    required this.onAccent,
    required this.danger,
    required this.highlight,
  });

  factory AppColors.of(Palette p) {
    final light = Color(p.lightC), gray = Color(p.lightgray), ink = Color(p.darkC), acc = Color(p.secondary);
    return AppColors(
      dark: p.dark,
      bg: light,
      card: mix(gray, light, 0.55),
      line: gray,
      muted: Color(p.gray),
      fg: ink,
      accent: acc,
      onAccent: p.dark ? light : Colors.white,
      danger: p.dark ? const Color(0xffff6b6b) : const Color(0xffc62828),
      highlight: mix(acc, light, 0.25),
    );
  }

  final bool dark;
  final Color bg, card, line, muted, fg, accent, onAccent, danger, highlight;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => t < 0.5 || other == null ? this : other;
}

extension AppColorsX on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
}

ThemeData buildTheme(Palette p) {
  final c = AppColors.of(p);
  final scheme = ColorScheme.fromSeed(
    seedColor: c.accent,
    brightness: p.dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: c.accent,
    onPrimary: c.onAccent,
    surface: c.bg,
    onSurface: c.fg,
    surfaceContainerHighest: c.card,
    outline: c.line,
    outlineVariant: c.line,
    error: c.danger,
  );
  final border = OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.line));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
    appBarTheme: AppBarTheme(backgroundColor: c.bg, foregroundColor: c.fg, elevation: 0, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.bg,
      indicatorColor: c.highlight,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1),
    cardTheme: CardThemeData(color: c.card, elevation: 0, margin: EdgeInsets.zero),
    inputDecorationTheme: InputDecorationTheme(
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: c.accent, width: 1.5)),
      isDense: true,
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.bg, showDragHandle: true),
    dialogTheme: DialogThemeData(backgroundColor: c.bg),
    chipTheme: ChipThemeData(backgroundColor: c.card, side: BorderSide(color: c.line)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
