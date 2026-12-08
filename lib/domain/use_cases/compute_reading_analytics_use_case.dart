import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';

/// Computes quantitative reading velocity, streaks, and genre distribution.
class ComputeReadingAnalyticsUseCase {
  /// Creates a [ComputeReadingAnalyticsUseCase].
  const ComputeReadingAnalyticsUseCase();

  /// Aggregates [books] and [sessions] for [selectedYear] against [annualGoal].
  ///
  /// Uses [referenceNow] (defaulting to `DateTime.now()`) so streak and monthly
  /// calculations remain deterministic in unit tests.
  ReadingAnalytics execute({
    required List<Book> books,
    required List<ReadingSession> sessions,
    required int annualGoal,
    required int selectedYear,
    DateTime? referenceNow,
  }) {
    final now = (referenceNow ?? DateTime.now()).toLocal();
    final today = DateTime(now.year, now.month, now.day);

    final completedBooks = books
        .where((b) => b.shelfStatus == ShelfStatus.completed)
        .toList();
    final booksFinishedThisYear = completedBooks.where((b) {
      final date = (b.completedAt ?? b.lastReadAt ?? b.createdAt).toLocal();
      return date.year == selectedYear;
    }).length;

    final safeGoal = annualGoal <= 0 ? 1 : annualGoal;
    final annualGoalPercent = ((booksFinishedThisYear / safeGoal) * 100.0)
        .clamp(0.0, 100.0);

    final monthlyPagesBuckets = List<int>.filled(12, 0);
    final monthlyBooksBuckets = List<int>.filled(12, 0);
    final monthlyMinutesBuckets = List<int>.filled(12, 0);

    var totalPagesThisYear = 0;
    var totalPagesThisMonth = 0;
    final activeDays = <DateTime>{};
    final pagesByDay = <DateTime, int>{};

    for (final session in sessions) {
      final localDate = session.sessionDate.toLocal();
      final dayKey = DateTime(localDate.year, localDate.month, localDate.day);
      final pagesRead = session.getPagesRead();

      activeDays.add(dayKey);
      pagesByDay[dayKey] = (pagesByDay[dayKey] ?? 0) + pagesRead;

      if (localDate.year == selectedYear) {
        final monthIndex = localDate.month - 1;
        monthlyPagesBuckets[monthIndex] += pagesRead;
        monthlyMinutesBuckets[monthIndex] += session.durationMinutes;
        totalPagesThisYear += pagesRead;
      }

      if (localDate.year == now.year && localDate.month == now.month) {
        totalPagesThisMonth += pagesRead;
      }
    }

    for (final book in completedBooks) {
      final date = (book.completedAt ?? book.lastReadAt ?? book.createdAt)
          .toLocal();
      if (date.year == selectedYear) {
        monthlyBooksBuckets[date.month - 1] += 1;
      }
    }

    final monthlyStats = List<MonthlyReadingStat>.generate(12, (index) {
      return MonthlyReadingStat(
        month: index + 1,
        pagesRead: monthlyPagesBuckets[index],
        booksCompleted: monthlyBooksBuckets[index],
        minutesRead: monthlyMinutesBuckets[index],
      );
    });

    final currentStreakDays = _computeCurrentStreak(activeDays, today);
    final longestStreakDays = _computeLongestStreak(activeDays);
    final lastSevenDaysActive = List<bool>.generate(7, (index) {
      final day = today.subtract(Duration(days: 6 - index));
      return activeDays.contains(day);
    });

    final windowStart = today.subtract(const Duration(days: 29));
    var trailingPages = 0;
    var activeDaysInWindow = 0;
    for (final entry in pagesByDay.entries) {
      if (!entry.key.isBefore(windowStart) && !entry.key.isAfter(today)) {
        trailingPages += entry.value;
        activeDaysInWindow += 1;
      }
    }
    final averagePagesPerDay = activeDaysInWindow == 0
        ? 0.0
        : trailingPages / activeDaysInWindow;

    final genreCounts = <String, int>{};
    for (final book in books) {
      final label = book.genre.trim().isEmpty ? 'General' : book.genre.trim();
      genreCounts[label] = (genreCounts[label] ?? 0) + 1;
    }

    final totalBooks = books.length;
    final genreDistribution =
        genreCounts.entries.map((entry) {
          final pct = totalBooks == 0
              ? 0.0
              : (entry.value / totalBooks) * 100.0;
          return GenreStat(
            genre: entry.key,
            bookCount: entry.value,
            percentage: pct,
          );
        }).toList()..sort((a, b) {
          final cmp = b.bookCount.compareTo(a.bookCount);
          return cmp != 0 ? cmp : a.genre.compareTo(b.genre);
        });

    return ReadingAnalytics(
      selectedYear: selectedYear,
      totalBooksFinished: completedBooks.length,
      booksFinishedThisYear: booksFinishedThisYear,
      annualGoal: annualGoal,
      annualGoalPercent: annualGoalPercent,
      totalPagesThisYear: totalPagesThisYear,
      totalPagesThisMonth: totalPagesThisMonth,
      currentStreakDays: currentStreakDays,
      longestStreakDays: longestStreakDays,
      averagePagesPerDay: averagePagesPerDay,
      lastSevenDaysActive: lastSevenDaysActive,
      monthlyPages: monthlyStats,
      genreDistribution: genreDistribution,
      activeReadingDays: activeDays,
      tierBadge: ReadingTierBadge.fromCompletedCount(completedBooks.length),
    );
  }

  int _computeCurrentStreak(Set<DateTime> activeDays, DateTime today) {
    if (activeDays.isEmpty) {
      return 0;
    }
    var cursor = activeDays.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    if (!activeDays.contains(cursor)) {
      return 0;
    }
    var streak = 0;
    while (activeDays.contains(cursor)) {
      streak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int _computeLongestStreak(Set<DateTime> activeDays) {
    if (activeDays.isEmpty) {
      return 0;
    }
    final sorted = activeDays.toList()..sort();
    var longest = 1;
    var current = 1;
    for (var i = 1; i < sorted.length; i++) {
      final diffDays = sorted[i].difference(sorted[i - 1]).inDays;
      if (diffDays == 1) {
        current += 1;
        if (current > longest) {
          longest = current;
        }
      } else if (diffDays > 1) {
        current = 1;
      }
    }
    return longest;
  }
}
