import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Tactile book cover widget using `CachedNetworkImage`, `Shimmer` loading,
/// spine crease depth, and a deterministic linen-cloth typographic fallback.
class BookCoverWidget extends StatelessWidget {
  /// Creates a [BookCoverWidget].
  const BookCoverWidget({
    super.key,
    required this.title,
    required this.author,
    this.coverUrl = '',
    this.genre = 'General',
    this.width = 76,
    this.height = 114,
    this.heroTag,
  });

  /// Book title rendered on the typographic linen fallback cover.
  final String title;

  /// Author name rendered on the typographic linen fallback cover.
  final String author;

  /// Optional remote cover image URL.
  final String coverUrl;

  /// Genre used to select a deterministic cloth cover accent hue.
  final String genre;

  /// Rendered width of the book cover.
  final double width;

  /// Rendered height of the book cover.
  final double height;

  /// Optional hero transition tag when navigating to book details.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final fallback = _LinenCoverFallback(
      title: title,
      author: author,
      clothColor: _clothColorForGenre(genre),
      width: width,
    );

    final cover = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(3),
          bottomLeft: Radius.circular(3),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(3),
          bottomLeft: Radius.circular(3),
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (coverUrl.trim().isNotEmpty)
              CachedNetworkImage(
                imageUrl: coverUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) =>
                    BookNestMotion.shouldDisableAnimations(context)
                    ? ColoredBox(color: palette.surfaceTinted)
                    : Shimmer.fromColors(
                        baseColor: palette.surfaceTinted,
                        highlightColor: palette.surface,
                        child: ColoredBox(color: palette.surfaceTinted),
                      ),
                errorWidget: (_, _, _) => fallback,
              )
            else
              fallback,
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(3),
                  bottomLeft: Radius.circular(3),
                  topRight: Radius.circular(8),
                  bottomRight: Radius.circular(8),
                ),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.10),
                  width: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final semanticCover = Semantics(
      image: true,
      label: 'Cover of $title by $author',
      child: cover,
    );

    if (heroTag == null) {
      return semanticCover;
    }
    return Hero(tag: heroTag!, child: semanticCover);
  }

  Color _clothColorForGenre(String genre) {
    final hash = genre.toLowerCase().codeUnits.fold<int>(0, (a, b) => a + b);
    const clothHues = [
      Color(0xFF1F4E5F),
      Color(0xFF6B3A2E),
      Color(0xFF2D513E),
      Color(0xFF4A3B5C),
      Color(0xFF5D462F),
      Color(0xFF2B3A4A),
    ];
    return clothHues[hash % clothHues.length];
  }
}

class _LinenCoverFallback extends StatelessWidget {
  const _LinenCoverFallback({
    required this.title,
    required this.author,
    required this.clothColor,
    required this.width,
  });

  final String title;
  final String author;
  final Color clothColor;
  final double width;

  String _monogramForTitle(String rawTitle) {
    final words = rawTitle
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return 'B';
    }
    if (words.length == 1) {
      return words.first[0].toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final micro = width < 48;
    final compact = width < 96;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            clothColor,
            Color.lerp(clothColor, Colors.black, 0.25)!,
          ],
        ),
      ),
      padding: EdgeInsets.all(micro ? 4 : (compact ? 8 : 10)),
      child: micro
          ? Center(
              child: Text(
                _monogramForTitle(title),
                maxLines: 1,
                style: BookNestTypography.serif(
                  fontSize: 12,
                  color: const Color(0xFFF6EFE4),
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 2,
                  width: compact ? 14 : 22,
                  color: const Color(0xFFE9CFA0).withValues(alpha: 0.75),
                ),
                const Spacer(),
                Text(
                  title,
                  maxLines: compact ? 3 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: BookNestTypography.serif(
                    fontSize: compact ? 11.5 : 13,
                    color: const Color(0xFFF6EFE4),
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
                if (width >= 68 && author.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BookNestTypography.sans(
                      fontSize: 9.5,
                      color: const Color(0xFFE4D8C5),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
