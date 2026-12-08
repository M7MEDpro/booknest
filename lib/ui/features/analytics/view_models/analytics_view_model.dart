import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable UI state exposed by [AnalyticsViewModel].
class AnalyticsState extends Equatable {
  /// Creates an [AnalyticsState].
  AnalyticsState({
    this.isLoading = false,
    int? selectedYear,
    DateTime? calendarMonth,
    this.books = const [],
    this.sessions = const [],
    this.analytics,
  }) : selectedYear = selectedYear ?? DateTime.now().year,
       calendarMonth =
           calendarMonth ?? DateTime(DateTime.now().year, DateTime.now().month);

  /// Whether analytics data is currently loading.
  final bool isLoading;

  /// Currently inspected calendar year for monthly velocity charts.
  final int selectedYear;

  /// Currently focused month in the Reading Sessions Calendar.
  final DateTime calendarMonth;

  /// Cached books used to resolve titles in the recent sessions feed.
  final List<Book> books;

  /// Chronological reading sessions sorted newest first.
  final List<ReadingSession> sessions;

  /// Aggregated reading analytics snapshot for [selectedYear].
  final ReadingAnalytics? analytics;

  /// Resolves the book title for [bookId], or returns `'Unknown Book'`.
  String titleForBook(String bookId) {
    for (final book in books) {
      if (book.bookId == bookId) {
        return book.title;
      }
    }
    return 'Unknown Book';
  }

  /// Returns an updated copy of this [AnalyticsState].
  AnalyticsState copyWith({
    bool? isLoading,
    int? selectedYear,
    DateTime? calendarMonth,
    List<Book>? books,
    List<ReadingSession>? sessions,
    ReadingAnalytics? analytics,
  }) {
    return AnalyticsState(
      isLoading: isLoading ?? this.isLoading,
      selectedYear: selectedYear ?? this.selectedYear,
      calendarMonth: calendarMonth ?? this.calendarMonth,
      books: books ?? this.books,
      sessions: sessions ?? this.sessions,
      analytics: analytics ?? this.analytics,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    selectedYear,
    calendarMonth,
    books,
    sessions,
    analytics,
  ];
}

/// Riverpod ViewModel managing reading velocity, streaks, and calendar logs.
class AnalyticsViewModel extends Notifier<AnalyticsState> {
  @override
  AnalyticsState build() {
    ref.watch(authViewModelProvider.select((s) => s.currentUser?.userId));
    return AnalyticsState();
  }

  /// Loads books and sessions and computes analytics for [AnalyticsState.selectedYear].
  Future<void> load({DateTime? referenceNow}) async {
    final authRepo = ref.read(authRepositoryProvider);
    final user =
        ref.read(authViewModelProvider).currentUser ?? authRepo.currentUser;
    if (user == null) {
      return;
    }

    state = state.copyWith(isLoading: true);
    try {
      final bookRepo = ref.read(bookRepositoryProvider);
      final profile = await authRepo.fetchProfile() ?? user;
      final books = await bookRepo.fetchUserBooks(user.userId);
      final sessions = await bookRepo.fetchAllUserSessions(user.userId);
      final sortedSessions = [...sessions]
        ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));

      final analytics = ref
          .read(computeReadingAnalyticsUseCaseProvider)
          .execute(
            books: books,
            sessions: sortedSessions,
            annualGoal: profile.annualReadingGoal,
            selectedYear: state.selectedYear,
            referenceNow: referenceNow,
          );

      state = state.copyWith(
        isLoading: false,
        books: books,
        sessions: sortedSessions,
        analytics: analytics,
      );
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// Switches the inspected analytics [year] and recomputes metrics.
  void selectYear(int year, {DateTime? referenceNow}) {
    final goal =
        ref.read(authViewModelProvider).currentUser?.annualReadingGoal ?? 24;
    final analytics = ref
        .read(computeReadingAnalyticsUseCaseProvider)
        .execute(
          books: state.books,
          sessions: state.sessions,
          annualGoal: goal,
          selectedYear: year,
          referenceNow: referenceNow,
        );
    state = state.copyWith(selectedYear: year, analytics: analytics);
  }

  /// Updates the focused month in the Reading Sessions Calendar.
  void setCalendarMonth(DateTime focusedDay) {
    state = state.copyWith(
      calendarMonth: DateTime(focusedDay.year, focusedDay.month),
    );
  }
}
