import 'package:booknest/domain/models/user_profile.dart';
import 'package:equatable/equatable.dart';

/// Monthly reading aggregation bucket for velocity bar charts.
class MonthlyReadingStat extends Equatable {
  /// Creates a [MonthlyReadingStat] for a single calendar [month].
  const MonthlyReadingStat({
    required this.month,
    required this.pagesRead,
    required this.booksCompleted,
    required this.minutesRead,
  });

  /// Calendar month index (`1` for January through `12` for December).
  final int month;

  /// Total net pages logged during [month].
  final int pagesRead;

  /// Count of books marked completed during [month].
  final int booksCompleted;

  /// Total reading duration in minutes during [month].
  final int minutesRead;

  @override
  List<Object?> get props => [month, pagesRead, booksCompleted, minutesRead];
}

/// Genre distribution slice for donut chart visualizations.
class GenreStat extends Equatable {
  /// Creates a [GenreStat] slice for a single [genre].
  const GenreStat({
    required this.genre,
    required this.bookCount,
    required this.percentage,
  });

  /// Genre label.
  final String genre;

  /// Number of books in the user's library under [genre].
  final int bookCount;

  /// Share of total catalog represented as a percentage (`0.0..100.0`).
  final double percentage;

  @override
  List<Object?> get props => [genre, bookCount, percentage];
}

/// Aggregated quantitative reading analytics for the Dashboard and Analytics views.
class ReadingAnalytics extends Equatable {
  /// Creates an immutable [ReadingAnalytics] snapshot.
  const ReadingAnalytics({
    required this.selectedYear,
    required this.totalBooksFinished,
    required this.booksFinishedThisYear,
    required this.annualGoal,
    required this.annualGoalPercent,
    required this.totalPagesThisYear,
    required this.totalPagesThisMonth,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.averagePagesPerDay,
    required this.lastSevenDaysActive,
    required this.monthlyPages,
    required this.genreDistribution,
    required this.activeReadingDays,
    required this.tierBadge,
  });

  /// Calendar year currently summarized.
  final int selectedYear;

  /// Total lifetime completed books across the library.
  final int totalBooksFinished;

  /// Number of books completed within [selectedYear].
  final int booksFinishedThisYear;

  /// Annual book completion target configured by the reader.
  final int annualGoal;

  /// Percentage progress toward [annualGoal] (`0.0..100.0`).
  final double annualGoalPercent;

  /// Sum of net pages read during [selectedYear].
  final int totalPagesThisYear;

  /// Sum of net pages read during the current calendar month.
  final int totalPagesThisMonth;

  /// Current consecutive daily reading streak ending today or yesterday.
  final int currentStreakDays;

  /// Longest historical consecutive daily reading streak.
  final int longestStreakDays;

  /// Mean pages read per active day in the trailing 30-day window.
  final double averagePagesPerDay;

  /// Seven booleans representing daily reading activity from 6 days ago to today.
  final List<bool> lastSevenDaysActive;

  /// Twelve monthly buckets ordered from January (`1`) to December (`12`).
  final List<MonthlyReadingStat> monthlyPages;

  /// Genre breakdown sorted descending by book count.
  final List<GenreStat> genreDistribution;

  /// Normalized local calendar dates (`year, month, day`) with logged sessions.
  final Set<DateTime> activeReadingDays;

  /// Earned [ReadingTierBadge] derived from [totalBooksFinished].
  final ReadingTierBadge tierBadge;

  @override
  List<Object?> get props => [
    selectedYear,
    totalBooksFinished,
    booksFinishedThisYear,
    annualGoal,
    annualGoalPercent,
    totalPagesThisYear,
    totalPagesThisMonth,
    currentStreakDays,
    longestStreakDays,
    averagePagesPerDay,
    lastSevenDaysActive,
    monthlyPages,
    genreDistribution,
    activeReadingDays,
    tierBadge,
  ];
}
