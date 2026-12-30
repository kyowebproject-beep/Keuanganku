import 'package:flutter/material.dart';

/// Angka selebar sama, supaya nominal sejajar.
const tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1E40AF),
    brightness: brightness,
  ).copyWith(
    primary: dark ? const Color(0xFF9DB8FF) : const Color(0xFF1E40AF),
    onPrimary: dark ? const Color(0xFF0B1B4D) : Colors.white,
    surface: dark ? const Color(0xFF0F131A) : const Color(0xFFF6F7F9),
    onSurface: dark ? const Color(0xFFE8ECF3) : const Color(0xFF111827),
    onSurfaceVariant: dark ? const Color(0xFFA9B2C1) : const Color(0xFF4B5563),
    surfaceContainerLow: dark ? const Color(0xFF171C25) : Colors.white,
    outlineVariant: dark ? const Color(0xFF2A313D) : const Color(0xFFE3E7ED),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: shape)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: shape,
    ),
  );
}
