import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Domain Models', () {
    test(
      'Book.calculatePercentage and withUpdatedProgress transition status',
      () {
        final book = Book(
          bookId: 'b1',
          userId: 'u1',
          title: 'Clean Architecture',
          author: 'Robert C. Martin',
          isbn: '9780134494166',
          totalPages: 400,
          currentPage: 100,
          coverUrl: '',
          shelfStatus: ShelfStatus.currentlyReading,
          genre: 'Software Engineering',
          createdAt: DateTime.utc(2026, 1, 1),
        );

        expect(book.calculatePercentage(), closeTo(25.0, 0.001));

        final halfway = book.withUpdatedProgress(200);
        expect(halfway.currentPage, equals(200));
        expect(halfway.shelfStatus, equals(ShelfStatus.currentlyReading));
        expect(halfway.completedAt, isNull);

        final completed = book.withUpdatedProgress(400);
        expect(completed.currentPage, equals(400));
        expect(completed.calculatePercentage(), equals(100.0));
        expect(completed.shelfStatus, equals(ShelfStatus.completed));
        expect(completed.completedAt, isNotNull);

        expect(() => book.withUpdatedProgress(401), throwsRangeError);
        expect(() => book.withUpdatedProgress(-1), throwsRangeError);
      },
    );

    test('Book JSON serialization roundtrip preserves all attributes', () {
      final original = Book(
        bookId: 'b2',
        userId: 'u1',
        title: 'Design Patterns',
        author: 'Erich Gamma',
        isbn: '9780201633610',
        totalPages: 395,
        currentPage: 395,
        coverUrl: 'https://covers.openlibrary.org/b/isbn/9780201633610-L.jpg',
        shelfStatus: ShelfStatus.completed,
        genre: 'Software Engineering',
        publicationYear: 1994,
        publisher: 'Addison-Wesley',
        rating: 5.0,
        completedAt: DateTime.utc(2026, 6, 10),
        createdAt: DateTime.utc(2026, 1, 1),
        customShelfIds: const ['s1', 's2'],
      );

      final decoded = Book.fromJson(
        original.toJson(includeCustomShelves: true),
      );
      expect(decoded, equals(original));
    });

    test(
      'Shelf, ReadingSession, Review, and ReadingTierBadge behave properly',
      () {
        const shelf = Shelf(
          shelfId: 's1',
          userId: 'u1',
          shelfName: 'Architecture',
          isDefault: false,
          bookCount: 0,
        );
        final withBook = shelf.withAddedBook('b1');
        expect(withBook.bookCount, equals(1));
        expect(withBook.withRemovedBook('b1').bookCount, equals(0));

        final session = ReadingSession(
          sessionId: 'rs1',
          bookId: 'b1',
          userId: 'u1',
          sessionDate: DateTime.utc(2026, 5, 1),
          startPage: 40,
          endPage: 92,
          durationMinutes: 45,
        );
        expect(session.getPagesRead(), equals(52));

        final review = Review(
          reviewId: 'r1',
          bookId: 'b1',
          userId: 'u1',
          starRating: 5,
          reviewText: 'Essential reading.',
          quotes: const ['Make it work, make it right, make it fast.'],
          createdAt: DateTime.utc(2026, 5, 2),
          updatedAt: DateTime.utc(2026, 5, 2),
        );
        expect(Review.fromJson(review.toJson()), equals(review));

        expect(
          ReadingTierBadge.fromCompletedCount(0),
          equals(ReadingTierBadge.noviceReader),
        );
        expect(
          ReadingTierBadge.fromCompletedCount(7),
          equals(ReadingTierBadge.avidPageTurner),
        );
        expect(
          ReadingTierBadge.fromCompletedCount(16),
          equals(ReadingTierBadge.literaryScholar),
        );
        expect(
          ReadingTierBadge.fromCompletedCount(32),
          equals(ReadingTierBadge.grandArchivist),
        );
      },
    );
  });
}
