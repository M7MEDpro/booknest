import 'package:booknest/data/repositories/book_repository.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/domain/use_cases/log_reading_progress_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_repositories.dart';

/// Verifies all 5 linearly independent basis paths of McCabe's V(G) = 5 CFG
/// from the BookNest System Specification:
/// - Path 1: n1 -> n2 -> n3 -> n4 -> n2 -> ... (Validation Error Cycle)
/// - Path 2: n1 -> n2 -> n3 -> n5 -> n6 -> n8 -> n9 -> n10 -> n11 -> n18
/// - Path 3: ... -> n10 -> n12 -> n13 -> n14 -> n18
/// - Path 4: ... -> n6 -> n8 -> ... -> n13 -> n15 -> n16 -> n17 -> n18
/// - Path 5: ... -> n6 -> n7 -> ... -> n13 -> n15 -> n16 -> n17 -> n18
void main() {
  group('LogReadingProgressUseCase — McCabe Basis Paths (V(G) = 5)', () {
    late FakeAuthRepository authRepo;
    late FakeBookRepository bookRepo;
    late LogReadingProgressUseCase useCase;
    late Book sampleBook;

    setUp(() {
      authRepo = FakeAuthRepository(
        initialUser: UserProfile(
          userId: 'user-1',
          email: 'reader@booknest.app',
          displayName: 'Mohamed',
          annualReadingGoal: 30,
          avatarUrl: '',
          themeMode: 'light',
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      );
      bookRepo = FakeBookRepository();
      sampleBook = Book(
        bookId: 'book-1',
        userId: 'user-1',
        title: 'Domain-Driven Design',
        author: 'Eric Evans',
        isbn: '9780321125217',
        totalPages: 350,
        currentPage: 100,
        coverUrl: '',
        shelfStatus: ShelfStatus.currentlyReading,
        genre: 'Software Engineering',
        createdAt: DateTime.utc(2026, 1, 2),
      );
      bookRepo.seedBooks([sampleBook]);
      useCase = LogReadingProgressUseCase(
        authRepository: authRepo,
        bookRepository: bookRepo,
      );
    });

    test(
      'Path 1 (Validation Error Cycle): rejects < 0 and > totalPages, then succeeds',
      () async {
        final negativeResult = await useCase.execute(
          book: sampleBook,
          inputPage: -5,
        );
        expect(negativeResult, isA<ProgressValidationError>());

        final overflowResult = await useCase.execute(
          book: sampleBook,
          inputPage: 999,
        );
        expect(overflowResult, isA<ProgressValidationError>());

        final validRetry = await useCase.execute(
          book: sampleBook,
          inputPage: 150,
          durationMinutes: 20,
        );
        expect(validRetry, isA<ProgressUpdatedInProgress>());
      },
    );

    test(
      'Path 2 (Authentication Session Failure): returns ProgressSessionExpired',
      () async {
        authRepo.validSession = false;

        final result = await useCase.execute(
          book: sampleBook,
          inputPage: 140,
        );

        expect(result, isA<ProgressSessionExpired>());
      },
    );

    test(
      'Path 3 (PostgreSQL Storage / RLS Failure): returns ProgressSyncError',
      () async {
        bookRepo.simulateOffline = true;

        final result = await useCase.execute(
          book: sampleBook,
          inputPage: 175,
          durationMinutes: 30,
        );

        expect(result, isA<ProgressSyncError>());
        final syncError = result as ProgressSyncError;
        expect(syncError.queuedOffline, isTrue);
        expect(syncError.locallyUpdatedBook?.currentPage, equals(175));
        expect(bookRepo.pendingSyncCount, equals(1));

        // Non-queued RLS failure branch check
        final failingRepo = _AlwaysFailBookRepository();
        final rlsUseCase = LogReadingProgressUseCase(
          authRepository: authRepo,
          bookRepository: failingRepo,
        );
        final rlsResult = await rlsUseCase.execute(
          book: sampleBook,
          inputPage: 175,
        );
        expect(rlsResult, isA<ProgressSyncError>());
        expect((rlsResult as ProgressSyncError).queuedOffline, isFalse);
      },
    );

    test(
      'Path 4 (Nominal Progress Log — Reading in Progress): computes % and logs session',
      () async {
        final result = await useCase.execute(
          book: sampleBook,
          inputPage: 210,
          durationMinutes: 35,
          notes: 'Finished chapter 8',
        );

        expect(result, isA<ProgressUpdatedInProgress>());
        final updated = result as ProgressUpdatedInProgress;
        expect(updated.book.currentPage, equals(210));
        expect(updated.book.shelfStatus, equals(ShelfStatus.currentlyReading));
        expect(updated.progressPercent, closeTo(60.0, 0.001));
        expect(updated.session.getPagesRead(), equals(110));
        expect(updated.session.durationMinutes, equals(35));
      },
    );

    test(
      'Path 5 (Nominal Progress Log — 100% Completion Celebration): marks COMPLETED',
      () async {
        final result = await useCase.execute(
          book: sampleBook,
          inputPage: 350,
          durationMinutes: 45,
        );

        expect(result, isA<ProgressCompletedCelebration>());
        final celebration = result as ProgressCompletedCelebration;
        expect(celebration.book.currentPage, equals(350));
        expect(celebration.book.calculatePercentage(), equals(100.0));
        expect(celebration.book.shelfStatus, equals(ShelfStatus.completed));
        expect(celebration.book.completedAt, isNotNull);
        expect(celebration.session.getPagesRead(), equals(250));
      },
    );
  });
}

class _AlwaysFailBookRepository extends FakeBookRepository {
  @override
  Future<BookProgressSaveResult> updateProgress({
    required Book book,
    required int newPage,
    required int durationMinutes,
    String notes = '',
  }) {
    throw const SyncException('RLS policy violation', queuedOffline: false);
  }
}
