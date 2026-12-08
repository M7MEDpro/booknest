import 'package:booknest/domain/models/book.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:booknest/ui/core/widgets/editorial_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Currently Reading hero carousel section displayed on the Reading Dashboard.
class CurrentlyReadingSection extends StatelessWidget {
  /// Creates a [CurrentlyReadingSection].
  const CurrentlyReadingSection({
    super.key,
    required this.books,
    required this.controller,
    required this.activeIndex,
    required this.onPageChanged,
    required this.onOpenBook,
    required this.onLogProgress,
    required this.onAddBook,
  });

  /// Books currently being read by the user.
  final List<Book> books;

  /// Carousel page controller used when multiple active books exist.
  final PageController controller;

  /// Zero-based index of the currently focused hero card.
  final int activeIndex;

  /// Callback invoked when the reader swipes between active books.
  final ValueChanged<int> onPageChanged;

  /// Opens Book Details for the selected `bookId`.
  final ValueChanged<String> onOpenBook;

  /// Opens the quick progress logging modal for a selected [Book].
  final ValueChanged<Book> onLogProgress;

  /// Navigates to the Add Book workflow when no active books exist.
  final VoidCallback onAddBook;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Currently reading',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BookNestTypography.serif(
                  fontSize: 20,
                  color: palette.inkPrimary,
                ),
              ),
            ),
            if (books.length > 1) ...[
              const SizedBox(width: 8),
              Text(
                '${(activeIndex.clamp(0, books.length - 1)) + 1} of ${books.length}',
                style: BookNestTypography.sans(
                  fontSize: 12,
                  color: palette.inkSecondary,
                  tabularFigures: true,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (books.isEmpty)
          EditorialEmptyState(
            icon: LucideIcons.bookOpen,
            title: 'No books currently open',
            message:
                'Add a book by ISBN or title to start logging pages and reading sessions',
            actionLabel: 'Add your first book',
            onAction: onAddBook,
          )
        else if (books.length == 1)
          _CurrentlyReadingHeroCard(
            book: books.first,
            onOpenBook: () => onOpenBook(books.first.bookId),
            onLogProgress: () => onLogProgress(books.first),
          )
        else
          SizedBox(
            height: 256,
            child: PageView.builder(
              controller: controller,
              itemCount: books.length,
              onPageChanged: onPageChanged,
              itemBuilder: (context, index) {
                final book = books[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _CurrentlyReadingHeroCard(
                    book: book,
                    onOpenBook: () => onOpenBook(book.bookId),
                    onLogProgress: () => onLogProgress(book),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _CurrentlyReadingHeroCard extends StatelessWidget {
  const _CurrentlyReadingHeroCard({
    required this.book,
    required this.onOpenBook,
    required this.onLogProgress,
  });

  final Book book;
  final VoidCallback onOpenBook;
  final VoidCallback onLogProgress;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final pct = book.calculatePercentage();
    final isLight = Theme.of(context).brightness == Brightness.light;

    return InkWell(
      key: ValueKey('dashboard_hero_${book.bookId}'),
      borderRadius: BorderRadius.circular(16),
      onTap: onOpenBook,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
          boxShadow: isLight
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            BookCoverWidget(
              title: book.title,
              author: book.author,
              coverUrl: book.coverUrl,
              genre: book.genre,
              width: 90,
              height: 136,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surfaceTinted,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            book.genre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: BookNestTypography.sans(
                              fontSize: 11,
                              color: palette.inkSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${pct.round()}%',
                        style: BookNestTypography.sans(
                          fontSize: 13,
                          color: palette.terracotta,
                          fontWeight: FontWeight.w500,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BookNestTypography.serif(
                      fontSize: 18,
                      color: palette.inkPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BookNestTypography.sans(
                      fontSize: 13,
                      color: palette.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct / 100.0,
                      minHeight: 6,
                      backgroundColor: palette.border,
                      color: palette.terracotta,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        '${book.currentPage} / ${book.totalPages} p.',
                        style: BookNestTypography.sans(
                          fontSize: 12,
                          color: palette.inkSecondary,
                          fontWeight: FontWeight.w500,
                          tabularFigures: true,
                        ),
                      ),
                      FilledButton.tonal(
                        key: ValueKey('dashboard_log_btn_${book.bookId}'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                        onPressed: onLogProgress,
                        child: const Text('Update Progress'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
