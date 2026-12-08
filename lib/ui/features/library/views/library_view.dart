import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/use_cases/filter_and_sort_catalog_use_case.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:booknest/ui/core/widgets/booknest_skeleton.dart';
import 'package:booknest/ui/core/widgets/editorial_empty_state.dart';
import 'package:booknest/ui/core/widgets/star_rating_bar.dart';
import 'package:booknest/ui/features/library/views/shelf_manager_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Multi-shelf personal catalog screen with real-time search, filters, and sort.
class LibraryView extends ConsumerStatefulWidget {
  /// Creates a [LibraryView].
  const LibraryView({
    super.key,
    required this.onOpenBook,
    required this.onAddBook,
  });

  /// Navigates to the Book Details view for a selected `bookId`.
  final ValueChanged<String> onOpenBook;

  /// Navigates to the Add Book workflow.
  final VoidCallback onAddBook;

  @override
  ConsumerState<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends ConsumerState<LibraryView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(libraryViewModelProvider.notifier).loadLibrary(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openShelfManager() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: BookNestPalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const ShelfManagerSheet(),
    );
  }

  void _openFilterSheet() {
    final libState = ref.read(libraryViewModelProvider);
    final genres = libState.availableGenres;
    var tempGenre = libState.selectedGenre;
    var tempMinRating = libState.minRating ?? 0.0;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: BookNestPalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final palette = BookNestPalette.of(context);
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filter Catalog',
                    style: BookNestTypography.serif(
                      fontSize: 22,
                      color: palette.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Genre',
                    style: BookNestTypography.sans(
                      fontSize: 13,
                      color: palette.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All Genres'),
                        selected: tempGenre == null,
                        onSelected: (_) =>
                            setModalState(() => tempGenre = null),
                      ),
                      for (final genre in genres)
                        ChoiceChip(
                          key: ValueKey('filter_genre_$genre'),
                          label: Text(genre),
                          selected: tempGenre == genre,
                          onSelected: (_) =>
                              setModalState(() => tempGenre = genre),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Minimum Star Rating',
                    style: BookNestTypography.sans(
                      fontSize: 13,
                      color: palette.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final rating in const [0.0, 3.0, 4.0, 5.0])
                        Semantics(
                          label: rating == 0
                              ? 'Any rating'
                              : '${rating.toInt()} or more stars',
                          child: ChoiceChip(
                            key: ValueKey('filter_rating_${rating.toInt()}'),
                            label: Text(
                              rating == 0 ? 'Any' : '${rating.toInt()}+ ★',
                            ),
                            selected: tempMinRating == rating,
                            onSelected: (_) =>
                                setModalState(() => tempMinRating = rating),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            ref
                                .read(libraryViewModelProvider.notifier)
                                .setAdvancedFilters(
                                  genre: null,
                                  minRating: null,
                                );
                            Navigator.of(context).pop();
                          },
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('apply_filters_btn'),
                          onPressed: () {
                            ref
                                .read(libraryViewModelProvider.notifier)
                                .setAdvancedFilters(
                                  genre: tempGenre,
                                  minRating: tempMinRating > 0
                                      ? tempMinRating
                                      : null,
                                );
                            Navigator.of(context).pop();
                          },
                          child: const Text('Apply Filters'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final state = ref.watch(libraryViewModelProvider);
    final notifier = ref.read(libraryViewModelProvider.notifier);
    final books = notifier.filteredBooks;
    final hasActiveAdvanced =
        state.selectedGenre != null || (state.minRating ?? 0) > 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bottomPadding = constraints.maxWidth > 600 ? 32.0 : 108.0;

        return SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      20.w.clamp(16, 28),
                      16,
                      20.w.clamp(16, 28),
                      0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Library',
                                style: BookNestTypography.serif(
                                  fontSize: 28,
                                  color: palette.inkPrimary,
                                ),
                              ),
                              Text(
                                '${state.allBooks.length} volumes across ${state.shelves.length} shelves',
                                style: BookNestTypography.sans(
                                  fontSize: 12.5,
                                  color: palette.inkSecondary,
                                  tabularFigures: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('manage_shelves_btn'),
                          onPressed: _openShelfManager,
                          icon: const Icon(LucideIcons.libraryBig, size: 16),
                          label: const Text('Shelves'),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          key: const ValueKey('toggle_view_mode_btn'),
                          tooltip: state.isGridView
                              ? 'Switch to list view'
                              : 'Switch to grid view',
                          onPressed: notifier.toggleViewMode,
                          icon: Icon(
                            state.isGridView
                                ? LucideIcons.list
                                : LucideIcons.layoutGrid,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w.clamp(16, 28),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('library_search_input'),
                            controller: _searchController,
                            onChanged: notifier.setSearchQuery,
                            decoration: InputDecoration(
                              hintText: 'Search books, authors, or ISBN',
                              prefixIcon: const Icon(
                                LucideIcons.search,
                                size: 18,
                              ),
                              suffixIcon: state.searchQuery.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(LucideIcons.x, size: 16),
                                      onPressed: () {
                                        _searchController.clear();
                                        notifier.setSearchQuery('');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          key: const ValueKey('library_filter_btn'),
                          tooltip: 'Filter catalog',
                          style: IconButton.styleFrom(
                            backgroundColor: hasActiveAdvanced
                                ? palette.terracotta.withValues(alpha: 0.16)
                                : palette.surface,
                            foregroundColor: hasActiveAdvanced
                                ? palette.terracotta
                                : palette.inkPrimary,
                            side: BorderSide(color: palette.border),
                          ),
                          onPressed: _openFilterSheet,
                          icon: const Icon(
                            LucideIcons.slidersHorizontal,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 6),
                        PopupMenuButton<CatalogSortOption>(
                          key: const ValueKey('library_sort_btn'),
                          tooltip: 'Sort catalog',
                          initialValue: state.sortOption,
                          onSelected: notifier.setSortOption,
                          icon: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: palette.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: palette.border),
                            ),
                            child: const Icon(
                              LucideIcons.arrowUpDown,
                              size: 18,
                            ),
                          ),
                          itemBuilder: (_) => [
                            for (final opt in CatalogSortOption.values)
                              PopupMenuItem(
                                key: ValueKey('sort_${opt.name}'),
                                value: opt,
                                child: Row(
                                  children: [
                                    if (state.sortOption == opt)
                                      Icon(
                                        LucideIcons.check,
                                        size: 15,
                                        color: palette.terracotta,
                                      )
                                    else
                                      const SizedBox(width: 15),
                                    const SizedBox(width: 8),
                                    Text(opt.label),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    key: const ValueKey('library_shelf_strip'),
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w.clamp(16, 28),
                    ),
                    child: Row(
                      children: [
                        _ShelfFilterPill(
                          key: const ValueKey('shelf_tab_all'),
                          label: 'All (${state.allBooks.length})',
                          selected:
                              state.selectedStatus == null &&
                              state.selectedCustomShelfId == null,
                          onTap: () => notifier.selectStatusFilter(null),
                        ),
                        const SizedBox(width: 8),
                        for (final shelf in state.shelves) ...[
                          _ShelfFilterPill(
                            key: ValueKey('shelf_tab_${shelf.shelfName}'),
                            label: '${shelf.shelfName} (${shelf.bookCount})',
                            selected:
                                shelf.isDefault && shelf.systemStatus != null
                                ? state.selectedStatus == shelf.systemStatus
                                : state.selectedCustomShelfId == shelf.shelfId,
                            onTap: () {
                              if (shelf.isDefault &&
                                  shelf.systemStatus != null) {
                                notifier.selectStatusFilter(shelf.systemStatus);
                              } else {
                                notifier.selectCustomShelfFilter(shelf.shelfId);
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: RefreshIndicator(
                      color: palette.terracotta,
                      onRefresh: notifier.loadLibrary,
                      child: state.isLoading && state.allBooks.isEmpty
                          ? const LibrarySkeleton()
                          : books.isEmpty
                          ? ListView(
                              padding: EdgeInsets.fromLTRB(
                                20.w.clamp(16, 28),
                                24,
                                20.w.clamp(16, 28),
                                bottomPadding,
                              ),
                              children: [
                                EditorialEmptyState(
                                  icon: LucideIcons.libraryBig,
                                  title: state.allBooks.isEmpty
                                      ? 'No books in your library yet'
                                      : 'No matching books found',
                                  message: state.allBooks.isEmpty
                                      ? 'Use + to scan an ISBN or add your first book'
                                      : 'Try clearing a filter or searching another title or author',
                                  actionLabel: state.allBooks.isEmpty
                                      ? 'Add Book'
                                      : 'Clear Filters',
                                  onAction: state.allBooks.isEmpty
                                      ? widget.onAddBook
                                      : () {
                                          _searchController.clear();
                                          notifier.clearFilters();
                                        },
                                ),
                              ],
                            )
                          : state.isGridView
                          ? GridView.builder(
                              padding: EdgeInsets.fromLTRB(
                                20.w.clamp(16, 28),
                                4,
                                20.w.clamp(16, 28),
                                bottomPadding,
                              ),
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 210,
                                    mainAxisSpacing: 14,
                                    crossAxisSpacing: 14,
                                    childAspectRatio: 0.62,
                                  ),
                              itemCount: books.length,
                              itemBuilder: (context, index) => _BookGridCard(
                                book: books[index],
                                onTap: () =>
                                    widget.onOpenBook(books[index].bookId),
                              ),
                            )
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(
                                20.w.clamp(16, 28),
                                4,
                                20.w.clamp(16, 28),
                                bottomPadding,
                              ),
                              itemCount: books.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) => _BookListCard(
                                book: books[index],
                                onTap: () =>
                                    widget.onOpenBook(books[index].bookId),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShelfFilterPill extends StatelessWidget {
  const _ShelfFilterPill({
    super.key,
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
    final selectedBg = Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: selectedBg,
      backgroundColor: palette.surface,
      labelStyle: BookNestTypography.sans(
        fontSize: 12.5,
        color: selected ? Colors.white : palette.inkPrimary,
        fontWeight: FontWeight.w600,
        tabularFigures: true,
      ),
      side: BorderSide(color: selected ? selectedBg : palette.border),
      onSelected: (_) => onTap(),
    );
  }
}

class _BookListCard extends StatelessWidget {
  const _BookListCard({required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final pct = book.calculatePercentage();
    final statusColor = switch (book.shelfStatus) {
      ShelfStatus.completed => palette.sage,
      ShelfStatus.currentlyReading => palette.terracotta,
      ShelfStatus.wantToRead => palette.teal,
    };

    return InkWell(
      key: ValueKey('book_card_${book.bookId}'),
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            BookCoverWidget(
              title: book.title,
              author: book.author,
              coverUrl: book.coverUrl,
              genre: book.genre,
              width: 64,
              height: 96,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          book.shelfStatus.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BookNestTypography.sans(
                            fontSize: 11.5,
                            color: palette.inkSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '· ${book.genre}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BookNestTypography.sans(
                            fontSize: 11.5,
                            color: palette.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BookNestTypography.serif(
                      fontSize: 17.5,
                      color: palette.inkPrimary,
                    ),
                  ),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BookNestTypography.sans(
                      fontSize: 12.5,
                      color: palette.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: pct / 100.0,
                            minHeight: 5,
                            backgroundColor: palette.border,
                            color: statusColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${pct.round()}%',
                        style: BookNestTypography.sans(
                          fontSize: 11.5,
                          color: palette.inkSecondary,
                          fontWeight: FontWeight.w700,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                  if (book.rating > 0) ...[
                    const SizedBox(height: 6),
                    StarRatingBar(rating: book.rating, iconSize: 14),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookGridCard extends StatelessWidget {
  const _BookGridCard({required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return InkWell(
      key: ValueKey('book_grid_card_${book.bookId}'),
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: BookCoverWidget(
                  title: book.title,
                  author: book.author,
                  coverUrl: book.coverUrl,
                  genre: book.genre,
                  width: 104,
                  height: 152,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: BookNestTypography.serif(
                fontSize: 14.5,
                color: palette.inkPrimary,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BookNestTypography.sans(
                fontSize: 11.5,
                color: palette.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: book.calculatePercentage() / 100.0,
                minHeight: 4,
                backgroundColor: palette.border,
                color: palette.terracotta,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
