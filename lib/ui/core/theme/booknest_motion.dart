import 'package:flutter/material.dart';

/// Application-wide motion constants and reduced-motion accessibility helpers.
abstract final class BookNestMotion {
  /// Global override to disable continuous shimmer, gauge, and confetti animations.
  ///
  /// Automated widget and integration tests set this to `true` so `pumpAndSettle`
  /// completes deterministically without affecting Google Fonts loading.
  static bool reduceMotion = false;

  /// Canonical ease-out curve (`cubic-bezier(0.22, 1, 0.36, 1)`) shared across transitions.
  static const Curve easeOut = Cubic(0.22, 1, 0.36, 1);

  /// Fast transition duration for interactive controls, hover, and tab switches.
  static const Duration feedbackDuration = Duration(milliseconds: 160);

  /// Returns `true` when animations should be suppressed for [context].
  static bool shouldDisableAnimations(BuildContext context) {
    return reduceMotion || MediaQuery.disableAnimationsOf(context);
  }
}
