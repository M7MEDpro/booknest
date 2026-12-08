import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';

/// Material 3 light and dark theme factory for BookNest.
abstract final class BookNestTheme {
  /// Returns the warm parchment light [ThemeData].
  static ThemeData light() =>
      _buildTheme(Brightness.light, BookNestPalette.light);

  /// Returns the deep ink dark [ThemeData].
  static ThemeData dark() => _buildTheme(Brightness.dark, BookNestPalette.dark);

  static ThemeData _buildTheme(
    Brightness brightness,
    BookNestPalette palette,
  ) {
    final isDark = brightness == Brightness.dark;
    final buttonPrimaryBg = isDark
        ? const Color(0xFFB34717)
        : palette.terracotta;
    final textTheme = BookNestTypography.buildTextTheme(palette);
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: buttonPrimaryBg,
      onPrimary: Colors.white,
      secondary: palette.teal,
      onSecondary: isDark ? const Color(0xFF121110) : Colors.white,
      tertiary: palette.gold,
      onTertiary: palette.inkPrimary,
      error: isDark ? const Color(0xFFC93B3B) : palette.crimson,
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.inkPrimary,
      surfaceContainerHighest: palette.surfaceTinted,
      onSurfaceVariant: palette.inkSecondary,
      outline: palette.border,
      outlineVariant: palette.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      textTheme: textTheme,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: BookNestTypography.serif(
          fontSize: 22,
          color: palette.inkPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        hintStyle: BookNestTypography.sans(
          fontSize: 14,
          color: palette.inkMuted,
        ),
        labelStyle: BookNestTypography.sans(
          fontSize: 14,
          color: palette.inkSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.terracotta, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: palette.crimson),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: buttonPrimaryBg,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: BookNestTypography.sans(
            fontSize: 14,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.terracotta,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: BookNestTypography.sans(
            fontSize: 14,
            color: palette.terracotta,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.inkPrimary,
          side: BorderSide(color: palette.border),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: BookNestTypography.sans(
            fontSize: 14,
            color: palette.inkPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceTinted,
        selectedColor: palette.terracotta.withValues(alpha: 0.14),
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        labelStyle: BookNestTypography.sans(
          fontSize: 12,
          color: palette.inkPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.inkPrimary,
        contentTextStyle: BookNestTypography.sans(
          fontSize: 13,
          color: palette.canvas,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
