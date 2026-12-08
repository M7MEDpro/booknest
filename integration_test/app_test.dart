import 'package:booknest/app/booknest_app.dart';
import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/fake_repositories.dart';

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// On-device Android/Flutter integration test executing full UC1–UC8 workflows.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('BookNest full UC1–UC8 on-device E2E integration journey', (
    tester,
  ) async {
    BookNestTypography.useGoogleFonts = false;
    BookNestMotion.reduceMotion = true;

    final cache = InMemoryLocalCacheService();
    final authRepo = FakeAuthRepository();
    final bookRepo = FakeBookRepository(cacheService: cache);
    final shelfRepo = FakeShelfRepository();
    final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);

    bookRepo.isbnDirectory['9780134494166'] = const BookMetadata(
      isbn: '9780134494166',
      title: 'Clean Architecture',
      author: 'Robert C. Martin',
      totalPages: 432,
      genre: 'Software Engineering',
      coverUrl: '',
      publisher: 'Pearson',
      publicationYear: 2017,
      description: "A Craftsman's Guide to Software Structure and Design.",
    );

    addTearDown(() async {
      await authRepo.dispose();
      await bookRepo.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localCacheServiceProvider.overrideWithValue(cache),
          realtimeSyncServiceProvider.overrideWithValue(null),
          authRepositoryProvider.overrideWithValue(authRepo),
          bookRepositoryProvider.overrideWithValue(bookRepo),
          shelfRepositoryProvider.overrideWithValue(shelfRepo),
          reviewRepositoryProvider.overrideWithValue(reviewRepo),
        ],
        child: const BookNestApp(autoInitializeSession: false),
      ),
    );
    await tester.pumpAndSettle();

    // UC1: Register & set initial reading goal
    await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('register_name_input')),
      'Yasmin Hassan',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register_email_input')),
      'yasmin@ecu.edu.eg',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register_password_input')),
      'secret1234',
    );
    await tester.tap(find.byKey(const ValueKey('register_goal_plus')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('register_submit_btn')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Yasmin Hassan'), findsOneWidget);
    expect(find.byKey(const ValueKey('kpi_annual_goal')), findsOneWidget);

    // UC2: Add Book via ISBN Lookup
    await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('book_isbn_input')),
      '9780134494166',
    );
    await tester.tap(find.byKey(const ValueKey('isbn_lookup_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Clean Architecture'), findsWidgets);

    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('add_status_CURRENTLY_READING')),
    );
    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('save_book_btn')),
    );
    expect(find.text('Clean Architecture'), findsWidgets);

    // UC3: Custom Shelf Create & Assign
    await tester.tap(find.byKey(const ValueKey('nav_library')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('manage_shelves_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new_shelf_name_input')),
      'Core CS',
    );
    await tester.tap(find.byKey(const ValueKey('create_shelf_btn')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    final book = bookRepo.remoteBooksSnapshot.first;
    await tester.tap(find.byKey(ValueKey('book_card_${book.bookId}')));
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, find.text('Core CS'));

    // UC4: Progress Validation + Completion Celebration
    await tester.ensureVisible(
      find.byKey(const ValueKey('open_log_progress_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('open_log_progress_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('progress_page_input')),
      '999',
    );
    await tester.tap(find.byKey(const ValueKey('update_progress_submit_btn')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('progress_validation_error')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('progress_finish_book_btn')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('update_progress_submit_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Book completed'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('celebration_done_btn')));
    await tester.pumpAndSettle();

    // UC5: Review & Quote
    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('open_review_editor_btn')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('review_text_input')),
      'Clear boundaries and dependency rule explanations.',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quote_input')),
      'Good architecture makes the system easy to understand and maintain.',
    );
    await tester.tap(find.byKey(const ValueKey('add_quote_btn')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('save_review_btn')));
    await tester.pumpAndSettle();
    expect(
      find.text('Clear boundaries and dependency rule explanations.'),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();

    // UC6: Search & Grid Toggle
    await tester.enterText(
      find.byKey(const ValueKey('library_search_input')),
      'Clean Architecture',
    );
    await tester.pump();
    expect(find.byKey(ValueKey('book_card_${book.bookId}')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('library_search_input')),
      '',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('toggle_view_mode_btn')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('book_grid_card_${book.bookId}')),
      findsOneWidget,
    );

    // UC7: Analytics Charts & Calendar
    await tester.tap(find.byKey(const ValueKey('nav_analytics')));
    await tester.pumpAndSettle();
    expect(find.text('Reading Analytics'), findsOneWidget);
    expect(find.text('Monthly Reading Velocity'), findsOneWidget);
    expect(find.text('Reading Sessions Calendar'), findsOneWidget);

    // UC8: Profile Theme & Silent Automatic Background Sync
    await tester.tap(find.byKey(const ValueKey('nav_profile')));
    await tester.pumpAndSettle();
    await _scrollAndTap(tester, find.text('Dark'));
    await _scrollAndTap(tester, find.byKey(const ValueKey('save_profile_btn')));
    expect(find.text('Profile & reading goal updated.'), findsOneWidget);

    bookRepo.simulateOffline = true;
    await bookRepo.insertBook(
      bookRepo.remoteBooksSnapshot.first.copyWith(
        bookId: 'offline-device-book',
        title: 'Domain-Driven Design',
        author: 'Eric Evans',
      ),
    );
    expect(bookRepo.pendingSyncCount, equals(1));
    await tester.pump();
    expect(find.byKey(const ValueKey('sync_status_pill')), findsNothing);
    expect(find.byKey(const ValueKey('profile_sync_now_btn')), findsNothing);

    bookRepo.simulateOffline = false;
    await bookRepo.syncPendingChanges(authRepo.currentUser!.userId);
    await tester.pumpAndSettle();
    expect(bookRepo.pendingSyncCount, equals(0));
    expect(bookRepo.remoteBooksSnapshot.length, equals(2));
  });
}
