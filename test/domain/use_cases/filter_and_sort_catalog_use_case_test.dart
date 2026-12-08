import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/use_cases/filter_and_sort_catalog_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FilterAndSortCatalogUseCase', () {
    const useCase = FilterAndSortCatalogUseCase();
    final books = [
      Book(
        bookId: '1',
        userId: 'u1',
        title: 'Clean Code',
        author: 'Robert Martin',
        isbn: '9780132350884',
        totalPages: 400,
        currentPage: 200,
        coverUrl: '',
        shelfStatus: ShelfStatus.currentlyReading,
        genre: 'Software Engineering',
        publicationYear: 2008,
        rating: 4.0,
        lastReadAt: DateTime.utc(2026, 6, 10),
        createdAt: DateTime.utc(2026, 1, 1),
      ),
      Book(
        bookId: '2',
        userId: 'u1',
        title: 'Atomic Habits',
        author: 'James Clear',
        isbn: '9780735211292',
        totalPages: 320,
        currentPage: 320,
        coverUrl: '',
        shelfStatus: ShelfStatus.completed,
        genre: 'Productivity',
        publicationYear: 2018,
        rating: 5.0,
        lastReadAt: DateTime.utc(2026, 6, 1),
        createdAt: DateTime.utc(2026, 1, 2),
      ),
      Book(
        bookId: '3',
        userId: 'u1',
        title: 'Meditations',
        author: 'Marcus Aurelius',
        isbn: '9780140449334',
        totalPages: 254,
        currentPage: 0,
        coverUrl: '',
        shelfStatus: ShelfStatus.wantToRead,
        genre: 'Philosophy',
        publicationYear: 180,
        rating: 0.0,
        createdAt: DateTime.utc(2026, 6, 12),
      ),
    ];

    test('filters by search query across title, author, genre, and ISBN', () {
      expect(
        useCase.execute(books: books, query: '9780132350884').single.bookId,
        equals('1'),
      );
      expect(
        useCase.execute(books: books, query: 'aurelius').single.bookId,
        equals('3'),
      );
      expect(
        useCase.execute(books: books, query: 'productivity').single.bookId,
        equals('2'),
      );
    });

    test(
      'applies multi-criteria shelf, genre, custom shelf, and min rating filters',
      () {
        final result = useCase.execute(
          books: books,
          shelfStatus: ShelfStatus.completed,
          genre: 'Productivity',
          minRating: 5.0,
        );
        expect(result.map((b) => b.bookId), equals(['2']));

        final customFiltered = useCase.execute(
          books: books,
          customShelfBookIds: {'1', '3'},
        );
        expect(customFiltered.map((b) => b.bookId).toSet(), equals({'1', '3'}));
      },
    );

    test(
      'sorts by recentlyRead, completionPercent, publicationYear, and titleAsc',
      () {
        expect(
          useCase
              .execute(books: books, sortOption: CatalogSortOption.recentlyRead)
              .map((b) => b.bookId)
              .toList(),
          equals(['3', '1', '2']),
        );
        expect(
          useCase
              .execute(
                books: books,
                sortOption: CatalogSortOption.completionPercent,
              )
              .map((b) => b.bookId)
              .toList(),
          equals(['2', '1', '3']),
        );
        expect(
          useCase
              .execute(
                books: books,
                sortOption: CatalogSortOption.publicationYear,
              )
              .map((b) => b.bookId)
              .toList(),
          equals(['2', '1', '3']),
        );
        expect(
          useCase
              .execute(books: books, sortOption: CatalogSortOption.titleAsc)
              .map((b) => b.bookId)
              .toList(),
          equals(['2', '1', '3']),
        );
      },
    );
  });
}
