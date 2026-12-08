import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:booknest/ui/core/widgets/monthly_velocity_chart.dart';
import 'package:booknest/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Horizontal shelf overview chips linking directly into filtered Library views.
class ShelfOverviewSection extends StatelessWidget {
  /// Creates a [ShelfOverviewSection].
  const ShelfOverviewSection({
    super.key,
    required this.shelves,
    required this.totalBooks,
    required this.onSelectStatus,
    required this.onSelectCustomShelf,
  });

  /// All system and custom shelves owned by the reader.
  final List<Shelf> shelves;

  /// Total volume count displayed on the All Books item.
  final int totalBooks;

  /// Opens Library filtered by a [ShelfStatus] (or `null` for all books).
  final ValueChanged<ShelfStatus?>? onSelectStatus;

  /// Opens Library filtered by a custom `shelfId`.
  final ValueChanged<String>? onSelectCustomShelf;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your shelves',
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
              _ShelfOverviewChip(
                label: 'All books',
                count: totalBooks,
                dotColor: palette.teal,
                onTap: onSelectStatus == null
                    ? null
                    : () => onSelectStatus!(null),
              ),
              const SizedBox(width: 8),
              for (final shelf in shelves) ...[
                _ShelfOverviewChip(
                  label: shelf.shelfName,
                  count: shelf.bookCount,
                  dotColor: shelf.isDefault ? palette.terracotta : palette.sage,
                  onTap: (onSelectStatus == null && onSelectCustomShelf == null)
                      ? null
                      : () {
                          if (shelf.isDefault && shelf.systemStatus != null) {
                            onSelectStatus?.call(shelf.systemStatus);
                          } else {
                            onSelectCustomShelf?.call(shelf.shelfId);
                          }
                        },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ShelfOverviewChip extends StatelessWidget {
  const _ShelfOverviewChip({
    required this.label,
    required this.count,
    required this.dotColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color dotColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final chip = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: BookNestTypography.sans(
                fontSize: 13,
                color: palette.inkPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: BookNestTypography.sans(
                fontSize: 12,
                color: palette.inkMuted,
                fontWeight: FontWeight.w500,
                tabularFigures: true,
              ),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) {
      return chip;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: chip,
    );
  }
}

/// Compact 6-month velocity bar preview card linking to the full Analytics tab.
class VelocityPreviewCard extends StatelessWidget {
  /// Creates a [VelocityPreviewCard].
  const VelocityPreviewCard({
    super.key,
    required this.analytics,
    required this.onOpenAnalytics,
    this.showDetailsAction = true,
  });

  /// Analytics snapshot powering the preview bars.
  final ReadingAnalytics analytics;

  /// Navigates to the Analytics screen.
  final VoidCallback onOpenAnalytics;

  /// Whether to render the link into the full Analytics view.
  final bool showDetailsAction;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reading velocity',
                      style: BookNestTypography.serif(
                        fontSize: 19,
                        color: palette.inkPrimary,
                      ),
                    ),
                    Text(
                      '${analytics.selectedYear} monthly pages',
                      style: BookNestTypography.sans(
                        fontSize: 12,
                        color: palette.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (showDetailsAction)
                TextButton.icon(
                  key: const ValueKey('dashboard_open_analytics_btn'),
                  onPressed: onOpenAnalytics,
                  icon: const Icon(LucideIcons.arrowRight, size: 15),
                  label: const Text('Details'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          MonthlyVelocityChart(
            monthlyStats: analytics.monthlyPages,
            height: 152,
            compactSixMonths: true,
          ),
        ],
      ),
    );
  }
}

/// Timeline card listing recent reading sessions logged by the user.
class RecentActivitySection extends StatelessWidget {
  /// Creates a [RecentActivitySection].
  const RecentActivitySection({
    super.key,
    required this.items,
    required this.onOpenBook,
  });

  /// Recent reading sessions joined with parent book metadata.
  final List<DashboardActivityItem> items;

  /// Opens Book Details for the selected `bookId`.
  final ValueChanged<String> onOpenBook;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent reading activity',
            style: BookNestTypography.serif(
              fontSize: 19,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Text(
              'No reading sessions logged yet. Log a book page update to build your timeline',
              style: BookNestTypography.sans(
                fontSize: 13,
                color: palette.inkSecondary,
              ),
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onOpenBook(items[i].session.bookId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      BookCoverWidget(
                        title: items[i].bookTitle,
                        author: items[i].bookAuthor,
                        coverUrl: items[i].coverUrl,
                        genre: items[i].genre,
                        width: 34,
                        height: 50,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].bookTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BookNestTypography.sans(
                                fontSize: 14,
                                color: palette.inkPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              DateFormat(
                                'MMM d · h:mm a',
                              ).format(items[i].session.sessionDate.toLocal()),
                              style: BookNestTypography.sans(
                                fontSize: 12,
                                color: palette.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '+${items[i].session.getPagesRead()} p.',
                        style: BookNestTypography.sans(
                          fontSize: 13,
                          color: palette.terracotta,
                          fontWeight: FontWeight.w500,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (i < items.length - 1) const Divider(height: 12),
            ],
        ],
      ),
    );
  }
}

/// Horizontal strip of saved memorable quotes across completed or reviewed books.
class QuotesStripSection extends StatelessWidget {
  /// Creates a [QuotesStripSection].
  const QuotesStripSection({
    super.key,
    required this.quotes,
    required this.onOpenBook,
  });

  /// Saved quotes enriched with parent book info.
  final List<DashboardQuoteItem> quotes;

  /// Opens Book Details for the quote's source `bookId`.
  final ValueChanged<String> onOpenBook;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    if (quotes.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Saved excerpts',
          style: BookNestTypography.serif(
            fontSize: 19,
            color: palette.inkPrimary,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: quotes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = quotes[index];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onOpenBook(item.bookId),
                child: Container(
                  width: 260,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.surfaceTinted,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.only(left: 10),
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(
                                color: palette.terracotta,
                                width: 2,
                              ),
                            ),
                          ),
                          child: Text(
                            '“${item.quote}”',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: BookNestTypography.serif(
                              fontSize: 14.5,
                              color: palette.inkPrimary,
                              fontWeight: FontWeight.w400,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          BookCoverWidget(
                            title: item.bookTitle,
                            author: item.bookAuthor,
                            coverUrl: item.coverUrl,
                            genre: item.genre,
                            width: 20,
                            height: 30,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.bookTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BookNestTypography.sans(
                                fontSize: 12,
                                color: palette.inkSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Horizontal strip of queued Want to Read titles with quick start action.
class UpNextSection extends StatelessWidget {
  /// Creates an [UpNextSection].
  const UpNextSection({
    super.key,
    required this.books,
    required this.onOpenBook,
    required this.onStartReading,
  });

  /// Books currently sitting on the Want to Read shelf.
  final List<Book> books;

  /// Opens Book Details for a selected `bookId`.
  final ValueChanged<String> onOpenBook;

  /// Moves a queued [Book] onto Currently Reading immediately.
  final ValueChanged<Book> onStartReading;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    if (books.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Up next',
          style: BookNestTypography.serif(
            fontSize: 19,
            color: palette.inkPrimary,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 224,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: books.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final book = books[index];
              return SizedBox(
                width: 124,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => onOpenBook(book.bookId),
                      child: BookCoverWidget(
                        title: book.title,
                        author: book.author,
                        coverUrl: book.coverUrl,
                        genre: book.genre,
                        width: 112,
                        height: 136,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BookNestTypography.sans(
                        fontSize: 12.5,
                        color: palette.inkPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: () => onStartReading(book),
                      child: Text(
                        'Start reading',
                        style: BookNestTypography.sans(
                          fontSize: 12,
                          color: palette.terracotta,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
