import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/domain/use_cases/filter_and_sort_catalog_use_case.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_repositories.dart';

void main() {
  group('Riverpod MVVM ViewModels', () {
    late FakeAuthRepository authRepo;
    late FakeBookRepository bookRepo;
    late FakeShelfRepository shelfRepo;
    late FakeReviewRepository reviewRepo;
    late ProviderContainer container;
    late UserProfile user;
    late Book seedBook;

    setUp(() {
      user = UserProfile(
        userId: 'u-1',
        email: 'mohamed@booknest.app',
        displayName: 'Mohamed',
        annualReadingGoal: 20,
        avatarUrl: '',
        themeMode: 'light',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      authRepo = FakeAuthRepository(initialUser: user);
      authRepo.seedUser(user);
      bookRepo = FakeBookRepository();
      shelfRepo = FakeShelfRepository();
      reviewRepo = FakeReviewRepository(bookRepository: bookRepo);

      seedBook = Book(
        bookId: 'b-1',
        userId: 'u-1',
        title: 'The Mythical Man-Month',
        author: 'Frederick P. Brooks',
        isbn: '9780201835953',
        totalPages: 322,
        currentPage: 100,
        coverUrl: '',
        shelfStatus: ShelfStatus.currentlyReading,
        genre: 'Software Engineering',
        publicationYear: 1995,
        createdAt: DateTime.utc(2026, 3, 1),
      );
      bookRepo.seedBooks([seedBook]);

      container = ProviderContainer(
        overrides: [
          realtimeSyncServiceProvider.overrideWithValue(null),
          authRepositoryProvider.overrideWithValue(authRepo),
          bookRepositoryProvider.overrideWithValue(bookRepo),
          shelfRepositoryProvider.overrideWithValue(shelfRepo),
          reviewRepositoryProvider.overrideWithValue(reviewRepo),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await authRepo.dispose();
      await bookRepo.dispose();
    });

    test(
      'DashboardViewModel loads KPIs and logs quick progress to completion',
      () async {
        final dashboard = container.read(dashboardViewModelProvider.notifier);
        await dashboard.load();

        var state = container.read(dashboardViewModelProvider);
        expect(state.currentlyReadingBooks.length, equals(1));
        expect(state.analytics?.annualGoal, equals(20));

        final result = await dashboard.logQuickProgress(
          book: seedBook,
          newPage: 322,
          durationMinutes: 40,
        );
        expect(result, isA<ProgressCompletedCelebration>());

        state = container.read(dashboardViewModelProvider);
        expect(state.celebratedBookTitle, equals('The Mythical Man-Month'));
        expect(state.analytics?.booksFinishedThisYear, equals(1));
      },
    );

    test(
      'LibraryViewModel manages custom shelves, search, and sorting',
      () async {
        final library = container.read(libraryViewModelProvider.notifier);
        await library.loadLibrary();

        final custom = await library.createCustomShelf('SE Classics');
        expect(custom, isNotNull);

        library.setSearchQuery('Brooks');
        expect(library.filteredBooks.length, equals(1));

        library.setSearchQuery('Nonexistent');
        expect(library.filteredBooks, isEmpty);

        library.clearFilters();
        library.setSortOption(CatalogSortOption.titleAsc);
        expect(
          library.filteredBooks.single.title,
          equals('The Mythical Man-Month'),
        );
      },
    );

    test('BookDetailsViewModel saves and deletes reviews and quotes', () async {
      final details = container.read(bookDetailsViewModelProvider.notifier);
      await details.loadBook('b-1');

      await details.saveReview(
        starRating: 5,
        reviewText: 'Timeless essays on software teams.',
        quotes: ['Adding manpower to a late software project makes it later.'],
      );
      var state = container.read(bookDetailsViewModelProvider);
      expect(state.review?.starRating, equals(5));
      expect(state.book?.rating, equals(5.0));

      await details.deleteReview();
      state = container.read(bookDetailsViewModelProvider);
      expect(state.review, isNull);
      expect(state.book?.rating, equals(0.0));
    });

    test(
      'ProfileViewModel updates goal and theme mode on AuthViewModel',
      () async {
        final profileVm = container.read(profileViewModelProvider.notifier);
        await profileVm.load();
        await profileVm.savePreferences(
          displayName: 'Mohamed Badawy',
          annualGoal: 35,
          themeMode: 'dark',
        );

        final authState = container.read(authViewModelProvider);
        expect(authState.currentUser?.displayName, equals('Mohamed Badawy'));
        expect(authState.currentUser?.annualReadingGoal, equals(35));
        expect(authState.themeMode, equals(ThemeMode.dark));
      },
    );
  });
}
