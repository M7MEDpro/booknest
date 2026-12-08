import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:flutter/material.dart';

/// Displays the crisp BookNest emblem mark framed on a clean surface tile.
class BookNestLogoMark extends StatelessWidget {
  /// Creates a square [BookNestLogoMark] with optional [size] and [borderRadius].
  const BookNestLogoMark({super.key, this.size = 40, this.borderRadius = 10});

  /// Width and height of the square logo tile in logical pixels.
  final double size;

  /// Corner radius applied to the surrounding container.
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all((size * 0.1).clamp(2.0, 5.0)),
      decoration: BoxDecoration(
        color: palette.surfaceTinted,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: palette.border),
      ),
      child: Image.asset(
        isDark
            ? 'assets/images/booknest_mark_dark.png'
            : 'assets/images/booknest_mark_light.png',
        fit: BoxFit.contain,
        semanticLabel: 'BookNest logo',
      ),
    );
  }
}
