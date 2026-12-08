import 'package:booknest/app/booknest_app.dart';
import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_repositories.dart';

/// End-to-End Use Case Verification Suite covering UC1 through UC8
/// from BookNest_SW2_System_Specification_2026.pdf plus narrow dark-mode a11y.
void main() {
  setUpAll(() {
    BookNestTypography.useGoogleFonts = false;
    BookNestMotion.reduceMotion = true;
  });

  Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('BookNest End-to-End Use Cases (UC1–UC8)', () {
    testWidgets(
      'executes full UC1–UC8 lifecycle across Auth, Dashboard, Library, Details, Analytics, Profile, and Offline Sync',
      (tester) async {
        tester.view.physicalSize = const Size(430, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository();
        final bookRepo = FakeBookRepository(cacheService: cache);
        final shelfRepo = FakeShelfRepository();
        final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);

        bookRepo.isbnDirectory['9780132350884'] = const BookMetadata(
          isbn: '9780132350884',
          title: 'Clean Code',
          author: 'Robert C. Martin',
          totalPages: 464,
          genre: 'Software Engineering',
          coverUrl: '',
          publisher: 'Prentice Hall',
          publicationYear: 2008,
          description: 'A handbook of agile software craftsmanship.',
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

        // -------------------------------------------------------------------
        // UC1: Login Validation + User Registration & Goal Configuration
        // -------------------------------------------------------------------
        await tester.enterText(
          find.byKey(const ValueKey('login_email_input')),
          'invalid-email',
        );
        await tester.tap(find.byKey(const ValueKey('login_submit_btn')));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('login_error_banner')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('register_name_input')),
          'Mohamed Badawy',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_email_input')),
          'mohamed@ecu.edu.eg',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_password_input')),
          'securePass123',
        );
        await tester.tap(find.byKey(const ValueKey('register_goal_plus')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('register_submit_btn')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Mohamed Badawy'), findsOneWidget);
        expect(find.byKey(const ValueKey('kpi_annual_goal')), findsOneWidget);

        // -------------------------------------------------------------------
        // UC2: ISBN Lookup Book + Manual Second Book -> Multi-Book Hero Carousel + Edit
        // -------------------------------------------------------------------
        await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('book_isbn_input')),
          '9780132350884',
        );
        await tester.tap(find.byKey(const ValueKey('isbn_lookup_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Clean Code'), findsWidgets);

        await tester.tap(
          find.byKey(const ValueKey('add_status_CURRENTLY_READING')),
        );
        await tester.pump();
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );
        expect(find.text('Clean Code'), findsWidgets);

        // Add second active book manually to verify carousel & editing refresh.
        await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('book_title_input')),
          'Pragmatic Programmer',
        );
        await tester.enterText(
          find.byKey(const ValueKey('book_author_input')),
          'Andrew Hunt',
        );
        await tester.enterText(
          find.byKey(const ValueKey('book_pages_input')),
          '352',
        );
        await tester.enterText(
          find.byKey(const ValueKey('book_genre_input')),
          'Architecture',
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('add_status_CURRENTLY_READING')),
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );

        expect(find.text('1 of 2'), findsOneWidget);

        // Edit the second book from Details and confirm immediate title refresh.
        final secondBookId = bookRepo.remoteBooksSnapshot
            .firstWhere((b) => b.title == 'Pragmatic Programmer')
            .bookId;
        await tester.tap(
          find.byKey(ValueKey('dashboard_hero_$secondBookId')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('edit_book_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('book_title_input')),
          'The Pragmatic Programmer',
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );
        expect(find.text('The Pragmatic Programmer'), findsWidgets);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // -------------------------------------------------------------------
        // UC3: Custom Shelf Create, Rename, Assign to Book
        // -------------------------------------------------------------------
        await tester.tap(find.byKey(const ValueKey('nav_library')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('manage_shelves_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('new_shelf_name_input')),
          'SE Syllabus',
        );
        await tester.tap(find.byKey(const ValueKey('create_shelf_btn')));
        await tester.pumpAndSettle();

        final shelves = await shelfRepo.fetchUserShelves(
          authRepo.currentUser!.userId,
        );
        final createdShelf = shelves.firstWhere(
          (s) => s.shelfName == 'SE Syllabus',
        );
        await tester.tap(
          find.byKey(ValueKey('rename_shelf_${createdShelf.shelfId}')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('rename_shelf_input')),
          'SE Core',
        );
        await tester.tap(
          find.byKey(const ValueKey('rename_shelf_confirm_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('SE Core'), findsWidgets);

        await tester.tapAt(const Offset(200, 40));
        await tester.pumpAndSettle();

        final cleanCodeBook = bookRepo.remoteBooksSnapshot.firstWhere(
          (b) => b.title == 'Clean Code',
        );
        await tester.tap(
          find.byKey(ValueKey('book_card_${cleanCodeBook.bookId}')),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('SE Core'),
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('SE Core'));
        await tester.pumpAndSettle();

        // -------------------------------------------------------------------
        // UC4: Reading Progress (Validation Error + Partial + 100% Celebration)
        // -------------------------------------------------------------------
        await tester.ensureVisible(
          find.byKey(const ValueKey('open_log_progress_btn')),
        );
        await tester.tap(find.byKey(const ValueKey('open_log_progress_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('progress_page_input')),
          '999',
        );
        await tester.tap(
          find.byKey(const ValueKey('update_progress_submit_btn')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('progress_validation_error')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey('progress_page_input')),
          '232',
        );
        await tester.tap(
          find.byKey(const ValueKey('update_progress_submit_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Page 232 of 464'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('open_log_progress_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('progress_finish_book_btn')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('update_progress_submit_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Book completed'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('celebration_done_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Completed'), findsWidgets);
        expect(find.text('Page 464 of 464'), findsOneWidget);

        // -------------------------------------------------------------------
        // UC5: Qualitative Rating, Review & Memorable Quotes (Create, Edit, Delete, Re-create)
        // -------------------------------------------------------------------
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('open_review_editor_btn')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('open_review_editor_btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('star_rating_4')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const ValueKey('review_text_input')),
          'Initial draft review.',
        );
        await tester.enterText(
          find.byKey(const ValueKey('quote_input')),
          'Clean code always looks like it was written by someone who cares.',
        );
        await tester.tap(find.byKey(const ValueKey('add_quote_btn')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('save_review_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Initial draft review.'), findsOneWidget);

        // Edit and delete flow
        await tester.tap(find.byKey(const ValueKey('open_review_editor_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('delete_review_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Initial draft review.'), findsNothing);

        // Author final 5-star review + quote
        await tester.tap(find.byKey(const ValueKey('open_review_editor_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('star_rating_5')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const ValueKey('review_text_input')),
          'Essential software engineering craftsmanship guide.',
        );
        await tester.enterText(
          find.byKey(const ValueKey('quote_input')),
          'Functions should do one thing.',
        );
        await tester.tap(find.byKey(const ValueKey('add_quote_btn')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('save_review_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text('Essential software engineering craftsmanship guide.'),
          findsOneWidget,
        );

        await tester.pageBack();
        await tester.pumpAndSettle();

        // -------------------------------------------------------------------
        // UC6: Search, Multi-Filter Sheet, Sort Menu, Custom Shelf Tab, Grid/List Toggle
        // -------------------------------------------------------------------
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('shelf_tab_SE Core')),
        );
        expect(
          find.byKey(ValueKey('book_card_${cleanCodeBook.bookId}')),
          findsOneWidget,
        );
        expect(find.byKey(ValueKey('book_card_$secondBookId')), findsNothing);

        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('shelf_tab_all')),
        );

        await tester.tap(find.byKey(const ValueKey('library_filter_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('filter_genre_Software Engineering')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('filter_rating_4')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('apply_filters_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('book_card_${cleanCodeBook.bookId}')),
          findsOneWidget,
        );
        expect(find.byKey(ValueKey('book_card_$secondBookId')), findsNothing);

        // Reset filter via Search empty-state Clear Filters button
        await tester.enterText(
          find.byKey(const ValueKey('library_search_input')),
          'Unmatched Title',
        );
        await tester.pump();
        expect(find.text('No matching books found'), findsOneWidget);
        await tester.tap(find.text('Clear Filters'));
        await tester.pumpAndSettle();

        // Toggle Grid View & back to List View
        await tester.tap(find.byKey(const ValueKey('toggle_view_mode_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('book_grid_card_${cleanCodeBook.bookId}')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('toggle_view_mode_btn')));
        await tester.pumpAndSettle();

        // Sort alphabetically by title
        await tester.tap(find.byKey(const ValueKey('library_sort_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sort_titleAsc')));
        await tester.pumpAndSettle();

        // Delete custom shelf in manager sheet
        await tester.tap(find.byKey(const ValueKey('manage_shelves_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('delete_shelf_${createdShelf.shelfId}')),
        );
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(200, 40));
        await tester.pumpAndSettle();

        // -------------------------------------------------------------------
        // UC7: Analytics Auto-Refreshed Without Pull-to-Refresh + Year Switch
        // -------------------------------------------------------------------
        await tester.tap(find.byKey(const ValueKey('nav_analytics')));
        await tester.pumpAndSettle();

        expect(find.text('Reading Analytics'), findsOneWidget);
        expect(find.text('Monthly Reading Velocity'), findsOneWidget);
        expect(find.text('Genre Distribution'), findsOneWidget);
        expect(find.text('Reading Sessions Calendar'), findsOneWidget);
        expect(find.textContaining('1/25'), findsWidgets);

        await tester.tap(find.byKey(const ValueKey('analytics_year_dropdown')));
        await tester.pumpAndSettle();
        final prevYear = DateTime.now().year - 1;
        await tester.tap(find.text('$prevYear').last);
        await tester.pumpAndSettle();

        // -------------------------------------------------------------------
        // UC8: Profile Update Preserving Completed Count + Offline Sync + Sign Out/In
        // -------------------------------------------------------------------
        await tester.tap(find.byKey(const ValueKey('nav_profile')));
        await tester.pumpAndSettle();
        expect(find.textContaining('1 books finished'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('profile_name_input')),
          'Mohamed B.',
        );
        await scrollAndTap(tester, find.text('Dark'));
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_profile_btn')),
        );
        expect(
          find.text('Profile & reading goal updated.'),
          findsOneWidget,
        );
        expect(find.textContaining('1 books finished'), findsOneWidget);

        // Offline queue insert -> verify zero offline UI clutter + silent background sync replay
        bookRepo.simulateOffline = true;
        await bookRepo.insertBook(
          bookRepo.remoteBooksSnapshot.first.copyWith(
            bookId: 'offline-book-3',
            title: 'Designing Data-Intensive Applications',
            author: 'Martin Kleppmann',
            currentPage: 40,
            totalPages: 616,
          ),
        );
        expect(bookRepo.pendingSyncCount, equals(1));
        await tester.pump();
        expect(find.byKey(const ValueKey('sync_status_pill')), findsNothing);
        expect(find.textContaining('Offline'), findsNothing);
        expect(find.text('Sync Now'), findsNothing);

        bookRepo.simulateOffline = false;
        await bookRepo.syncPendingChanges(authRepo.currentUser!.userId);
        await tester.pumpAndSettle();
        expect(bookRepo.pendingSyncCount, equals(0));
        expect(bookRepo.remoteBooksSnapshot.length, equals(3));

        // Verify Quote appeared on Dashboard
        await tester.tap(find.byKey(const ValueKey('nav_dashboard')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.textContaining('Functions should do one thing.'),
          220,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          find.textContaining('Functions should do one thing.'),
          findsOneWidget,
        );

        // Sign Out -> Login Screen -> Sign Back In
        await tester.tap(find.byKey(const ValueKey('nav_profile')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sign_out_btn')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('sign_out_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('login_submit_btn')), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('login_email_input')),
          'mohamed@ecu.edu.eg',
        );
        await tester.enterText(
          find.byKey(const ValueKey('login_password_input')),
          'securePass123',
        );
        await tester.tap(find.byKey(const ValueKey('login_submit_btn')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Mohamed B.'), findsOneWidget);
      },
    );

    testWidgets(
      'narrow 360x640 phone in Dark Mode renders all 4 primary tabs without overflow or WCAG violations',
      (tester) async {
        final handle = tester.ensureSemantics();

        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository();
        final bookRepo = FakeBookRepository(cacheService: cache);
        final shelfRepo = FakeShelfRepository();
        final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);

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

        // Register & add two currently reading books
        await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('register_name_input')),
          'Nadia',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_email_input')),
          'nadia@booknest.app',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_password_input')),
          'password123',
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('register_submit_btn')),
        );

        for (final title in ['Deep Work', 'Atomic Habits']) {
          await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('book_title_input')),
            title,
          );
          await tester.enterText(
            find.byKey(const ValueKey('book_author_input')),
            'Author',
          );
          await scrollAndTap(
            tester,
            find.byKey(const ValueKey('add_status_CURRENTLY_READING')),
          );
          await scrollAndTap(
            tester,
            find.byKey(const ValueKey('save_book_btn')),
          );
        }

        // Switch to Dark Mode on Profile
        await tester.tap(find.byKey(const ValueKey('nav_profile')));
        await tester.pumpAndSettle();
        await scrollAndTap(tester, find.text('Dark'));
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_profile_btn')),
        );
        await tester.drag(
          find.byType(SingleChildScrollView).last,
          const Offset(0, 400),
        );
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

        // Walk all tabs in 360x640 Dark Mode verifying zero overflow and WCAG guidelines
        for (final navKey in const [
          'nav_dashboard',
          'nav_library',
          'nav_analytics',
          'nav_profile',
        ]) {
          await tester.tap(find.byKey(ValueKey(navKey)));
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        handle.dispose();
      },
    );

    testWidgets(
      'dashboardOnlyModeProvider renders desktop-first sidebar on wide web and compact top bar on narrow mobile without overflow or WCAG violations',
      (tester) async {
        final handle = tester.ensureSemantics();

        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository();
        final bookRepo = FakeBookRepository(cacheService: cache);
        final shelfRepo = FakeShelfRepository();
        final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);
        final publicProfileRepo = FakePublicProfileRepository(
          authRepository: authRepo,
          bookRepository: bookRepo,
          reviewRepository: reviewRepo,
        );

        addTearDown(() async {
          await authRepo.dispose();
          await bookRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dashboardOnlyModeProvider.overrideWithValue(true),
              localCacheServiceProvider.overrideWithValue(cache),
              realtimeSyncServiceProvider.overrideWithValue(null),
              authRepositoryProvider.overrideWithValue(authRepo),
              bookRepositoryProvider.overrideWithValue(bookRepo),
              shelfRepositoryProvider.overrideWithValue(shelfRepo),
              reviewRepositoryProvider.overrideWithValue(reviewRepo),
              publicProfileRepositoryProvider.overrideWithValue(
                publicProfileRepo,
              ),
            ],
            child: const BookNestApp(autoInitializeSession: false),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('register_name_input')),
          'Tariq',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_email_input')),
          'tariq@booknest.app',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_password_input')),
          'password123',
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('register_submit_btn')),
        );

        expect(
          find.byKey(const ValueKey('dashboard_desktop_sidebar')),
          findsOneWidget,
        );
        expect(find.text('Cloud synced'), findsNothing);
        expect(find.text('Library snapshot'), findsOneWidget);
        expect(find.textContaining('Tariq'), findsWidgets);
        expect(find.byKey(const ValueKey('kpi_annual_goal')), findsOneWidget);
        expect(find.byKey(const ValueKey('nav_library')), findsNothing);
        expect(find.byKey(const ValueKey('nav_analytics')), findsNothing);
        expect(find.byKey(const ValueKey('nav_profile')), findsNothing);
        expect(
          find.byKey(const ValueKey('dashboard_open_analytics_btn')),
          findsNothing,
        );
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        // Edit Annual Goal directly from KPI tile
        await tester.tap(find.byKey(const ValueKey('kpi_annual_goal')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('edit_goal_input')),
          '36',
        );
        await tester.tap(find.byKey(const ValueKey('save_goal_dialog_btn')));
        await tester.pumpAndSettle();
        expect(find.text('0 / 36'), findsWidgets);

        await tester.tap(
          find.byKey(const ValueKey('dashboard_theme_toggle_btn')),
        );
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('book_title_input')),
          'The Pragmatic Programmer',
        );
        await tester.enterText(
          find.byKey(const ValueKey('book_author_input')),
          'David Thomas',
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('add_status_CURRENTLY_READING')),
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );
        expect(find.text('The Pragmatic Programmer'), findsWidgets);

        // Open MyAnimeList-style public profile & verify it loads cleanly
        await tester.tap(find.byKey(const ValueKey('open_public_profile_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Book Statistics'), findsOneWidget);
        expect(find.text('Reading List'), findsOneWidget);
        expect(find.text('The Pragmatic Programmer'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('public_profile_nav_btn')));
        await tester.pumpAndSettle();

        // Verify compact mobile web fallback (< 960px) renders cleanly.
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('dashboard_desktop_sidebar')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('quick_add_book_fab')),
          findsOneWidget,
        );
        handle.dispose();
      },
    );

    testWidgets(
      'Settings screen provides clean Export & Import Backup without offline-mode toggles',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository();
        final bookRepo = FakeBookRepository(cacheService: cache);
        final shelfRepo = FakeShelfRepository();
        final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);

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

        expect(
          find.byKey(const ValueKey('continue_offline_btn')),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('register_name_input')),
          'Salma',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_email_input')),
          'salma@booknest.app',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_password_input')),
          'password123',
        );
        await scrollAndTap(
          tester,
          find.byKey(const ValueKey('register_submit_btn')),
        );

        await tester.tap(find.byKey(const ValueKey('nav_profile')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('export_backup_btn')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.byKey(const ValueKey('export_backup_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('import_backup_btn')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('fully_offline_mode_switch')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('profile_sync_now_btn')),
          findsNothing,
        );
      },
    );
  });
}
