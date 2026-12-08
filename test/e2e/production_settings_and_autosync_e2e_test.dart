import 'dart:async';

import 'package:booknest/app/booknest_app.dart';
import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/app/router/app_router.dart';
import 'package:booknest/data/repositories/public_profile_repository.dart';
import 'package:booknest/data/services/local_backup_file_service.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/public_reader_profile.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/domain/use_cases/compute_reading_analytics_use_case.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_theme.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/booknest_skeleton.dart';
import 'package:booknest/ui/features/profile/view_models/profile_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_repositories.dart';

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _DelayedPublicProfileRepository implements PublicProfileRepository {
  _DelayedPublicProfileRepository(this._completer);

  final Completer<PublicReaderProfile?> _completer;

  @override
  Future<PublicReaderProfile?> fetchByUsername(String username) =>
      _completer.future;
}

class _InMemoryBackupFileService extends LocalBackupFileService {
  const _InMemoryBackupFileService();

  @override
  Future<String?> saveBackupFile(Map<String, dynamic> backup) async => null;
}

void main() {
  setUpAll(() {
    BookNestTypography.useGoogleFonts = false;
    BookNestMotion.reduceMotion = true;
  });

  group('Production E2E — Settings, Auto-Sync, Skeletons & Session Restore', () {
    testWidgets(
      'boots directly onto /dashboard without flashing /login when initialSessionUserProvider is pre-hydrated',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final seededUser = UserProfile(
          userId: 'u-boot',
          email: 'boot@booknest.app',
          displayName: 'Instant Reader',
          annualReadingGoal: 30,
          avatarUrl: '',
          themeMode: 'light',
          username: 'instant-reader',
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository(initialUser: seededUser);
        authRepo.seedUser(seededUser);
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
              dashboardOnlyModeProvider.overrideWithValue(true),
              initialSessionUserProvider.overrideWithValue(seededUser),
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

        // On frame 0 (even before pumpAndSettle), login screen is NEVER shown.
        expect(find.byKey(const ValueKey('login_submit_btn')), findsNothing);
        expect(
          find.byKey(const ValueKey('dashboard_desktop_sidebar')),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Instant Reader'), findsWidgets);
        expect(find.byKey(const ValueKey('login_submit_btn')), findsNothing);
      },
    );

    testWidgets(
      'renders editorial skeleton loaders in Light and Dark themes without flicker or layout errors',
      (tester) async {
        for (final theme in [BookNestTheme.light(), BookNestTheme.dark()]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      DashboardSkeleton(isDesktop: true),
                      PublicProfileSkeleton(),
                      AnalyticsSkeleton(),
                      SettingsSkeleton(),
                      SizedBox(height: 220, child: LibrarySkeleton()),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('dashboard_skeleton')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('public_profile_skeleton')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('analytics_skeleton')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('settings_skeleton')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('library_skeleton')),
            findsOneWidget,
          );
        }

        // BookNestAppLoadingSkeleton renders boot shell without crashing.
        await tester.pumpWidget(
          MaterialApp(
            theme: BookNestTheme.dark(),
            home: const BookNestAppLoadingSkeleton(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('app_boot_skeleton_scaffold')),
          findsOneWidget,
        );

        // Delayed public profile fetch displays PublicProfileSkeleton then populated UI.
        final completer = Completer<PublicReaderProfile?>();
        final authRepo = FakeAuthRepository();
        final slowContainer = ProviderContainer(
          overrides: [
            dashboardOnlyModeProvider.overrideWithValue(true),
            authRepositoryProvider.overrideWithValue(authRepo),
            publicProfileRepositoryProvider.overrideWithValue(
              _DelayedPublicProfileRepository(completer),
            ),
            realtimeSyncServiceProvider.overrideWithValue(null),
          ],
        );
        addTearDown(slowContainer.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: slowContainer,
            child: const BookNestApp(autoInitializeSession: false),
          ),
        );
        await tester.pumpAndSettle();
        slowContainer.read(appRouterProvider).go('/u/slow-reader');
        await tester.pump();
        await tester.pump();
        expect(
          find.byKey(const ValueKey('public_profile_skeleton')),
          findsOneWidget,
        );
        completer.complete(
          PublicReaderProfile(
            profile: UserProfile(
              userId: 'u-slow',
              email: '',
              displayName: 'Slow Loaded Reader',
              annualReadingGoal: 12,
              avatarUrl: '',
              themeMode: 'light',
              username: 'slow-reader',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
            books: const [],
            reviews: const [],
            sessions: const [],
            analytics: const ComputeReadingAnalyticsUseCase().execute(
              books: const [],
              sessions: const [],
              annualGoal: 12,
              selectedYear: 2026,
            ),
            meanScore: 0,
            currentlyReadingCount: 0,
            completedCount: 0,
            wantToReadCount: 0,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Slow Loaded Reader'), findsWidgets);
        await authRepo.dispose();
      },
    );

    testWidgets(
      'Create Account handles Email Confirmation, Resend email, and duplicate account validation cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository(requireEmailConfirmation: true);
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
              dashboardOnlyModeProvider.overrideWithValue(true),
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

        await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
        await tester.pumpAndSettle();

        // Empty validation error
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('register_submit_btn')),
        );
        expect(
          find.byKey(const ValueKey('register_error_banner')),
          findsOneWidget,
        );

        // Valid signup awaiting email verification
        await tester.enterText(
          find.byKey(const ValueKey('register_name_input')),
          'Hana Ali',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_email_input')),
          'hana@booknest.app',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_password_input')),
          'Secret123!',
        );
        await tester.tap(find.byKey(const ValueKey('register_goal_plus')));
        await tester.pump();
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('register_submit_btn')),
        );

        // Sage confirmation banner + resend button appear, NOT red error banner.
        expect(
          find.byKey(const ValueKey('register_confirmation_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('register_error_banner')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('resend_confirmation_btn')),
          findsOneWidget,
        );

        // Resend confirmation email
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('resend_confirmation_btn')),
        );
        expect(authRepo.lastResentEmail, equals('hana@booknest.app'));
        expect(
          find.textContaining('Confirmation email re-sent'),
          findsOneWidget,
        );

        // Navigate back to Sign In and verify duplicate signup shows error
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('confirmation_go_to_login_btn')),
        );
        expect(find.byKey(const ValueKey('login_submit_btn')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('go_to_register_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('register_name_input')),
          'Hana Ali',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_email_input')),
          'hana@booknest.app',
        );
        await tester.enterText(
          find.byKey(const ValueKey('register_password_input')),
          'Secret123!',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('register_submit_btn')),
        );
        expect(
          find.byKey(const ValueKey('register_error_banner')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Desktop /settings allows editing @username, bio, goal & theme, rejects invalid handles, and updates /u/:username live',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final seededUser = UserProfile(
          userId: 'u-settings',
          email: 'reader@booknest.app',
          displayName: 'Old Name',
          annualReadingGoal: 24,
          avatarUrl: '',
          themeMode: 'light',
          username: 'old-handle',
          bio: '',
          isPublic: true,
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository(initialUser: seededUser);
        authRepo.seedUser(seededUser);
        final bookRepo = FakeBookRepository(cacheService: cache);
        bookRepo.seedBooks([
          Book(
            bookId: 'b-prag',
            userId: 'u-settings',
            title: 'The Pragmatic Programmer',
            author: 'David Thomas',
            isbn: '9780135957059',
            totalPages: 352,
            currentPage: 352,
            coverUrl: '',
            shelfStatus: ShelfStatus.completed,
            genre: 'Software Engineering',
            rating: 5.0,
            createdAt: DateTime.utc(2026, 2, 1),
            completedAt: DateTime.utc(2026, 3, 1),
          ),
        ]);
        final shelfRepo = FakeShelfRepository();
        final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);
        await reviewRepo.saveReview(
          Review(
            reviewId: 'r-prag',
            bookId: 'b-prag',
            userId: 'u-settings',
            starRating: 5,
            reviewText: 'Essential software craft guide.',
            quotes: const ['Care about your craft.'],
            createdAt: DateTime.utc(2026, 3, 2),
            updatedAt: DateTime.utc(2026, 3, 2),
          ),
        );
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
              initialSessionUserProvider.overrideWithValue(seededUser),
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

        // Navigate via sidebar Settings item
        await tester.tap(find.byKey(const ValueKey('sidebar_nav_settings')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings_page_title')),
          findsOneWidget,
        );

        // Reject invalid short/space handle cleanly with clear error banner
        await tester.enterText(
          find.byKey(const ValueKey('profile_username_input')),
          'bad handle!',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_profile_btn')),
        );
        expect(
          find.byKey(const ValueKey('settings_status_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('hyphens, or underscores'), findsOneWidget);

        // Enter @Upper_Case_Handle (strips leading @ and lowercases!) + goal 48 + Dark theme
        await tester.enterText(
          find.byKey(const ValueKey('profile_name_input')),
          'Mohamed Pro',
        );
        await tester.enterText(
          find.byKey(const ValueKey('profile_username_input')),
          '@Mohamed_Reads',
        );
        await tester.enterText(
          find.byKey(const ValueKey('profile_bio_input')),
          'Building software and reading thoughtfully.',
        );
        await tester.enterText(
          find.byKey(const ValueKey('profile_goal_input')),
          '48',
        );
        await _scrollAndTap(tester, find.text('Dark'));
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_profile_btn')),
        );

        expect(find.text('Profile & reading goal updated.'), findsOneWidget);
        expect(authRepo.currentUser?.username, equals('mohamed_reads'));
        expect(authRepo.currentUser?.displayName, equals('Mohamed Pro'));
        expect(authRepo.currentUser?.annualReadingGoal, equals(48));
        expect(find.text('@mohamed_reads'), findsWidgets);

        // Open /u/mohamed_reads via Public Profile button and verify live sync!
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('profile_view_public_btn')),
        );
        expect(find.text('Mohamed Pro'), findsWidgets);
        expect(
          find.text('Building software and reading thoughtfully.'),
          findsOneWidget,
        );
        expect(find.text('The Pragmatic Programmer'), findsWidgets);
        expect(find.textContaining('Care about your craft.'), findsOneWidget);
      },
    );

    testWidgets(
      'Silent background auto-sync flushes queued offline changes automatically on app resume with ZERO offline UI',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final seededUser = UserProfile(
          userId: 'u-sync',
          email: 'sync@booknest.app',
          displayName: 'Auto Syncer',
          annualReadingGoal: 24,
          avatarUrl: '',
          themeMode: 'light',
          username: 'auto-syncer',
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository(initialUser: seededUser);
        authRepo.seedUser(seededUser);
        final bookRepo = FakeBookRepository(
          cacheService: cache,
          simulateOffline: true,
        );
        final shelfRepo = FakeShelfRepository();
        final reviewRepo = FakeReviewRepository(bookRepository: bookRepo);

        addTearDown(() async {
          await authRepo.dispose();
          await bookRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              initialSessionUserProvider.overrideWithValue(seededUser),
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

        // Add book while offline
        await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('book_title_input')),
          'Silent Sync Book',
        );
        await tester.enterText(
          find.byKey(const ValueKey('book_author_input')),
          'Ada Lovelace',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );

        expect(bookRepo.pendingSyncCount, equals(1));
        expect(bookRepo.remoteBooksSnapshot, isEmpty);

        // Verify ZERO offline pills/badges anywhere on Dashboard or Library or Settings
        expect(find.byKey(const ValueKey('sync_status_pill')), findsNothing);
        expect(find.textContaining('Offline'), findsNothing);
        expect(find.textContaining('pending'), findsNothing);
        expect(find.text('Sync Now'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('nav_profile')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('sync_status_pill')), findsNothing);
        expect(find.textContaining('Offline'), findsNothing);
        expect(find.text('Sync Now'), findsNothing);

        // Connectivity returns -> simulate AppLifecycleState.resumed -> syncs automatically!
        bookRepo.simulateOffline = false;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(bookRepo.pendingSyncCount, equals(0));
        expect(bookRepo.remoteBooksSnapshot.length, equals(1));
        expect(
          bookRepo.remoteBooksSnapshot.single.title,
          equals('Silent Sync Book'),
        );
      },
    );

    testWidgets(
      'Private and missing public profiles render dignified MAL empty/private states',
      (tester) async {
        final privateUser = UserProfile(
          userId: 'u-priv',
          email: 'priv@booknest.app',
          displayName: 'Private Reader',
          annualReadingGoal: 12,
          avatarUrl: '',
          themeMode: 'light',
          username: 'private-reader',
          bio: 'Hidden',
          isPublic: false,
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository();
        authRepo.seedUser(privateUser);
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

        final container = ProviderContainer(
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
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const BookNestApp(autoInitializeSession: false),
          ),
        );
        await tester.pumpAndSettle();

        container.read(appRouterProvider).go('/u/private-reader');
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            'No public reader profile was found for @private-reader',
          ),
          findsOneWidget,
        );

        container.read(appRouterProvider).go('/u/does-not-exist');
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            'No public reader profile was found for @does-not-exist',
          ),
          findsOneWidget,
        );
      },
    );

    test(
      'ProfileViewModel.normalizeHandle and isValidHandle sanitize @ handles reliably',
      () {
        expect(
          ProfileViewModel.normalizeHandle('  @My_Handle-99  '),
          equals('my_handle-99'),
        );
        expect(ProfileViewModel.isValidHandle('@reader_01'), isTrue);
        expect(ProfileViewModel.isValidHandle(''), isTrue);
        expect(ProfileViewModel.isValidHandle('ab'), isFalse);
        expect(ProfileViewModel.isValidHandle('bad handle!'), isFalse);
        expect(
          ProfileViewModel.isValidHandle('_starts_with_underscore'),
          isFalse,
        );
      },
    );

    testWidgets(
      'Compact web header (<960px) toggles between /dashboard and /settings cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final user = UserProfile(
          userId: 'u-compact',
          email: 'compact@booknest.app',
          displayName: 'Compact Reader',
          annualReadingGoal: 20,
          avatarUrl: '',
          themeMode: 'light',
          username: 'compact-reader',
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository(initialUser: user);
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
              dashboardOnlyModeProvider.overrideWithValue(true),
              initialSessionUserProvider.overrideWithValue(user),
              localCacheServiceProvider.overrideWithValue(cache),
              localBackupFileServiceProvider.overrideWithValue(
                const _InMemoryBackupFileService(),
              ),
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
          find.byKey(const ValueKey('compact_settings_btn')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('compact_settings_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings_page_title')),
          findsOneWidget,
        );

        // Reject out-of-range annual reading goals (0 and 1001).
        await tester.enterText(
          find.byKey(const ValueKey('profile_goal_input')),
          '0',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_profile_btn')),
        );
        expect(find.textContaining('between 1 and 1000'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('profile_goal_input')),
          '1001',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_profile_btn')),
        );
        expect(find.textContaining('between 1 and 1000'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('compact_settings_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('kpi_annual_goal')), findsOneWidget);
      },
    );

    testWidgets(
      'Settings Export & Import Backup restores cleared library catalog cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final user = UserProfile(
          userId: 'u-backup',
          email: 'backup@booknest.app',
          displayName: 'Backup Reader',
          annualReadingGoal: 18,
          avatarUrl: '',
          themeMode: 'light',
          username: 'backup-reader',
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        await cache.saveProfile(user);
        final seedBook = Book(
          bookId: 'b-bak-1',
          userId: 'u-backup',
          title: 'Structure and Interpretation of Computer Programs',
          author: 'Harold Abelson',
          isbn: '9780262510875',
          totalPages: 657,
          currentPage: 120,
          coverUrl: '',
          shelfStatus: ShelfStatus.currentlyReading,
          genre: 'Computer Science',
          createdAt: DateTime.utc(2026, 1, 5),
        );
        await cache.upsertBook(seedBook);
        final exportedJson = await cache.exportUserBackup('u-backup');

        await cache.clearUserCache('u-backup');
        expect(await cache.getBooks('u-backup'), isEmpty);

        final authRepo = FakeAuthRepository(initialUser: user);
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
              dashboardOnlyModeProvider.overrideWithValue(true),
              initialSessionUserProvider.overrideWithValue(user),
              localCacheServiceProvider.overrideWithValue(cache),
              localBackupFileServiceProvider.overrideWithValue(
                const _InMemoryBackupFileService(),
              ),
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

        await tester.tap(find.byKey(const ValueKey('compact_settings_btn')));
        await tester.pumpAndSettle();
        final exportBtn = find.byKey(const ValueKey('export_backup_btn'));
        await tester.scrollUntilVisible(
          exportBtn,
          250,
          scrollable: find
              .ancestor(of: exportBtn, matching: find.byType(Scrollable))
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(exportBtn);
        await tester.pumpAndSettle();
        expect(find.text('Export BookNest Backup'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        expect(exportedJson['books'], hasLength(1));
        final restoredCount = await cache.importUserBackup(
          'u-backup',
          exportedJson,
        );
        expect(restoredCount, equals(1));
        expect(
          (await cache.getBooks('u-backup')).single.title,
          contains('Structure'),
        );
      },
    );

    testWidgets(
      'Login rejects invalid password & credentials cleanly and reveals error banner',
      (tester) async {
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

        await tester.enterText(
          find.byKey(const ValueKey('login_email_input')),
          'wrong@booknest.app',
        );
        await tester.enterText(
          find.byKey(const ValueKey('login_password_input')),
          '123',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('login_submit_btn')),
        );
        expect(
          find.byKey(const ValueKey('login_error_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('at least 6 characters'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey('login_password_input')),
          'wrongpass123',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('login_submit_btn')),
        );
        expect(
          find.byKey(const ValueKey('login_error_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Invalid email or password'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Book edit lifecycle updates Library & remote repository title live',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final user = UserProfile(
          userId: 'u-crud',
          email: 'crud@booknest.app',
          displayName: 'CRUD Reader',
          annualReadingGoal: 24,
          avatarUrl: '',
          themeMode: 'light',
          username: 'crud-reader',
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final cache = InMemoryLocalCacheService();
        final authRepo = FakeAuthRepository(initialUser: user);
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
              initialSessionUserProvider.overrideWithValue(user),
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

        await tester.tap(find.byKey(const ValueKey('quick_add_book_fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('book_title_input')),
          'Draft Title',
        );
        await tester.enterText(
          find.byKey(const ValueKey('book_author_input')),
          'Original Author',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );
        expect(find.text('Draft Title'), findsWidgets);

        final createdBook = bookRepo.remoteBooksSnapshot.single;
        await tester.tap(find.byKey(const ValueKey('nav_library')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('book_card_${createdBook.bookId}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('edit_book_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('book_title_input')),
          'Revised Edition Title',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('save_book_btn')),
        );
        expect(find.text('Revised Edition Title'), findsWidgets);
        expect(
          bookRepo.remoteBooksSnapshot.single.title,
          equals('Revised Edition Title'),
        );
      },
    );
  });
}
