import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/use_cases/compute_reading_analytics_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ComputeReadingAnalyticsUseCase', () {
    const useCase = ComputeReadingAnalyticsUseCase();

    test(
      'computes streaks, monthly velocity, average pace, and genre distribution',
      () {
        final now = DateTime(2026, 6, 15, 14, 0);
        final books = [
          Book(
            bookId: 'b1',
            userId: 'u1',
            title: 'Book One',
            author: 'Author A',
            isbn: '',
            totalPages: 300,
            currentPage: 300,
            coverUrl: '',
            shelfStatus: ShelfStatus.completed,
            genre: 'Software Engineering',
            completedAt: DateTime(2026, 6, 14),
            createdAt: DateTime(2026, 1, 10),
          ),
          Book(
            bookId: 'b2',
            userId: 'u1',
            title: 'Book Two',
            author: 'Author B',
            isbn: '',
            totalPages: 250,
            currentPage: 120,
            coverUrl: '',
            shelfStatus: ShelfStatus.currentlyReading,
            genre: 'Philosophy',
            createdAt: DateTime(2026, 5, 1),
          ),
          Book(
            bookId: 'b3',
            userId: 'u1',
            title: 'Book Three',
            author: 'Author C',
            isbn: '',
            totalPages: 200,
            currentPage: 200,
            coverUrl: '',
            shelfStatus: ShelfStatus.completed,
            genre: 'Software Engineering',
            completedAt: DateTime(2026, 5, 20),
            createdAt: DateTime(2026, 4, 1),
          ),
        ];

        final sessions = [
          ReadingSession(
            sessionId: 's1',
            bookId: 'b2',
            userId: 'u1',
            sessionDate: DateTime(2026, 6, 15, 9, 0),
            startPage: 80,
            endPage: 120,
            durationMinutes: 40,
          ),
          ReadingSession(
            sessionId: 's2',
            bookId: 'b1',
            userId: 'u1',
            sessionDate: DateTime(2026, 6, 14, 20, 0),
            startPage: 250,
            endPage: 300,
            durationMinutes: 50,
          ),
          ReadingSession(
            sessionId: 's3',
            bookId: 'b1',
            userId: 'u1',
            sessionDate: DateTime(2026, 6, 13, 18, 0),
            startPage: 220,
            endPage: 250,
            durationMinutes: 30,
          ),
          ReadingSession(
            sessionId: 's4',
            bookId: 'b3',
            userId: 'u1',
            sessionDate: DateTime(2026, 5, 20, 11, 0),
            startPage: 100,
            endPage: 200,
            durationMinutes: 80,
          ),
        ];

        final analytics = useCase.execute(
          books: books,
          sessions: sessions,
          annualGoal: 10,
          selectedYear: 2026,
          referenceNow: now,
        );

        expect(analytics.totalBooksFinished, equals(2));
        expect(analytics.booksFinishedThisYear, equals(2));
        expect(analytics.annualGoalPercent, closeTo(20.0, 0.001));
        expect(analytics.currentStreakDays, equals(3));
        expect(analytics.longestStreakDays, equals(3));
        expect(analytics.totalPagesThisMonth, equals(120));
        expect(analytics.totalPagesThisYear, equals(220));
        expect(analytics.averagePagesPerDay, closeTo(220 / 4, 0.001));
        expect(analytics.monthlyPages[5].pagesRead, equals(120)); // June
        expect(analytics.monthlyPages[5].booksCompleted, equals(1));
        expect(analytics.monthlyPages[4].pagesRead, equals(100)); // May
        expect(
          analytics.genreDistribution.first.genre,
          equals('Software Engineering'),
        );
        expect(analytics.genreDistribution.first.bookCount, equals(2));
        expect(
          analytics.lastSevenDaysActive.sublist(4),
          equals([true, true, true]),
        );
      },
    );
  });
}
