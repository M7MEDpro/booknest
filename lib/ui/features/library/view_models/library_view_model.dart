import 'dart:async';
import 'dart:typed_data';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/use_cases/filter_and_sort_catalog_use_case.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Immutable UI state exposed by [LibraryViewModel].
class LibraryState extends Equatable {
  /// Creates a [LibraryState].
  const LibraryState({
    this.isLoading = false,
    this.isLookingUpIsbn = false,
    this.isGridView = false,
    this.errorMessage,
    this.allBooks = const [],
    this.shelves = const [],
    this.searchQuery = '',
    this.selectedStatus,
    this.selectedCustomShelfId,
    this.selectedGenre,
    this.minRating,
    this.sortOption = CatalogSortOption.recentlyRead,
  });

  /// Whether library books and shelves are currently loading.
  final bool isLoading;

  /// Whether an external ISBN lookup request is currently executing.
  final bool isLookingUpIsbn;

  /// Whether the catalog displays as a two-column cover grid instead of list.
  final bool isGridView;

  /// Latest error message, or `null` if none.
  final String? errorMessage;

  /// Unfiltered books belonging to the current reader.
  final List<Book> allBooks;

  /// All system and custom shelves belonging to the current reader.
  final List<Shelf> shelves;

  /// Active search text applied across titles, authors, genres, and ISBNs.
  final String searchQuery;

  /// Active system shelf status filter, or `null` for all statuses.
  final ShelfStatus? selectedStatus;

  /// Active custom shelf identifier filter, or `null` when unselected.
  final String? selectedCustomShelfId;

  /// Active genre filter, or `null` when unselected.
  final String? selectedGenre;

  /// Active minimum star rating filter (`1.0..5.0`), or `null` when unset.
  final double? minRating;

  /// Active catalog sort order.
  final CatalogSortOption sortOption;

  /// Sorted list of distinct genres present in [allBooks].
  List<String> get availableGenres {
    final set = <String>{};
    for (final book in allBooks) {
      final trimmed = book.genre.trim();
      if (trimmed.isNotEmpty) {
        set.add(trimmed);
      }
    }
    return set.toList()..sort();
  }

  /// Returns a cached book by [bookId], or `null` if absent.
  Book? findBookById(String bookId) {
    for (final book in allBooks) {
      if (book.bookId == bookId) {
        return book;
      }
    }
    return null;
  }

  /// Returns an updated copy of this [LibraryState].
  LibraryState copyWith({
    bool? isLoading,
    bool? isLookingUpIsbn,
    bool? isGridView,
    String? errorMessage,
    bool clearError = false,
    List<Book>? allBooks,
    List<Shelf>? shelves,
    String? searchQuery,
    ShelfStatus? selectedStatus,
    bool clearSelectedStatus = false,
    String? selectedCustomShelfId,
    bool clearSelectedCustomShelfId = false,
    String? selectedGenre,
    bool clearSelectedGenre = false,
    double? minRating,
    bool clearMinRating = false,
    CatalogSortOption? sortOption,
  }) {
    return LibraryState(
      isLoading: isLoading ?? this.isLoading,
      isLookingUpIsbn: isLookingUpIsbn ?? this.isLookingUpIsbn,
      isGridView: isGridView ?? this.isGridView,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      allBooks: allBooks ?? this.allBooks,
      shelves: shelves ?? this.shelves,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedStatus: clearSelectedStatus
          ? null
          : (selectedStatus ?? this.selectedStatus),
      selectedCustomShelfId: clearSelectedCustomShelfId
          ? null
          : (selectedCustomShelfId ?? this.selectedCustomShelfId),
      selectedGenre: clearSelectedGenre
          ? null
          : (selectedGenre ?? this.selectedGenre),
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      sortOption: sortOption ?? this.sortOption,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    isLookingUpIsbn,
    isGridView,
    errorMessage,
    allBooks,
    shelves,
    searchQuery,
    selectedStatus,
    selectedCustomShelfId,
    selectedGenre,
    minRating,
    sortOption,
  ];
}

/// Riverpod ViewModel managing catalog browsing, filtering, sorting, and shelf CRUD.
class LibraryViewModel extends Notifier<LibraryState> {
  static const Uuid _uuid = Uuid();
  StreamSubscription<void>? _changesSubscription;

  @override
  LibraryState build() {
    ref.watch(authViewModelProvider.select((s) => s.currentUser?.userId));
    final bookRepo = ref.watch(bookRepositoryProvider);
    _changesSubscription?.cancel();
    _changesSubscription = bookRepo.changes.listen((_) {
      unawaited(loadLibrary());
    });
    ref.onDispose(() => _changesSubscription?.cancel());
    return const LibraryState();
  }

  /// Books matching all active search, shelf, genre, and rating filters.
  List<Book> get filteredBooks {
    Set<String>? customShelfBookIds;
    if (state.selectedCustomShelfId != null) {
      final matchingShelf = state.shelves.where(
        (s) => s.shelfId == state.selectedCustomShelfId,
      );
      if (matchingShelf.isNotEmpty) {
        customShelfBookIds = matchingShelf.first.bookIds.toSet();
      } else {
        customShelfBookIds = state.allBooks
            .where(
              (b) => b.customShelfIds.contains(state.selectedCustomShelfId),
            )
            .map((b) => b.bookId)
            .toSet();
      }
    }

    return ref
        .read(filterAndSortCatalogUseCaseProvider)
        .execute(
          books: state.allBooks,
          query: state.searchQuery,
          shelfStatus: state.selectedStatus,
          customShelfBookIds: customShelfBookIds,
          genre: state.selectedGenre,
          minRating: state.minRating,
          sortOption: state.sortOption,
        );
  }

  /// Loads all books and shelves for the authenticated reader.
  Future<void> loadLibrary() async {
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final books = await ref
          .read(bookRepositoryProvider)
          .fetchUserBooks(user.userId);
      final shelves = await ref
          .read(shelfRepositoryProvider)
          .fetchUserShelves(user.userId);
      state = state.copyWith(
        isLoading: false,
        allBooks: books,
        shelves: Shelf.recalculateCounts(shelves, books),
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to load library: $error',
      );
    }
  }

  /// Updates the real-time search query and re-filters the catalog.
  void setSearchQuery(String value) {
    state = state.copyWith(searchQuery: value);
  }

  /// Selects a system [ShelfStatus] tab and clears any custom shelf filter.
  void selectStatusFilter(ShelfStatus? status) {
    state = state.copyWith(
      selectedStatus: status,
      clearSelectedStatus: status == null,
      clearSelectedCustomShelfId: true,
    );
  }

  /// Selects a custom shelf filter by [shelfId] and clears system status filter.
  void selectCustomShelfFilter(String? shelfId) {
    state = state.copyWith(
      selectedCustomShelfId: shelfId,
      clearSelectedCustomShelfId: shelfId == null,
      clearSelectedStatus: true,
    );
  }

  /// Applies multi-criteria [genre] and [minRating] filters together.
  void setAdvancedFilters({String? genre, double? minRating}) {
    state = state.copyWith(
      selectedGenre: genre,
      clearSelectedGenre: genre == null || genre.isEmpty,
      minRating: minRating,
      clearMinRating: minRating == null || minRating <= 0,
    );
  }

  /// Clears all active search and filter selections.
  void clearFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearSelectedStatus: true,
      clearSelectedCustomShelfId: true,
      clearSelectedGenre: true,
      clearMinRating: true,
    );
  }

  /// Sets the catalog [option] used to order [filteredBooks].
  void setSortOption(CatalogSortOption option) {
    state = state.copyWith(sortOption: option);
  }

  /// Toggles between list view and two-column cover grid view.
  void toggleViewMode() {
    state = state.copyWith(isGridView: !state.isGridView);
  }

  /// Looks up bibliographic metadata by [isbn] using external APIs.
  Future<BookMetadata?> lookupByIsbn(String isbn) async {
    state = state.copyWith(isLookingUpIsbn: true, clearError: true);
    try {
      return await ref.read(bookRepositoryProvider).lookupByIsbn(isbn);
    } on MetadataLookupException catch (error) {
      state = state.copyWith(errorMessage: error.message);
      return null;
    } catch (error) {
      state = state.copyWith(errorMessage: 'ISBN lookup failed: $error');
      return null;
    } finally {
      state = state.copyWith(isLookingUpIsbn: false);
    }
  }

  /// Uploads a selected cover image and returns its public CDN URL.
  Future<String?> uploadCoverImage({
    required String bookId,
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      return null;
    }
    try {
      return await ref
          .read(bookRepositoryProvider)
          .uploadCoverImage(
            userId: user.userId,
            bookId: bookId,
            bytes: bytes,
            fileExtension: fileExtension,
          );
    } catch (error) {
      state = state.copyWith(errorMessage: 'Cover upload failed: $error');
      return null;
    }
  }

  /// Creates or updates a book in the reader's catalog.
  Future<Book?> saveBook({
    String? existingBookId,
    String? draftBookId,
    required String title,
    required String author,
    required String isbn,
    required int totalPages,
    required int currentPage,
    required String coverUrl,
    required ShelfStatus shelfStatus,
    required String genre,
    int? publicationYear,
    String publisher = '',
    String description = '',
    List<String> customShelfIds = const [],
  }) async {
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      return null;
    }

    final existing = existingBookId != null
        ? state.findBookById(existingBookId)
        : null;
    final now = DateTime.now().toUtc();
    final safeCurrent = currentPage.clamp(0, totalPages);
    final effectiveStatus = safeCurrent == totalPages
        ? ShelfStatus.completed
        : shelfStatus;

    final book = Book(
      bookId: existing?.bookId ?? draftBookId ?? _uuid.v4(),
      userId: user.userId,
      title: title.trim(),
      author: author.trim(),
      isbn: isbn.trim(),
      totalPages: totalPages,
      currentPage: effectiveStatus == ShelfStatus.completed
          ? totalPages
          : safeCurrent,
      coverUrl: coverUrl.trim(),
      shelfStatus: effectiveStatus,
      genre: genre.trim().isEmpty ? 'General' : genre.trim(),
      publicationYear: publicationYear,
      publisher: publisher.trim(),
      description: description.trim(),
      rating: existing?.rating ?? 0.0,
      completedAt: effectiveStatus == ShelfStatus.completed
          ? (existing?.completedAt ?? now)
          : null,
      lastReadAt: existing?.lastReadAt ?? now,
      createdAt: existing?.createdAt ?? now,
      customShelfIds: customShelfIds,
    );

    final bookRepo = ref.read(bookRepositoryProvider);
    final saved = existing == null
        ? await bookRepo.insertBook(book)
        : await bookRepo.updateBook(book);

    await _refreshAll();
    return saved;
  }

  /// Deletes a book identified by [bookId] and refreshes shelf counts.
  Future<void> deleteBook(String bookId) async {
    await ref.read(bookRepositoryProvider).deleteBook(bookId);
    await _refreshAll();
  }

  /// Creates a new custom user shelf named [name].
  Future<Shelf?> createCustomShelf(String name) async {
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (user == null || name.trim().isEmpty) {
      return null;
    }
    try {
      final created = await ref
          .read(shelfRepositoryProvider)
          .createShelf(userId: user.userId, shelfName: name);
      await loadLibrary();
      await ref.read(dashboardViewModelProvider.notifier).load();
      return created;
    } catch (error) {
      state = state.copyWith(errorMessage: 'Could not create shelf: $error');
      return null;
    }
  }

  /// Renames a custom shelf identified by [shelfId].
  Future<void> renameCustomShelf(String shelfId, String newName) async {
    if (newName.trim().isEmpty) {
      return;
    }
    await ref
        .read(shelfRepositoryProvider)
        .renameShelf(shelfId: shelfId, newName: newName);
    await loadLibrary();
    await ref.read(dashboardViewModelProvider.notifier).load();
  }

  /// Deletes a custom shelf identified by [shelfId].
  Future<void> deleteCustomShelf(String shelfId) async {
    if (state.selectedCustomShelfId == shelfId) {
      state = state.copyWith(clearSelectedCustomShelfId: true);
    }
    await ref.read(shelfRepositoryProvider).deleteShelf(shelfId);
    await loadLibrary();
    await ref.read(dashboardViewModelProvider.notifier).load();
  }

  Future<void> _refreshAll() async {
    await loadLibrary();
    await ref.read(dashboardViewModelProvider.notifier).load();
    await ref.read(analyticsViewModelProvider.notifier).load();
    await ref.read(profileViewModelProvider.notifier).load();
  }
}
