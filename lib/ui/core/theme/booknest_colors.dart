import 'package:flutter/material.dart';

/// Semantic color extension providing BookNest's editorial parchment and ink tokens.
class BookNestPalette extends ThemeExtension<BookNestPalette> {
  /// Creates a [BookNestPalette].
  const BookNestPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceTinted,
    required this.border,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.terracotta,
    required this.teal,
    required this.gold,
    required this.sage,
    required this.crimson,
    required this.glassFill,
    required this.glassBorder,
    required this.genreColors,
  });

  /// Unslop Warm Parchment light palette calibrated for WCAG AA contrast ratios.
  static const BookNestPalette light = BookNestPalette(
    canvas: Color(0xFFF7F4EE),
    surface: Color(0xFFFDFBF7),
    surfaceTinted: Color(0xFFEFE9DF),
    border: Color(0x141F1B16),
    inkPrimary: Color(0xFF1F1B16),
    inkSecondary: Color(0xFF5E554A),
    inkMuted: Color(0xFF70675C),
    terracotta: Color(0xFFB34717),
    teal: Color(0xFF1A4757),
    gold: Color(0xFF9E6808),
    sage: Color(0xFF235C3F),
    crimson: Color(0xFFA82C2C),
    glassFill: Color(0xFFFDFBF7),
    glassBorder: Color(0x141F1B16),
    genreColors: [
      Color(0xFFB34717),
      Color(0xFF1A4757),
      Color(0xFF9E6808),
      Color(0xFF235C3F),
      Color(0xFF6B4D7A),
      Color(0xFF9E4454),
    ],
  );

  /// Unslop Warm Dark palette calibrated for evening reading and WCAG AA contrast.
  static const BookNestPalette dark = BookNestPalette(
    canvas: Color(0xFF161513),
    surface: Color(0xFF1C1A18),
    surfaceTinted: Color(0xFF262421),
    border: Color(0x1AEFE9DE),
    inkPrimary: Color(0xFFEFE9DE),
    inkSecondary: Color(0xFFAAA398),
    inkMuted: Color(0xFF8E877C),
    terracotta: Color(0xFFE88B53),
    teal: Color(0xFF62B4CE),
    gold: Color(0xFFEAB308),
    sage: Color(0xFF4CC38A),
    crimson: Color(0xFFE5484D),
    glassFill: Color(0xFF1C1A18),
    glassBorder: Color(0x1AEFE9DE),
    genreColors: [
      Color(0xFFE88B53),
      Color(0xFF62B4CE),
      Color(0xFFEAB308),
      Color(0xFF4CC38A),
      Color(0xFFB38EC9),
      Color(0xFFE08896),
    ],
  );

  /// Primary scaffold canvas background color.
  final Color canvas;

  /// Elevated card and sheet background color.
  final Color surface;

  /// Secondary warm-tinted surface for pull-quotes and callouts.
  final Color surfaceTinted;

  /// Crisp hairline border color.
  final Color border;

  /// High-contrast primary body and heading ink color.
  final Color inkPrimary;

  /// Secondary metadata and subtitle ink color.
  final Color inkSecondary;

  /// Subtle muted caption and placeholder ink color.
  final Color inkMuted;

  /// Primary editorial terracotta accent used for reading CTAs and streaks.
  final Color terracotta;

  /// Secondary deep editorial teal accent used for shelves and analytics.
  final Color teal;

  /// Warm gold accent used for star ratings and tier highlights.
  final Color gold;

  /// Calm sage green accent used for completed status badges and sync indicators.
  final Color sage;

  /// Destructive and range-validation error accent color.
  final Color crimson;

  /// Translucent liquid-glass dock fill color.
  final Color glassFill;

  /// Translucent liquid-glass dock border color.
  final Color glassBorder;

  /// Curated multi-hue categorical palette for genre distribution charts.
  final List<Color> genreColors;

  /// Convenience accessor reading [BookNestPalette] from [context].
  static BookNestPalette of(BuildContext context) {
    return Theme.of(context).extension<BookNestPalette>() ?? light;
  }

  @override
  BookNestPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceTinted,
    Color? border,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? terracotta,
    Color? teal,
    Color? gold,
    Color? sage,
    Color? crimson,
    Color? glassFill,
    Color? glassBorder,
    List<Color>? genreColors,
  }) {
    return BookNestPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceTinted: surfaceTinted ?? this.surfaceTinted,
      border: border ?? this.border,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      terracotta: terracotta ?? this.terracotta,
      teal: teal ?? this.teal,
      gold: gold ?? this.gold,
      sage: sage ?? this.sage,
      crimson: crimson ?? this.crimson,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      genreColors: genreColors ?? this.genreColors,
    );
  }

  @override
  BookNestPalette lerp(
    covariant ThemeExtension<BookNestPalette>? other,
    double t,
  ) {
    if (other is! BookNestPalette) {
      return this;
    }
    return BookNestPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceTinted: Color.lerp(surfaceTinted, other.surfaceTinted, t)!,
      border: Color.lerp(border, other.border, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      terracotta: Color.lerp(terracotta, other.terracotta, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      crimson: Color.lerp(crimson, other.crimson, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      genreColors: t < 0.5 ? genreColors : other.genreColors,
    );
  }
}
