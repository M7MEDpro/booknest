import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';

/// Circular reading completion gauge powered by `percent_indicator`.
class CircularReadingGauge extends StatelessWidget {
  /// Creates a [CircularReadingGauge].
  const CircularReadingGauge({
    super.key,
    required this.percentage,
    this.size = 68,
    this.strokeWidth = 7,
    this.accentColor,
    this.centerLabel,
    this.subtitle,
  });

  /// Completion percentage in `0.0..100.0`.
  final double percentage;

  /// Outer diameter of the circular gauge in logical pixels.
  final double size;

  /// Width of the gauge progress ring.
  final double strokeWidth;

  /// Optional override color for the active progress arc.
  final Color? accentColor;

  /// Optional override text shown at the center (defaults to `NN%`).
  final String? centerLabel;

  /// Optional secondary caption displayed beneath [centerLabel].
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final clamped = percentage.clamp(0.0, 100.0);
    final activeColor =
        accentColor ?? (clamped >= 100.0 ? palette.sage : palette.terracotta);

    return Semantics(
      label: 'Reading progress ${clamped.round()} percent',
      child: CircularPercentIndicator(
        radius: size / 2,
        lineWidth: strokeWidth,
        percent: clamped / 100.0,
        animation: !BookNestMotion.shouldDisableAnimations(context),
        animationDuration: 450,
        circularStrokeCap: CircularStrokeCap.round,
        backgroundColor: palette.border,
        progressColor: activeColor,
        center: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              centerLabel ?? '${clamped.round()}%',
              style: BookNestTypography.sans(
                fontSize: size >= 90 ? 20 : (size >= 64 ? 14 : 11),
                fontWeight: FontWeight.w700,
                color: palette.inkPrimary,
                tabularFigures: true,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: BookNestTypography.sans(
                  fontSize: size >= 90 ? 11 : 9,
                  color: palette.inkSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
