import 'dart:async';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Recent reading session enriched with its parent book title and cover URL.
class DashboardActivityItem extends Equatable {
  /// Creates a [DashboardActivityItem].
  const DashboardActivityItem({
    required this.session,
    required this.bookTitle,
    required this.bookAuthor,
    required this.coverUrl,
    required this.genre,
  });

  /// Underlying reading session entry.
  final ReadingSession session;

  /// Title of the book read in [session].
  final String bookTitle;

  /// Author of the book read in [session].
  final String bookAuthor;

  /// Cover image URL for thumbnail display.
  final String coverUrl;

  /// Genre used for linen cover fallback styling.
  final String genre;

  @override
  List<Object?> get props => [
    session,
    bookTitle,
    bookAuthor,
    coverUrl,
    genre,
  ];
}

/// Memorable quote paired with its book context for the Dashboard quote strip.
class DashboardQuoteItem extends Equatable {
  /// Creates a [DashboardQuoteItem].
  const DashboardQuoteItem({
    required this.quote,
    required this.bookId,
    required this.bookTitle,
    required this.bookAuthor,
    required this.coverUrl,
    required this.genre,
  });

  /// Quoted excerpt text.
  final String quote;

  /// Identifier of the source book.
  final String bookId;

  /// Title of the source book.
  final String bookTitle;

  /// Author of the source book.
  final String bookAuthor;

  /// Cover URL for the source book thumbnail.
  final String coverUrl;

  /// Genre for linen fallback styling.
  final String genre;

  @override
  List<Object?> get props => [
    quote,
    bookId,
    bookTitle,
    bookAuthor,
    coverUrl,
    genre,
  ];
}

/// Immutable UI state exposed by [DashboardViewModel].
class DashboardState extends Equatable {
  /// Creates a [DashboardState].
  const DashboardState({
    this.isLoading = false,
    this.isSyncing = false,
    this.errorMessage,
    this.profile,
    this.allBooks = const [],
    this.shelves = const [],
    this.sessions = const [],
    this.reviews = const [],
    this.analytics,
    this.celebratedBookTitle,
    this.isOffline = false,
    this.pendingSyncCount = 0,
  });

  /// Whether the dashboard is currently loading data.
  final bool isLoading;

  /// Whether an explicit offline-to-cloud sync flush is currently running.
  final bool isSyncing;

  /// Latest non-fatal error message, or `null` when healthy.
  final String? errorMessage;

  /// Current reader profile.
  final UserProfile? profile;

  /// All books currently loaded for the reader.
  final List<Book> allBooks;

  /// System and custom shelves with recalculated book counts.
  final List<Shelf> shelves;

  /// Chronological reading sessions for the reader.
  final List<ReadingSession> sessions;

  /// Saved book reviews and memorable quotes.
  final List<Review> reviews;

  /// Computed quantitative reading analytics for the current year.
  final ReadingAnalytics? analytics;

  /// Title of a book that just reached `100%` completion for celebration UI.
  final String? celebratedBookTitle;

  /// Whether the repository is currently operating offline.
  final bool isOffline;

  /// Count of local mutations queued for cloud synchronization.
  final int pendingSyncCount;

  /// Books currently being read, ordered by most recent reading activity.
  List<Book> get currentlyReadingBooks {
    final active = allBooks
        .where((b) => b.shelfStatus == ShelfStatus.currentlyReading)
        .toList();
    active.sort((a, b) {
      final da = a.lastReadAt ?? a.createdAt;
      final db = b.lastReadAt ?? b.createdAt;
      return db.compareTo(da);
    });
    return active;
  }

  /// Books queued on the Want to Read shelf.
  List<Book> get wantToReadBooks {
    return allBooks
        .where((b) => b.shelfStatus == ShelfStatus.wantToRead)
        .toList();
  }

  /// Recent reading sessions joined with their book metadata (up to 5 items).
  List<DashboardActivityItem> get recentActivity {
    final byId = {for (final b in allBooks) b.bookId: b};
    final sorted = [...sessions]
      ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    final items = <DashboardActivityItem>[];
    for (final session in sorted.take(5)) {
      final book = byId[session.bookId];
      if (book == null) {
        continue;
      }
      items.add(
        DashboardActivityItem(
          session: session,
          bookTitle: book.title,
          bookAuthor: book.author,
          coverUrl: book.coverUrl,
          genre: book.genre,
        ),
      );
    }
    return items;
  }

  /// Curated list of saved memorable quotations across the reader's reviews.
  List<DashboardQuoteItem> get featuredQuotes {
    final byId = {for (final b in allBooks) b.bookId: b};
    final quotes = <DashboardQuoteItem>[];
    for (final review in reviews) {
      final book = byId[review.bookId];
      if (book == null) {
        continue;
      }
      for (final quote in review.quotes) {
        final trimmed = quote.trim();
        if (trimmed.isNotEmpty) {
          quotes.add(
            DashboardQuoteItem(
              quote: trimmed,
              bookId: book.bookId,
              bookTitle: book.title,
              bookAuthor: book.author,
              coverUrl: book.coverUrl,
              genre: book.genre,
            ),
          );
        }
      }
    }
    return quotes;
  }

  /// Returns an updated copy of this [DashboardState].
  DashboardState copyWith({
    bool? isLoading,
    bool? isSyncing,
    String? errorMessage,
    bool clearError = false,
    UserProfile? profile,
    List<Book>? allBooks,
    List<Shelf>? shelves,
    List<ReadingSession>? sessions,
    List<Review>? reviews,
    ReadingAnalytics? analytics,
    String? celebratedBookTitle,
    bool clearCelebration = false,
    bool? isOffline,
    int? pendingSyncCount,
  }) {
    return DashboardState(
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      profile: profile ?? this.profile,
      allBooks: allBooks ?? this.allBooks,
      shelves: shelves ?? this.shelves,
      sessions: sessions ?? this.sessions,
      reviews: reviews ?? this.reviews,
      analytics: analytics ?? this.analytics,
      celebratedBookTitle: clearCelebration
          ? null
          : (celebratedBookTitle ?? this.celebratedBookTitle),
      isOffline: isOffline ?? this.isOffline,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    isSyncing,
    errorMessage,
    profile,
    allBooks,
    shelves,
    sessions,
    reviews,
    analytics,
    celebratedBookTitle,
    isOffline,
    pendingSyncCount,
  ];
}

/// Riverpod ViewModel powering the Executive Reading Dashboard experience.
class DashboardViewModel extends Notifier<DashboardState> {
  StreamSubscription<void>? _changesSubscription;

  @override
  DashboardState build() {
    ref.watch(authViewModelProvider.select((s) => s.currentUser?.userId));
    final bookRepo = ref.watch(bookRepositoryProvider);
    _changesSubscription?.cancel();
    _changesSubscription = bookRepo.changes.listen((_) {
      unawaited(load());
    });
    ref.onDispose(() => _changesSubscription?.cancel());
    return const DashboardState();
  }

  /// Loads profile, books, shelves, sessions, reviews, and dashboard KPIs.
  Future<void> load({DateTime? referenceNow}) async {
    final authRepo = ref.read(authRepositoryProvider);
    final user =
        ref.read(authViewModelProvider).currentUser ?? authRepo.currentUser;
    if (user == null) {
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final bookRepo = ref.read(bookRepositoryProvider);
      final shelfRepo = ref.read(shelfRepositoryProvider);
      final reviewRepo = ref.read(reviewRepositoryProvider);
      final analyticsUseCase = ref.read(computeReadingAnalyticsUseCaseProvider);

      final profile = await authRepo.fetchProfile() ?? user;
      final books = await bookRepo.fetchUserBooks(user.userId);
      final shelves = await shelfRepo.fetchUserShelves(user.userId);
      final sessions = await bookRepo.fetchAllUserSessions(user.userId);
      final reviews = await reviewRepo.fetchAllUserReviews(user.userId);

      final now = referenceNow ?? DateTime.now();
      final analytics = analyticsUseCase.execute(
        books: books,
        sessions: sessions,
        annualGoal: profile.annualReadingGoal,
        selectedYear: now.year,
        referenceNow: now,
      );

      state = state.copyWith(
        isLoading: false,
        profile: profile,
        allBooks: books,
        shelves: Shelf.recalculateCounts(shelves, books),
        sessions: sessions,
        reviews: reviews,
        analytics: analytics,
        isOffline: bookRepo.isOffline,
        pendingSyncCount: bookRepo.pendingSyncCount,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load reading dashboard: $error',
      );
    }
  }

  /// Logs reading progress directly from a Dashboard hero card.
  Future<ProgressLogResult> logQuickProgress({
    required Book book,
    required int newPage,
    required int durationMinutes,
    String notes = '',
  }) async {
    final useCase = ref.read(logReadingProgressUseCaseProvider);
    final result = await useCase.execute(
      book: book,
      inputPage: newPage,
      durationMinutes: durationMinutes,
      notes: notes,
    );

    switch (result) {
      case ProgressCompletedCelebration(:final book):
        state = state.copyWith(celebratedBookTitle: book.title);
        await _refreshPeerViewModels();
      case ProgressUpdatedInProgress():
      case ProgressSyncError(queuedOffline: true):
        await _refreshPeerViewModels();
      case ProgressValidationError():
      case ProgressSessionExpired():
      case ProgressSyncError():
        break;
    }
    return result;
  }

  /// Moves a book from Want to Read onto Currently Reading directly.
  Future<void> startReadingBook(Book book) async {
    final updated = book.withShelfStatus(ShelfStatus.currentlyReading);
    await ref.read(bookRepositoryProvider).updateBook(updated);
    await _refreshPeerViewModels();
  }

  /// Updates the reader's [annualGoal] directly from the Dashboard KPI tile.
  Future<bool> updateAnnualGoal(int annualGoal) {
    return updateReaderProfile(annualReadingGoal: annualGoal.clamp(1, 1000));
  }

  /// Updates profile display preferences and public handle from the Dashboard.
  Future<bool> updateReaderProfile({
    String? displayName,
    int? annualReadingGoal,
    String? username,
    String? bio,
    bool? isPublic,
  }) async {
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .updateProfile(
            displayName: displayName,
            annualReadingGoal: annualReadingGoal,
            username: username,
            bio: bio,
            isPublic: isPublic,
          );
      ref.read(authViewModelProvider.notifier).applyProfileUpdate(updated);
      await _refreshPeerViewModels();
      return true;
    } catch (error) {
      state = state.copyWith(errorMessage: error.toString());
      return false;
    }
  }

  /// Clears the completion celebration banner once dismissed.
  void dismissCelebration() {
    if (state.celebratedBookTitle != null) {
      state = state.copyWith(clearCelebration: true);
    }
  }

  /// Replays queued offline mutations and refreshes dashboard metrics.
  Future<int> syncNow() async {
    final uid =
        ref.read(authViewModelProvider).currentUser?.userId ??
        ref.read(authRepositoryProvider).currentUser?.userId;
    if (uid == null) {
      return 0;
    }
    state = state.copyWith(isSyncing: true);
    try {
      final count = await ref
          .read(bookRepositoryProvider)
          .syncPendingChanges(uid);
      await _refreshPeerViewModels();
      return count;
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }

  Future<void> _refreshPeerViewModels() async {
    await load();
    await ref.read(libraryViewModelProvider.notifier).loadLibrary();
    await ref.read(analyticsViewModelProvider.notifier).load();
    await ref.read(profileViewModelProvider.notifier).load();
  }
}
