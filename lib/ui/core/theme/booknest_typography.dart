import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Editorial typography pairing serif display faces with clean geometric sans.
abstract final class BookNestTypography {
  /// Whether runtime Google Fonts loading is enabled.
  ///
  /// Tests set this to `false` to prevent asynchronous network font fetches.
  static bool useGoogleFonts = true;

  /// Builds an editorial serif [TextStyle] (`Newsreader` or system serif).
  static TextStyle serif({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w500,
    FontStyle fontStyle = FontStyle.normal,
    double height = 1.2,
    double? letterSpacing,
  }) {
    final resolvedTracking = letterSpacing ?? (fontSize >= 28 ? -0.4 : 0.0);
    final base = TextStyle(
      fontFamily: 'Georgia',
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      color: color,
      height: height,
      letterSpacing: resolvedTracking,
    );
    if (!useGoogleFonts) {
      return base;
    }
    return GoogleFonts.newsreader(textStyle: base);
  }

  /// Builds a crisp geometric sans [TextStyle] (`Plus Jakarta Sans` or system).
  static TextStyle sans({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w400,
    double height = 1.4,
    double letterSpacing = 0.0,
    bool tabularFigures = false,
  }) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: tabularFigures
          ? const [FontFeature.tabularFigures()]
          : null,
    );
    if (!useGoogleFonts) {
      return base;
    }
    return GoogleFonts.plusJakartaSans(textStyle: base);
  }

  /// Creates the full Material 3 [TextTheme] bound to [palette].
  static TextTheme buildTextTheme(BookNestPalette palette) {
    return TextTheme(
      displaySmall: serif(fontSize: 30, color: palette.inkPrimary),
      headlineMedium: serif(fontSize: 24, color: palette.inkPrimary),
      headlineSmall: serif(fontSize: 20, color: palette.inkPrimary),
      titleLarge: serif(fontSize: 18, color: palette.inkPrimary),
      titleMedium: sans(
        fontSize: 16,
        color: palette.inkPrimary,
        fontWeight: FontWeight.w500,
      ),
      titleSmall: sans(
        fontSize: 14,
        color: palette.inkPrimary,
        fontWeight: FontWeight.w500,
      ),
      bodyLarge: sans(fontSize: 15, color: palette.inkPrimary),
      bodyMedium: sans(fontSize: 14, color: palette.inkSecondary),
      bodySmall: sans(fontSize: 12, color: palette.inkSecondary),
      labelLarge: sans(
        fontSize: 14,
        color: palette.inkPrimary,
        fontWeight: FontWeight.w500,
      ),
      labelMedium: sans(
        fontSize: 12,
        color: palette.inkSecondary,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: sans(
        fontSize: 12,
        color: palette.inkMuted,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
      ),
    );
  }
}
