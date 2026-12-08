import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';

/// Sorting criteria supported by the library catalog browser.
enum CatalogSortOption {
  /// Orders books by most recent reading activity first.
  recentlyRead('Recently Read'),

  /// Orders books from highest to lowest completion percentage.
  completionPercent('Completion %'),

  /// Orders books from newest to oldest publication year.
  publicationYear('Publication Year'),

  /// Orders books alphabetically by title (A–Z).
  titleAsc('Title A–Z');

  /// Creates a [CatalogSortOption] with a human-readable [label].
  const CatalogSortOption(this.label);

  /// Display label shown in sort menus.
  final String label;
}

/// Filters and sorts a personal book catalog across multiple criteria.
class FilterAndSortCatalogUseCase {
  /// Creates a [FilterAndSortCatalogUseCase].
  const FilterAndSortCatalogUseCase();

  /// Returns books matching [query], [shelfStatus], [customShelfBookIds],
  /// [genre], and [minRating], sorted by [sortOption].
  List<Book> execute({
    required List<Book> books,
    String query = '',
    ShelfStatus? shelfStatus,
    Set<String>? customShelfBookIds,
    String? genre,
    double? minRating,
    CatalogSortOption sortOption = CatalogSortOption.recentlyRead,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final normalizedGenre = genre?.trim().toLowerCase();

    final filtered = books.where((book) {
      if (shelfStatus != null && book.shelfStatus != shelfStatus) {
        return false;
      }
      if (customShelfBookIds != null &&
          !customShelfBookIds.contains(book.bookId)) {
        return false;
      }
      if (normalizedGenre != null &&
          normalizedGenre.isNotEmpty &&
          book.genre.toLowerCase() != normalizedGenre) {
        return false;
      }
      if (minRating != null && minRating > 0 && book.rating < minRating) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final matchesTitle = book.title.toLowerCase().contains(normalizedQuery);
        final matchesAuthor = book.author.toLowerCase().contains(
          normalizedQuery,
        );
        final matchesGenre = book.genre.toLowerCase().contains(normalizedQuery);
        final matchesIsbn = book.isbn.toLowerCase().contains(normalizedQuery);
        if (!matchesTitle && !matchesAuthor && !matchesGenre && !matchesIsbn) {
          return false;
        }
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (sortOption) {
        case CatalogSortOption.recentlyRead:
          final dateA = a.lastReadAt ?? a.createdAt;
          final dateB = b.lastReadAt ?? b.createdAt;
          final cmp = dateB.compareTo(dateA);
          return cmp != 0
              ? cmp
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case CatalogSortOption.completionPercent:
          final pctCmp = b.calculatePercentage().compareTo(
            a.calculatePercentage(),
          );
          return pctCmp != 0
              ? pctCmp
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case CatalogSortOption.publicationYear:
          final yearA = a.publicationYear ?? 0;
          final yearB = b.publicationYear ?? 0;
          final yearCmp = yearB.compareTo(yearA);
          return yearCmp != 0
              ? yearCmp
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case CatalogSortOption.titleAsc:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });

    return filtered;
  }
}
