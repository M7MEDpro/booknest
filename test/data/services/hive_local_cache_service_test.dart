import 'dart:io';

import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HiveLocalCacheService (real Hive box persistence)', () {
    late Directory tempDir;
    late HiveLocalCacheService cache;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('booknest_hive_test_');
      cache = HiveLocalCacheService(storagePathOverride: tempDir.path);
    });

    tearDown(() async {
      await cache.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'persists profiles, books, shelves, sessions, reviews, and FIFO sync queue across reopen',
      () async {
        const uid = 'u-hive-1';

        final profile = UserProfile(
          userId: uid,
          email: 'reader@booknest.app',
          displayName: 'Salma Adel',
          annualReadingGoal: 30,
          avatarUrl: '',
          themeMode: 'dark',
          createdAt: DateTime.utc(2026, 2, 1),
        );
        await cache.saveProfile(profile);

        final book = Book(
          bookId: 'b-hive-1',
          userId: uid,
          title: 'Designing Data-Intensive Applications',
          author: 'Martin Kleppmann',
          isbn: '9781449373320',
          totalPages: 616,
          currentPage: 154,
          coverUrl: '',
          shelfStatus: ShelfStatus.currentlyReading,
          genre: 'Distributed Systems',
          publicationYear: 2017,
          publisher: "O'Reilly Media",
          createdAt: DateTime.utc(2026, 3, 10),
          customShelfIds: const ['shelf-sys'],
        );
        await cache.upsertBook(book);

        const shelf = Shelf(
          shelfId: 'shelf-sys',
          userId: uid,
          shelfName: 'Systems Engineering',
          isDefault: false,
          bookCount: 1,
          bookIds: ['b-hive-1'],
        );
        await cache.upsertShelf(shelf);

        final session = ReadingSession(
          sessionId: 'sess-hive-1',
          bookId: 'b-hive-1',
          userId: uid,
          sessionDate: DateTime.utc(2026, 3, 12, 20),
          startPage: 100,
          endPage: 154,
          durationMinutes: 45,
          notes: 'Replication & consensus chapter',
        );
        await cache.upsertSession(session);

        final review = Review(
          reviewId: 'rev-hive-1',
          bookId: 'b-hive-1',
          userId: uid,
          starRating: 5,
          reviewText: 'Gold standard reference on distributed data.',
          quotes: const ['Data outlives code.'],
          createdAt: DateTime.utc(2026, 3, 15),
          updatedAt: DateTime.utc(2026, 3, 15),
        );
        await cache.upsertReview(review);

        await cache.enqueueSyncOperation(
          PendingSyncOperation(
            id: 'op-2',
            userId: uid,
            entityType: SyncEntityType.book,
            operation: 'update',
            payload: {'id': 'b-hive-1'},
            createdAt: DateTime.utc(2026, 3, 15, 10, 5),
          ),
        );
        await cache.enqueueSyncOperation(
          PendingSyncOperation(
            id: 'op-1',
            userId: uid,
            entityType: SyncEntityType.shelf,
            operation: 'insert',
            payload: {'id': 'shelf-sys'},
            createdAt: DateTime.utc(2026, 3, 15, 10, 0),
          ),
        );

        // Close Hive boxes and reopen a fresh service instance on the same directory.
        await cache.close();
        cache = HiveLocalCacheService(storagePathOverride: tempDir.path);

        final loadedProfile = await cache.getProfile(uid);
        final loadedBooks = await cache.getBooks(uid);
        final loadedShelves = await cache.getShelves(uid);
        final loadedSessions = await cache.getSessions(uid);
        final loadedReviews = await cache.getReviews(uid);
        final loadedOps = await cache.getPendingSyncOperations(uid);

        expect(loadedProfile, equals(profile));
        expect(loadedBooks.single, equals(book));
        expect(loadedBooks.single.customShelfIds, equals(['shelf-sys']));
        expect(loadedShelves.single, equals(shelf));
        expect(loadedSessions.single, equals(session));
        expect(loadedReviews.single, equals(review));
        expect(loadedOps.map((o) => o.id).toList(), equals(['op-1', 'op-2']));

        await cache.removePendingSyncOperation('op-1');
        final remainingOps = await cache.getPendingSyncOperations(uid);
        expect(remainingOps.map((o) => o.id).toList(), equals(['op-2']));

        await cache.deleteBook('b-hive-1');
        expect(await cache.getBooks(uid), isEmpty);
        expect(await cache.getSessions(uid), isEmpty);
        expect(await cache.getReviews(uid), isEmpty);

        await cache.clearUserCache(uid);
        expect(await cache.getProfile(uid), isNull);
        expect(await cache.getShelves(uid), isEmpty);
        expect(await cache.getPendingSyncOperations(uid), isEmpty);
      },
    );

    test(
      'persists fully offline mode, active session userId, and exports/imports JSON backup across reopen',
      () async {
        const uid = 'u-offline-1';
        await cache.setFullyOfflineMode(true);
        await cache.setActiveUserId(uid);

        final profile = UserProfile(
          userId: uid,
          email: 'offline@local.device',
          displayName: 'Local Reader',
          annualReadingGoal: 36,
          avatarUrl: '',
          themeMode: 'dark',
          username: 'local-reader',
          bio: 'Offline archive',
          isPublic: false,
          createdAt: DateTime.utc(2026, 4, 1),
        );
        await cache.saveProfile(profile);

        final book = Book(
          bookId: 'b-off-1',
          userId: uid,
          title: 'Pragmatic Programmer',
          author: 'David Thomas',
          isbn: '9780135957059',
          totalPages: 352,
          currentPage: 352,
          coverUrl: '',
          shelfStatus: ShelfStatus.completed,
          genre: 'Software Engineering',
          createdAt: DateTime.utc(2026, 4, 2),
          completedAt: DateTime.utc(2026, 4, 10),
        );
        await cache.upsertBook(book);

        final backup = await cache.exportUserBackup(uid);
        await cache.clearUserCache(uid);
        expect(await cache.getBooks(uid), isEmpty);

        final importedCount = await cache.importUserBackup(uid, backup);
        expect(importedCount, equals(1));

        // Simulate cold restart by closing & reopening Hive boxes on the same directory.
        await cache.close();
        cache = HiveLocalCacheService(storagePathOverride: tempDir.path);

        expect(await cache.getFullyOfflineMode(), isTrue);
        expect(await cache.getActiveUserId(), equals(uid));
        expect((await cache.getProfile(uid))?.annualReadingGoal, equals(36));
        expect(
          (await cache.getBooks(uid)).single.title,
          equals('Pragmatic Programmer'),
        );
      },
    );
  });
}
