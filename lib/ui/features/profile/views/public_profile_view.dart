import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/public_reader_profile.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:booknest/ui/core/widgets/booknest_logo_mark.dart';
import 'package:booknest/ui/core/widgets/booknest_skeleton.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Public MyAnimeList-style reader showcase displaying catalog, stats, and reviews.
class PublicProfileView extends ConsumerStatefulWidget {
  /// Creates a [PublicProfileView] for the reader matching [username].
  const PublicProfileView({super.key, required this.username});

  /// Lowercase public handle parsed from `/u/:username`.
  final String username;

  @override
  ConsumerState<PublicProfileView> createState() => _PublicProfileViewState();
}

class _PublicProfileViewState extends ConsumerState<PublicProfileView> {
  late Future<PublicReaderProfile?> _future;
  ShelfStatus? _statusFilter;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant PublicProfileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username != widget.username) {
      _future = _load();
    }
  }

  Future<PublicReaderProfile?> _load() {
    return ref
        .read(publicProfileRepositoryProvider)
        .fetchByUsername(widget.username);
  }

  Future<void> _copyShareLink(String username) async {
    final clean = username.trim().toLowerCase();
    final url = 'https://booknest-dashboard-opal.vercel.app/u/$clean';
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied public profile link: $url')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final isSignedIn = ref.watch(
      authViewModelProvider.select((s) => s.isAuthenticated),
    );

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Column(
        children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Row(
                  children: [
                    const BookNestLogoMark(size: 34, borderRadius: 8),
                    const SizedBox(width: 10),
                    Text(
                      'BookNest',
                      style: BookNestTypography.sans(
                        fontSize: 16,
                        color: palette.inkPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '@${widget.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BookNestTypography.sans(
                          fontSize: 13,
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      key: const ValueKey('public_profile_copy_link_btn'),
                      onPressed: () => _copyShareLink(widget.username),
                      icon: const Icon(LucideIcons.share2, size: 15),
                      label: const Text('Copy link'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('public_profile_nav_btn'),
                      onPressed: () =>
                          context.go(isSignedIn ? '/dashboard' : '/login'),
                      child: Text(isSignedIn ? 'Dashboard' : 'Sign In'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<PublicReaderProfile?>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const PublicProfileSkeleton();
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.bookX,
                            size: 36,
                            color: palette.inkMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Unable to load reader profile',
                            style: BookNestTypography.serif(
                              fontSize: 22,
                              color: palette.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => setState(() => _future = _load()),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final bundle = snapshot.data;
                if (bundle == null) {
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Container(
                        margin: const EdgeInsets.all(24),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.lock,
                              size: 32,
                              color: palette.inkMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Profile unavailable',
                              style: BookNestTypography.serif(
                                fontSize: 22,
                                color: palette.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'No public reader profile was found for @${widget.username}.',
                              textAlign: TextAlign.center,
                              style: BookNestTypography.sans(
                                fontSize: 13.5,
                                color: palette.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return _PublicProfileBody(
                  bundle: bundle,
                  statusFilter: _statusFilter,
                  onSelectFilter: (status) =>
                      setState(() => _statusFilter = status),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PublicProfileBody extends StatelessWidget {
  const _PublicProfileBody({
    required this.bundle,
    required this.statusFilter,
    required this.onSelectFilter,
  });

  final PublicReaderProfile bundle;
  final ShelfStatus? statusFilter;
  final ValueChanged<ShelfStatus?> onSelectFilter;

  @override
  Widget build(BuildContext context) {
    final profile = bundle.profile;
    final analytics = bundle.analytics;
    final filteredBooks = statusFilter == null
        ? bundle.books
        : bundle.books.where((b) => b.shelfStatus == statusFilter).toList();
    final reviewsByBookId = {for (final r in bundle.reviews) r.bookId: r};
    final booksById = {for (final b in bundle.books) b.bookId: b};

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 820;
              final headerCard = _ReaderIdentityCard(
                profile: profile,
                analytics: analytics,
                meanScore: bundle.meanScore,
              );
              final statsCard = _MalStatsSummaryCard(bundle: bundle);
              final catalogSection = _CatalogSection(
                books: filteredBooks,
                allBooksCount: bundle.books.length,
                bundle: bundle,
                reviewsByBookId: reviewsByBookId,
                statusFilter: statusFilter,
                onSelectFilter: onSelectFilter,
              );
              final reviewsSection = _ReviewsAndQuotesSection(
                reviews: bundle.reviews,
                booksById: booksById,
              );

              if (isDesktop) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerCard,
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: catalogSection),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              statsCard,
                              if (bundle.reviews.isNotEmpty) ...[
                                const SizedBox(height: 20),
                                reviewsSection,
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  headerCard,
                  const SizedBox(height: 18),
                  statsCard,
                  const SizedBox(height: 18),
                  catalogSection,
                  if (bundle.reviews.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    reviewsSection,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReaderIdentityCard extends StatelessWidget {
  const _ReaderIdentityCard({
    required this.profile,
    required this.analytics,
    required this.meanScore,
  });

  final UserProfile profile;
  final ReadingAnalytics analytics;
  final double meanScore;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final tier = ReadingTierBadge.fromCompletedCount(
      analytics.totalBooksFinished,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: palette.surfaceTinted,
            backgroundImage: profile.avatarUrl.isNotEmpty
                ? CachedNetworkImageProvider(profile.avatarUrl)
                : null,
            child: profile.avatarUrl.isEmpty
                ? Text(
                    profile.displayName.trim().isNotEmpty
                        ? profile.displayName.trim()[0].toUpperCase()
                        : 'R',
                    style: BookNestTypography.serif(
                      fontSize: 24,
                      color: palette.inkPrimary,
                    ),
                  )
                : null,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      profile.displayName,
                      style: BookNestTypography.serif(
                        fontSize: 26,
                        color: palette.inkPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceTinted,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: palette.border),
                      ),
                      child: Text(
                        tier.title,
                        style: BookNestTypography.sans(
                          fontSize: 12,
                          color: palette.terracotta,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '@${profile.username} · Joined ${DateFormat('MMM yyyy').format(profile.createdAt)}',
                  style: BookNestTypography.sans(
                    fontSize: 13,
                    color: palette.inkMuted,
                  ),
                ),
                if (profile.bio.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    profile.bio.trim(),
                    style: BookNestTypography.sans(
                      fontSize: 13.5,
                      color: palette.inkSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MalStatsSummaryCard extends StatelessWidget {
  const _MalStatsSummaryCard({required this.bundle});

  final PublicReaderProfile bundle;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final total = bundle.books.length;
    final readingFlex = bundle.currentlyReadingCount;
    final completedFlex = bundle.completedCount;
    final wantFlex = bundle.wantToReadCount;
    final analytics = bundle.analytics;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Book Statistics',
            style: BookNestTypography.serif(
              fontSize: 20,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatMetric(
                  label: 'Mean score',
                  value: bundle.meanScore > 0
                      ? bundle.meanScore.toStringAsFixed(1)
                      : '—',
                ),
              ),
              Expanded(
                child: _StatMetric(
                  label: 'Annual goal',
                  value:
                      '${analytics.booksFinishedThisYear} / ${analytics.annualGoal}',
                ),
              ),
              Expanded(
                child: _StatMetric(
                  label: 'Pages read',
                  value: '${analytics.totalPagesThisYear}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: total == 0
                  ? ColoredBox(color: palette.surfaceTinted)
                  : Row(
                      children: [
                        if (readingFlex > 0)
                          Expanded(
                            flex: readingFlex,
                            child: ColoredBox(color: palette.terracotta),
                          ),
                        if (completedFlex > 0)
                          Expanded(
                            flex: completedFlex,
                            child: ColoredBox(color: palette.sage),
                          ),
                        if (wantFlex > 0)
                          Expanded(
                            flex: wantFlex,
                            child: ColoredBox(color: palette.teal),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          _LegendRow(
            color: palette.terracotta,
            label: 'Reading',
            count: bundle.currentlyReadingCount,
          ),
          const SizedBox(height: 6),
          _LegendRow(
            color: palette.sage,
            label: 'Completed',
            count: bundle.completedCount,
          ),
          const SizedBox(height: 6),
          _LegendRow(
            color: palette.teal,
            label: 'Plan to read',
            count: bundle.wantToReadCount,
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 8),
          _LegendRow(
            color: palette.inkMuted,
            label: 'Total entries',
            count: total,
          ),
        ],
      ),
    );
  }
}

class _StatMetric extends StatelessWidget {
  const _StatMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: BookNestTypography.sans(
            fontSize: 12,
            color: palette.inkMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: BookNestTypography.sans(
            fontSize: 20,
            color: palette.inkPrimary,
            fontWeight: FontWeight.w500,
            tabularFigures: true,
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.count,
  });

  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: BookNestTypography.sans(
              fontSize: 13,
              color: palette.inkSecondary,
            ),
          ),
        ),
        Text(
          '$count',
          style: BookNestTypography.sans(
            fontSize: 13,
            color: palette.inkPrimary,
            fontWeight: FontWeight.w500,
            tabularFigures: true,
          ),
        ),
      ],
    );
  }
}

class _CatalogSection extends StatelessWidget {
  const _CatalogSection({
    required this.books,
    required this.allBooksCount,
    required this.bundle,
    required this.reviewsByBookId,
    required this.statusFilter,
    required this.onSelectFilter,
  });

  final List<Book> books;
  final int allBooksCount;
  final PublicReaderProfile bundle;
  final Map<String, Review> reviewsByBookId;
  final ShelfStatus? statusFilter;
  final ValueChanged<ShelfStatus?> onSelectFilter;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reading List',
            style: BookNestTypography.serif(
              fontSize: 20,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterTab(
                  label: 'All ($allBooksCount)',
                  selected: statusFilter == null,
                  onTap: () => onSelectFilter(null),
                ),
                const SizedBox(width: 8),
                _FilterTab(
                  label: 'Reading (${bundle.currentlyReadingCount})',
                  selected: statusFilter == ShelfStatus.currentlyReading,
                  onTap: () => onSelectFilter(ShelfStatus.currentlyReading),
                ),
                const SizedBox(width: 8),
                _FilterTab(
                  label: 'Completed (${bundle.completedCount})',
                  selected: statusFilter == ShelfStatus.completed,
                  onTap: () => onSelectFilter(ShelfStatus.completed),
                ),
                const SizedBox(width: 8),
                _FilterTab(
                  label: 'Plan to read (${bundle.wantToReadCount})',
                  selected: statusFilter == ShelfStatus.wantToRead,
                  onTap: () => onSelectFilter(ShelfStatus.wantToRead),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (books.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No entries in this shelf yet',
                style: BookNestTypography.sans(
                  fontSize: 13.5,
                  color: palette.inkMuted,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: books.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 20, color: palette.border),
              itemBuilder: (context, index) {
                final book = books[index];
                final review = reviewsByBookId[book.bookId];
                final score = (review?.starRating ?? 0) > 0
                    ? review!.starRating.toDouble()
                    : book.rating;
                final statusColor = switch (book.shelfStatus) {
                  ShelfStatus.currentlyReading => palette.terracotta,
                  ShelfStatus.completed => palette.sage,
                  ShelfStatus.wantToRead => palette.teal,
                };
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    BookCoverWidget(
                      coverUrl: book.coverUrl,
                      title: book.title,
                      author: book.author,
                      genre: book.genre,
                      width: 44,
                      height: 64,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: BookNestTypography.serif(
                              fontSize: 16,
                              color: palette.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${book.author} · ${book.genre}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: BookNestTypography.sans(
                              fontSize: 12.5,
                              color: palette.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  book.shelfStatus.displayLabel,
                                  style: BookNestTypography.sans(
                                    fontSize: 11,
                                    color: statusColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${book.currentPage} / ${book.totalPages} p.',
                                style: BookNestTypography.sans(
                                  fontSize: 12,
                                  color: palette.inkMuted,
                                  tabularFigures: true,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.star,
                              size: 14,
                              color: score > 0
                                  ? palette.gold
                                  : palette.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              score > 0 ? score.toStringAsFixed(1) : '—',
                              style: BookNestTypography.sans(
                                fontSize: 14,
                                color: palette.inkPrimary,
                                fontWeight: FontWeight.w500,
                                tabularFigures: true,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${book.calculatePercentage().round()}%',
                          style: BookNestTypography.sans(
                            fontSize: 11.5,
                            color: palette.inkMuted,
                            tabularFigures: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: palette.terracotta,
      labelStyle: BookNestTypography.sans(
        fontSize: 12.5,
        color: selected ? Colors.white : palette.inkSecondary,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class _ReviewsAndQuotesSection extends StatelessWidget {
  const _ReviewsAndQuotesSection({
    required this.reviews,
    required this.booksById,
  });

  final List<Review> reviews;
  final Map<String, Book> booksById;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final entries = reviews
        .where((r) => r.reviewText.trim().isNotEmpty || r.quotes.isNotEmpty)
        .toList();
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reviews & Notes',
            style: BookNestTypography.serif(
              fontSize: 20,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) Divider(height: 20, color: palette.border),
            _ReviewItem(
              review: entries[i],
              bookTitle: booksById[entries[i].bookId]?.title ?? 'Book',
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewItem extends StatelessWidget {
  const _ReviewItem({required this.review, required this.bookTitle});

  final Review review;
  final String bookTitle;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                bookTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BookNestTypography.sans(
                  fontSize: 13.5,
                  color: palette.inkPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (review.starRating > 0) ...[
              Icon(LucideIcons.star, size: 13, color: palette.gold),
              const SizedBox(width: 4),
              Text(
                '${review.starRating}/5',
                style: BookNestTypography.sans(
                  fontSize: 12,
                  color: palette.inkSecondary,
                  tabularFigures: true,
                ),
              ),
            ],
          ],
        ),
        if (review.reviewText.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            review.reviewText.trim(),
            style: BookNestTypography.sans(
              fontSize: 13,
              color: palette.inkSecondary,
              height: 1.45,
            ),
          ),
        ],
        if (review.quotes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.only(left: 10),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: palette.terracotta, width: 2),
              ),
            ),
            child: Text(
              '"${review.quotes.first}"',
              style: BookNestTypography.serif(
                fontSize: 14,
                color: palette.inkPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
