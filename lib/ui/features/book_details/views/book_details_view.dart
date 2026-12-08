import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:booknest/ui/core/widgets/circular_reading_gauge.dart';
import 'package:booknest/ui/core/widgets/confetti_celebration_overlay.dart';
import 'package:booknest/ui/core/widgets/star_rating_bar.dart';
import 'package:booknest/ui/features/book_details/views/log_progress_sheet.dart';
import 'package:booknest/ui/features/book_details/views/review_editor_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Detailed book workspace with progress gauge, session logs, shelves, and review.
class BookDetailsView extends ConsumerStatefulWidget {
  /// Creates a [BookDetailsView] for [bookId].
  const BookDetailsView({
    super.key,
    required this.bookId,
    required this.onEditBook,
  });

  /// Identifier of the book to inspect.
  final String bookId;

  /// Navigates to the edit book form for [bookId].
  final Future<void> Function(String) onEditBook;

  @override
  ConsumerState<BookDetailsView> createState() => _BookDetailsViewState();
}

class _BookDetailsViewState extends ConsumerState<BookDetailsView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref
          .read(bookDetailsViewModelProvider.notifier)
          .loadBook(widget.bookId),
    );
  }

  Future<void> _openLogProgress(Book book) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BookNestPalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LogProgressSheet(
        book: book,
        onSubmit:
            ({
              required int inputPage,
              required int durationMinutes,
              required String notes,
            }) {
              return ref
                  .read(bookDetailsViewModelProvider.notifier)
                  .logProgress(
                    inputPage: inputPage,
                    durationMinutes: durationMinutes,
                    notes: notes,
                  );
            },
        onSessionExpired: () {
          if (mounted) {
            context.go('/login');
          }
        },
      ),
    );
  }

  Future<void> _openReviewEditor() async {
    final detailsState = ref.read(bookDetailsViewModelProvider);
    final notifier = ref.read(bookDetailsViewModelProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BookNestPalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ReviewEditorSheet(
        existingReview: detailsState.review,
        onSave: (payload) async {
          await notifier.saveReview(
            starRating: payload.starRating,
            reviewText: payload.reviewText,
            quotes: payload.quotes,
          );
        },
        onDelete: detailsState.review == null
            ? null
            : () => notifier.deleteReview(),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Book'),
        content: const Text(
          'Delete this book, its reading sessions, and its review permanently?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm_delete_book_btn'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(bookDetailsViewModelProvider.notifier).deleteCurrentBook();
      if (mounted) {
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final state = ref.watch(bookDetailsViewModelProvider);
    final notifier = ref.read(bookDetailsViewModelProvider.notifier);
    final book = state.book;

    return Stack(
      children: [
        Scaffold(
          backgroundColor: palette.canvas,
          appBar: AppBar(
            title: const Text('Book Details'),
            actions: [
              if (book != null) ...[
                IconButton(
                  key: const ValueKey('edit_book_btn'),
                  tooltip: 'Edit book',
                  onPressed: () async {
                    await widget.onEditBook(book.bookId);
                    await notifier.loadBook(widget.bookId);
                  },
                  icon: const Icon(LucideIcons.pencil, size: 19),
                ),
                IconButton(
                  key: const ValueKey('delete_book_btn'),
                  tooltip: 'Delete book',
                  onPressed: _confirmDelete,
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 19,
                    color: palette.crimson,
                  ),
                ),
              ],
            ],
          ),
          body: state.isLoading && book == null
              ? const Center(child: CircularProgressIndicator())
              : book == null
              ? const Center(child: Text('Book not found.'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Column(
                              children: [
                                BookCoverWidget(
                                  title: book.title,
                                  author: book.author,
                                  coverUrl: book.coverUrl,
                                  genre: book.genre,
                                  width: 142,
                                  height: 212,
                                  heroTag: 'cover_${book.bookId}',
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  book.title,
                                  textAlign: TextAlign.center,
                                  style: BookNestTypography.serif(
                                    fontSize: 26,
                                    color: palette.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  book.author,
                                  textAlign: TextAlign.center,
                                  style: BookNestTypography.sans(
                                    fontSize: 14.5,
                                    color: palette.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    _MetricPill(
                                      label: 'Rating',
                                      value: book.rating > 0
                                          ? '★ ${book.rating.toStringAsFixed(1)}'
                                          : 'Unrated',
                                    ),
                                    _MetricPill(
                                      label: 'Pages',
                                      value: '${book.totalPages}',
                                    ),
                                    _MetricPill(
                                      label: book.publicationYear != null
                                          ? '${book.publicationYear}'
                                          : 'Genre',
                                      value: book.genre,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              children: [
                                CircularReadingGauge(
                                  percentage: book.calculatePercentage(),
                                  size: 86,
                                  strokeWidth: 8,
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        book.shelfStatus.displayLabel,
                                        key: const ValueKey(
                                          'book_details_status_label',
                                        ),
                                        style: BookNestTypography.serif(
                                          fontSize: 20,
                                          color: palette.inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Page ${book.currentPage} of ${book.totalPages}',
                                        key: const ValueKey(
                                          'book_details_page_fraction',
                                        ),
                                        style: BookNestTypography.sans(
                                          fontSize: 13.5,
                                          color: palette.inkSecondary,
                                          tabularFigures: true,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      FilledButton.icon(
                                        key: const ValueKey(
                                          'open_log_progress_btn',
                                        ),
                                        onPressed: () => _openLogProgress(book),
                                        icon: const Icon(
                                          LucideIcons.bookOpen,
                                          size: 16,
                                        ),
                                        label: const Text('Update Progress'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Shelf Assignment',
                            style: BookNestTypography.serif(
                              fontSize: 19,
                              color: palette.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final status in ShelfStatus.values)
                                ChoiceChip(
                                  key: ValueKey(
                                    'status_chip_${status.dbValue}',
                                  ),
                                  label: Text(status.displayLabel),
                                  selected: book.shelfStatus == status,
                                  onSelected: (_) =>
                                      notifier.changeShelfStatus(status),
                                ),
                            ],
                          ),
                          if (state.customShelves.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final shelf in state.customShelves)
                                  FilterChip(
                                    key: ValueKey(
                                      'custom_shelf_chip_${shelf.shelfId}',
                                    ),
                                    label: Text(shelf.shelfName),
                                    selected: book.customShelfIds.contains(
                                      shelf.shelfId,
                                    ),
                                    onSelected: (_) => notifier
                                        .toggleCustomShelf(shelf.shelfId),
                                  ),
                              ],
                            ),
                          ],
                          if (book.description.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            Text(
                              'About this Book',
                              style: BookNestTypography.serif(
                                fontSize: 19,
                                color: palette.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              book.description,
                              style: BookNestTypography.sans(
                                fontSize: 14,
                                color: palette.inkSecondary,
                                height: 1.55,
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Review & Memorable Quotes',
                                  style: BookNestTypography.serif(
                                    fontSize: 19,
                                    color: palette.inkPrimary,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                key: const ValueKey('open_review_editor_btn'),
                                onPressed: _openReviewEditor,
                                icon: const Icon(LucideIcons.pencil, size: 15),
                                label: Text(
                                  state.review == null
                                      ? 'Write Review'
                                      : 'Edit Review',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (state.review == null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                'No review or saved quotes yet',
                                style: BookNestTypography.sans(
                                  fontSize: 13.5,
                                  color: palette.inkSecondary,
                                ),
                              ),
                            )
                          else
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: palette.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  StarRatingBar(
                                    rating: state.review!.starRating.toDouble(),
                                    iconSize: 20,
                                  ),
                                  if (state.review!.reviewText.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      state.review!.reviewText,
                                      style: BookNestTypography.sans(
                                        fontSize: 14,
                                        color: palette.inkPrimary,
                                        height: 1.5,
                                      ),
                                    ),
                                  ],
                                  if (state.review!.quotes.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    for (final quote in state.review!.quotes)
                                      Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: palette.surfaceTinted,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border(
                                            left: BorderSide(
                                              color: palette.terracotta,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '“$quote”',
                                          style: BookNestTypography.serif(
                                            fontSize: 14.5,
                                            color: palette.inkPrimary,
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          const SizedBox(height: 24),
                          Text(
                            'Reading Sessions (${state.sessions.length})',
                            style: BookNestTypography.serif(
                              fontSize: 19,
                              color: palette.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (state.sessions.isEmpty)
                            Text(
                              'No sessions logged yet',
                              style: BookNestTypography.sans(
                                fontSize: 13,
                                color: palette.inkSecondary,
                              ),
                            )
                          else
                            for (final session in state.sessions)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LucideIcons.bookOpen,
                                      size: 16,
                                      color: palette.terracotta,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Pages ${session.startPage} → ${session.endPage} (+${session.getPagesRead()})',
                                            style: BookNestTypography.sans(
                                              fontSize: 13.5,
                                              color: palette.inkPrimary,
                                              fontWeight: FontWeight.w600,
                                              tabularFigures: true,
                                            ),
                                          ),
                                          Text(
                                            '${DateFormat('MMM d, yyyy · h:mm a').format(session.sessionDate.toLocal())}'
                                            '${session.durationMinutes > 0 ? ' · ${session.durationMinutes}m' : ''}',
                                            style: BookNestTypography.sans(
                                              fontSize: 11.5,
                                              color: palette.inkSecondary,
                                            ),
                                          ),
                                          if (session.notes.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 4,
                                              ),
                                              child: Text(
                                                session.notes,
                                                style: BookNestTypography.sans(
                                                  fontSize: 12,
                                                  color: palette.inkSecondary,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        if (state.showCelebration && book != null)
          ConfettiCelebrationOverlay(
            bookTitle: book.title,
            onDismiss: notifier.dismissCelebration,
          ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: BookNestTypography.sans(
              fontSize: 13.5,
              color: palette.inkPrimary,
              fontWeight: FontWeight.w700,
              tabularFigures: true,
            ),
          ),
          Text(
            label,
            style: BookNestTypography.sans(
              fontSize: 11,
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
