import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Base editorial shimmer placeholder matching BookNest's parchment/dark surfaces.
///
/// Automatically falls back to a static placeholder when reduced motion is active
/// so deterministic widget and integration tests settle without continuous ticker loops.
class BookNestSkeletonBox extends StatelessWidget {
  /// Creates a [BookNestSkeletonBox].
  const BookNestSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 12,
  });

  /// Fixed width of the placeholder, or `null` to expand cleanly.
  final double? width;

  /// Fixed height of the placeholder box.
  final double height;

  /// Corner radius for rounded editorial cards and pills.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final disableMotion = BookNestMotion.shouldDisableAnimations(context);
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: palette.surfaceTinted,
        borderRadius: BorderRadius.circular(radius),
      ),
    );

    if (disableMotion) {
      return box;
    }

    return Shimmer.fromColors(
      baseColor: palette.surfaceTinted,
      highlightColor: palette.surface,
      period: const Duration(milliseconds: 1350),
      child: box,
    );
  }
}

/// Skeleton layout shown while Dashboard metrics and reading shelves hydrate.
class DashboardSkeleton extends StatelessWidget {
  /// Creates a [DashboardSkeleton].
  const DashboardSkeleton({super.key, this.isDesktop = false});

  /// Whether to mimic the two-column desktop dashboard layout.
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      key: const ValueKey('dashboard_skeleton'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 760 ? 4 : 2;
            final spacing = 12.0;
            final tileWidth =
                (constraints.maxWidth - (spacing * (cols - 1))) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: tileWidth,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BookNestSkeletonBox(width: 82, height: 12, radius: 6),
                        SizedBox(height: 12),
                        BookNestSkeletonBox(width: 72, height: 24, radius: 8),
                        SizedBox(height: 8),
                        BookNestSkeletonBox(width: 110, height: 11, radius: 6),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: _readingColumnSkeleton(palette)),
              const SizedBox(width: 20),
              Expanded(flex: 5, child: _sideColumnSkeleton(palette)),
            ],
          )
        else ...[
          _readingColumnSkeleton(palette),
          const SizedBox(height: 20),
          _sideColumnSkeleton(palette),
        ],
      ],
    );
  }

  Widget _readingColumnSkeleton(BookNestPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BookNestSkeletonBox(width: 170, height: 18, radius: 8),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: const Row(
            children: [
              BookNestSkeletonBox(width: 88, height: 132, radius: 10),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookNestSkeletonBox(width: 210, height: 20, radius: 8),
                    SizedBox(height: 8),
                    BookNestSkeletonBox(width: 130, height: 13, radius: 6),
                    SizedBox(height: 16),
                    BookNestSkeletonBox(height: 8, radius: 4),
                    SizedBox(height: 16),
                    BookNestSkeletonBox(width: 140, height: 40, radius: 10),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sideColumnSkeleton(BookNestPalette palette) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BookNestSkeletonBox(width: 150, height: 18, radius: 8),
          SizedBox(height: 14),
          BookNestSkeletonBox(height: 110, radius: 12),
          SizedBox(height: 14),
          BookNestSkeletonBox(width: 180, height: 13, radius: 6),
        ],
      ),
    );
  }
}

/// Full-page startup skeleton displayed only during async session bootstrap.
class BookNestAppLoadingSkeleton extends StatelessWidget {
  /// Creates a [BookNestAppLoadingSkeleton].
  const BookNestAppLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Scaffold(
      key: const ValueKey('app_boot_skeleton_scaffold'),
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      BookNestSkeletonBox(width: 44, height: 44, radius: 12),
                      SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BookNestSkeletonBox(
                            width: 150,
                            height: 22,
                            radius: 8,
                          ),
                          SizedBox(height: 6),
                          BookNestSkeletonBox(
                            width: 210,
                            height: 13,
                            radius: 6,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  DashboardSkeleton(
                    isDesktop: MediaQuery.sizeOf(context).width >= 960,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Skeleton layout mimicking the MyAnimeList-style public reader profile page.
class PublicProfileSkeleton extends StatelessWidget {
  /// Creates a [PublicProfileSkeleton].
  const PublicProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return SingleChildScrollView(
      key: const ValueKey('public_profile_skeleton'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.border),
                ),
                child: const Row(
                  children: [
                    BookNestSkeletonBox(width: 72, height: 72, radius: 36),
                    SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BookNestSkeletonBox(
                            width: 220,
                            height: 24,
                            radius: 8,
                          ),
                          SizedBox(height: 8),
                          BookNestSkeletonBox(
                            width: 130,
                            height: 14,
                            radius: 6,
                          ),
                          SizedBox(height: 10),
                          BookNestSkeletonBox(
                            width: 340,
                            height: 14,
                            radius: 6,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookNestSkeletonBox(width: 160, height: 18, radius: 8),
                    SizedBox(height: 14),
                    BookNestSkeletonBox(height: 14, radius: 7),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        BookNestSkeletonBox(width: 120, height: 16, radius: 6),
                        SizedBox(width: 16),
                        BookNestSkeletonBox(width: 120, height: 16, radius: 6),
                        SizedBox(width: 16),
                        BookNestSkeletonBox(width: 120, height: 16, radius: 6),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < 3; i++) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.border),
                  ),
                  child: const Row(
                    children: [
                      BookNestSkeletonBox(width: 56, height: 84, radius: 8),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BookNestSkeletonBox(
                              width: 210,
                              height: 16,
                              radius: 6,
                            ),
                            SizedBox(height: 8),
                            BookNestSkeletonBox(
                              width: 140,
                              height: 12,
                              radius: 6,
                            ),
                            SizedBox(height: 10),
                            BookNestSkeletonBox(height: 8, radius: 4),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton layout mimicking the Library book list while fetching volumes.
class LibrarySkeleton extends StatelessWidget {
  /// Creates a [LibrarySkeleton].
  const LibrarySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return ListView.separated(
      key: const ValueKey('library_skeleton'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, _) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: const Row(
          children: [
            BookNestSkeletonBox(width: 58, height: 86, radius: 8),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BookNestSkeletonBox(width: 190, height: 17, radius: 6),
                  SizedBox(height: 8),
                  BookNestSkeletonBox(width: 120, height: 13, radius: 6),
                  SizedBox(height: 12),
                  BookNestSkeletonBox(height: 8, radius: 4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton layout shown while Analytics charts and calendar metrics load.
class AnalyticsSkeleton extends StatelessWidget {
  /// Creates an [AnalyticsSkeleton].
  const AnalyticsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      key: const ValueKey('analytics_skeleton'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border),
          ),
          child: const Row(
            children: [
              BookNestSkeletonBox(width: 96, height: 96, radius: 48),
              SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookNestSkeletonBox(width: 180, height: 18, radius: 8),
                    SizedBox(height: 10),
                    BookNestSkeletonBox(width: 240, height: 13, radius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const BookNestSkeletonBox(height: 220, radius: 18),
        const SizedBox(height: 18),
        const BookNestSkeletonBox(height: 200, radius: 18),
      ],
    );
  }
}

/// Skeleton layout displayed briefly if Settings / Profile is hydrating.
class SettingsSkeleton extends StatelessWidget {
  /// Creates a [SettingsSkeleton].
  const SettingsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      key: const ValueKey('settings_skeleton'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border),
          ),
          child: const Row(
            children: [
              BookNestSkeletonBox(width: 72, height: 72, radius: 36),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookNestSkeletonBox(width: 180, height: 20, radius: 8),
                    SizedBox(height: 8),
                    BookNestSkeletonBox(width: 140, height: 13, radius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BookNestSkeletonBox(width: 160, height: 18, radius: 8),
              SizedBox(height: 14),
              BookNestSkeletonBox(height: 48, radius: 10),
              SizedBox(height: 12),
              BookNestSkeletonBox(height: 48, radius: 10),
              SizedBox(height: 12),
              BookNestSkeletonBox(height: 72, radius: 10),
              SizedBox(height: 16),
              BookNestSkeletonBox(height: 48, radius: 10),
            ],
          ),
        ),
      ],
    );
  }
}
