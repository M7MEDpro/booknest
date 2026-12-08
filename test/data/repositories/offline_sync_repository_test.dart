import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_repositories.dart';

void main() {
  group('Offline-First Local Cache & Deterministic Cloud Sync (UC8)', () {
    test(
      'persists mutations to local Hive/memory cache offline and replays FIFO',
      () async {
        final cache = InMemoryLocalCacheService();
        final repo = FakeBookRepository(
          cacheService: cache,
          simulateOffline: true,
        );

        final initialBook = Book(
          bookId: 'book-offline-1',
          userId: 'user-1',
          title: 'Refactoring',
          author: 'Martin Fowler',
          isbn: '9780134757599',
          totalPages: 448,
          currentPage: 50,
          coverUrl: '',
          shelfStatus: ShelfStatus.currentlyReading,
          genre: 'Software Engineering',
          createdAt: DateTime.utc(2026, 2, 1),
        );

        await repo.insertBook(initialBook);
        expect(repo.pendingSyncCount, equals(1));

        await expectLater(
          () => repo.updateProgress(
            book: initialBook,
            newPage: 120,
            durationMinutes: 30,
          ),
          throwsA(
            isA<SyncException>().having(
              (e) => e.queuedOffline,
              'queuedOffline',
              isTrue,
            ),
          ),
        );
        expect(repo.pendingSyncCount, equals(2));

        // Verify local cache holds the updated page even while offline.
        final cachedBooks = await repo.fetchUserBooks('user-1');
        expect(cachedBooks.single.currentPage, equals(120));

        // Reconnect and flush queued mutations.
        repo.simulateOffline = false;
        final flushed = await repo.syncPendingChanges('user-1');
        expect(flushed, equals(2));
        expect(repo.pendingSyncCount, equals(0));
        expect(repo.remoteBooksSnapshot.single.currentPage, equals(120));
      },
    );
  });
}
