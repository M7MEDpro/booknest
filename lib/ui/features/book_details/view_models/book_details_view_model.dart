import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Immutable UI state exposed by [BookDetailsViewModel].
class BookDetailsState extends Equatable {
  /// Creates a [BookDetailsState].
  const BookDetailsState({
    this.isLoading = false,
    this.errorMessage,
    this.book,
    this.sessions = const [],
    this.customShelves = const [],
    this.review,
    this.showCelebration = false,
  });

  /// Whether book details are currently loading.
  final bool isLoading;

  /// Latest user-facing error message, or `null` when healthy.
  final String? errorMessage;

  /// Currently loaded [Book], or `null` if unavailable.
  final Book? book;

  /// Chronological reading session history for [book].
  final List<ReadingSession> sessions;

  /// Custom shelves available to assign to [book].
  final List<Shelf> customShelves;

  /// Qualitative review and quotes authored for [book], if any.
  final Review? review;

  /// Whether the 100% completion celebration overlay should be presented.
  final bool showCelebration;

  /// Returns an updated copy of this [BookDetailsState].
  BookDetailsState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    Book? book,
    bool clearBook = false,
    List<ReadingSession>? sessions,
    List<Shelf>? customShelves,
    Review? review,
    bool clearReview = false,
    bool? showCelebration,
  }) {
    return BookDetailsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      book: clearBook ? null : (book ?? this.book),
      sessions: sessions ?? this.sessions,
      customShelves: customShelves ?? this.customShelves,
      review: clearReview ? null : (review ?? this.review),
      showCelebration: showCelebration ?? this.showCelebration,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    errorMessage,
    book,
    sessions,
    customShelves,
    review,
    showCelebration,
  ];
}

/// Riverpod ViewModel managing book details, progress logging, shelves, and reviews.
class BookDetailsViewModel extends Notifier<BookDetailsState> {
  static const Uuid _uuid = Uuid();

  @override
  BookDetailsState build() {
    ref.watch(authViewModelProvider.select((s) => s.currentUser?.userId));
    return const BookDetailsState();
  }

  /// Loads [bookId] along with its reading sessions, custom shelves, and review.
  Future<void> loadBook(String bookId) async {
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final bookRepo = ref.read(bookRepositoryProvider);
      final books = await bookRepo.fetchUserBooks(user.userId);
      Book? match;
      for (final item in books) {
        if (item.bookId == bookId) {
          match = item;
          break;
        }
      }
      final shelves = await ref
          .read(shelfRepositoryProvider)
          .fetchUserShelves(user.userId);
      final customShelves = shelves.where((s) => !s.isDefault).toList();

      List<ReadingSession> sessions = const [];
      Review? review;
      if (match != null) {
        sessions = await bookRepo.fetchSessionsForBook(bookId);
        review = await ref
            .read(reviewRepositoryProvider)
            .fetchReviewForBook(bookId);
      }

      state = state.copyWith(
        isLoading: false,
        book: match,
        clearBook: match == null,
        customShelves: customShelves,
        sessions: sessions,
        review: review,
        clearReview: review == null,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load book details: $error',
      );
    }
  }

  /// Logs [inputPage] and [durationMinutes] for the active book.
  Future<ProgressLogResult> logProgress({
    required int inputPage,
    int durationMinutes = 0,
    String notes = '',
  }) async {
    final current = state.book;
    if (current == null) {
      return const ProgressSyncError(
        'Book could not be loaded.',
        queuedOffline: false,
      );
    }

    final result = await ref
        .read(logReadingProgressUseCaseProvider)
        .execute(
          book: current,
          inputPage: inputPage,
          durationMinutes: durationMinutes,
          notes: notes,
        );

    switch (result) {
      case ProgressCompletedCelebration(:final book, :final session):
        state = state.copyWith(
          book: book,
          sessions: [session, ...state.sessions],
          showCelebration: true,
          clearError: true,
        );
        await _refreshPeerViewModels();
      case ProgressUpdatedInProgress(:final book, :final session):
        state = state.copyWith(
          book: book,
          sessions: [session, ...state.sessions],
          clearError: true,
        );
        await _refreshPeerViewModels();
      case ProgressSyncError(
        :final message,
        :final queuedOffline,
        :final locallyUpdatedBook,
      ):
        if (queuedOffline && locallyUpdatedBook != null) {
          state = state.copyWith(
            book: locallyUpdatedBook,
            showCelebration:
                locallyUpdatedBook.shelfStatus == ShelfStatus.completed,
            errorMessage: message,
          );
          await _refreshPeerViewModels();
        } else {
          state = state.copyWith(errorMessage: message);
        }
      case ProgressValidationError(:final message):
      case ProgressSessionExpired(:final message):
        state = state.copyWith(errorMessage: message);
    }

    return result;
  }

  /// Changes the system [status] shelf of the active book.
  Future<void> changeShelfStatus(ShelfStatus status) async {
    final current = state.book;
    if (current == null) {
      return;
    }
    final updated = current.withShelfStatus(status);
    final saved = await ref.read(bookRepositoryProvider).updateBook(updated);
    state = state.copyWith(book: saved);
    await _refreshPeerViewModels();
  }

  /// Toggles membership of the active book on the custom shelf [shelfId].
  Future<void> toggleCustomShelf(String shelfId) async {
    final current = state.book;
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (current == null || user == null) {
      return;
    }

    final shelfRepo = ref.read(shelfRepositoryProvider);
    final nextIds = [...current.customShelfIds];
    if (nextIds.contains(shelfId)) {
      nextIds.remove(shelfId);
      await shelfRepo.removeBookFromShelf(
        bookId: current.bookId,
        shelfId: shelfId,
      );
    } else {
      nextIds.add(shelfId);
      await shelfRepo.addBookToShelf(
        userId: user.userId,
        bookId: current.bookId,
        shelfId: shelfId,
      );
    }

    final updated = current.copyWith(customShelfIds: nextIds);
    await ref.read(bookRepositoryProvider).updateBook(updated);
    state = state.copyWith(book: updated);
    await _refreshPeerViewModels();
  }

  /// Saves or updates the book's star rating, review text, and [quotes].
  Future<Review?> saveReview({
    required int starRating,
    required String reviewText,
    required List<String> quotes,
  }) async {
    final current = state.book;
    final user =
        ref.read(authViewModelProvider).currentUser ??
        ref.read(authRepositoryProvider).currentUser;
    if (current == null || user == null) {
      return null;
    }
    final now = DateTime.now().toUtc();
    final review = Review(
      reviewId: state.review?.reviewId ?? _uuid.v4(),
      bookId: current.bookId,
      userId: user.userId,
      starRating: starRating.clamp(1, 5),
      reviewText: reviewText.trim(),
      quotes: quotes.map((q) => q.trim()).where((q) => q.isNotEmpty).toList(),
      createdAt: state.review?.createdAt ?? now,
      updatedAt: now,
    );

    final saved = await ref.read(reviewRepositoryProvider).saveReview(review);
    state = state.copyWith(
      review: saved,
      book: current.copyWith(rating: saved.starRating.toDouble()),
    );
    await _refreshPeerViewModels();
    return saved;
  }

  /// Deletes the review for the active book and resets its star rating.
  Future<void> deleteReview() async {
    final current = state.book;
    if (current == null) {
      return;
    }
    await ref.read(reviewRepositoryProvider).deleteReview(current.bookId);
    state = state.copyWith(
      clearReview: true,
      book: current.copyWith(rating: 0.0),
    );
    await _refreshPeerViewModels();
  }

  /// Deletes the active book from the reader's catalog.
  Future<void> deleteCurrentBook() async {
    final current = state.book;
    if (current == null) {
      return;
    }
    await ref.read(bookRepositoryProvider).deleteBook(current.bookId);
    state = state.copyWith(clearBook: true);
    await _refreshPeerViewModels();
  }

  /// Dismisses the 100% completion celebration overlay.
  void dismissCelebration() {
    if (state.showCelebration) {
      state = state.copyWith(showCelebration: false);
    }
  }

  Future<void> _refreshPeerViewModels() async {
    await ref.read(libraryViewModelProvider.notifier).loadLibrary();
    await ref.read(dashboardViewModelProvider.notifier).load();
    await ref.read(analyticsViewModelProvider.notifier).load();
    await ref.read(profileViewModelProvider.notifier).load();
  }
}
