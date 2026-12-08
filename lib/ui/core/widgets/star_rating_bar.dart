import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

/// Accessible 1-to-5 star rating bar with 48x48 keyboard-focusable controls.
class StarRatingBar extends StatelessWidget {
  /// Creates a [StarRatingBar].
  const StarRatingBar({
    super.key,
    required this.rating,
    this.onChanged,
    this.iconSize = 26,
  });

  /// Current rating value in `0.0..5.0`.
  final double rating;

  /// Callback triggered when the user taps a star (`1..5`), or `null` if read-only.
  final ValueChanged<int>? onChanged;

  /// Diameter of each star glyph.
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    if (onChanged == null) {
      return Semantics(
        label: '${rating.toStringAsFixed(1)} out of 5 stars',
        child: ExcludeSemantics(
          child: RatingBarIndicator(
            rating: rating.clamp(0.0, 5.0),
            itemSize: iconSize,
            unratedColor: palette.inkMuted.withValues(alpha: 0.45),
            itemBuilder: (context, _) => Icon(
              Icons.star_rounded,
              color: palette.gold,
            ),
          ),
        ),
      );
    }

    final current = rating.round().clamp(0, 5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          Semantics(
            selected: star <= current,
            child: IconButton(
              key: ValueKey('star_rating_$star'),
              tooltip: 'Rate $star ${star == 1 ? 'star' : 'stars'}',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => onChanged!(star),
              icon: Icon(
                star <= current
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                size: iconSize + 4,
                color: star <= current ? palette.gold : palette.inkMuted,
              ),
            ),
          ),
      ],
    );
  }
}
