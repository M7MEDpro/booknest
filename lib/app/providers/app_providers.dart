import 'package:booknest/data/repositories/auth_repository.dart';
import 'package:booknest/data/repositories/book_repository.dart';
import 'package:booknest/data/repositories/review_repository.dart';
import 'package:booknest/data/repositories/shelf_repository.dart';
import 'package:booknest/data/repositories/supabase_auth_repository.dart';
import 'package:booknest/data/repositories/supabase_book_repository.dart';
import 'package:booknest/data/repositories/supabase_review_repository.dart';
import 'package:booknest/data/repositories/supabase_shelf_repository.dart';
import 'package:booknest/data/services/external_metadata_service.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/data/services/realtime_sync_service.dart';
import 'package:booknest/data/services/storage_service.dart';
import 'package:booknest/domain/use_cases/compute_reading_analytics_use_case.dart';
import 'package:booknest/domain/use_cases/filter_and_sort_catalog_use_case.dart';
import 'package:booknest/domain/use_cases/log_reading_progress_use_case.dart';
import 'package:booknest/ui/features/analytics/view_models/analytics_view_model.dart';
import 'package:booknest/ui/features/auth/view_models/auth_view_model.dart';
import 'package:booknest/ui/features/book_details/view_models/book_details_view_model.dart';
import 'package:booknest/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:booknest/ui/features/library/view_models/library_view_model.dart';
import 'package:booknest/ui/features/profile/view_models/profile_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

/// Provides the [LocalCacheService] backed by Hive across mobile, desktop, and web.
final localCacheServiceProvider = Provider<LocalCacheService>((ref) {
  final hiveCache = HiveLocalCacheService();
  ref.onDispose(hiveCache.close);
  return hiveCache;
});

/// Provides the active [SupabaseClient] instance.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// Provides the OpenLibrary & Google Books [ExternalMetadataService].
final externalMetadataServiceProvider = Provider<ExternalMetadataService>((
  ref,
) {
  return ExternalMetadataService();
});

/// Provides the Supabase [StorageService] for cover art and avatars.
final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService(ref.watch(supabaseClientProvider));
});

/// Provides the [RealtimeSyncService] for multi-device WebSocket sync.
final realtimeSyncServiceProvider = Provider<RealtimeSyncService?>((ref) {
  final service = RealtimeSyncService(ref.watch(supabaseClientProvider));
  ref.onDispose(service.dispose);
  return service;
});

/// Provides the [AuthRepository] implementation.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repo = SupabaseAuthRepository(
    client: ref.watch(supabaseClientProvider),
    cacheService: ref.watch(localCacheServiceProvider),
    storageService: ref.watch(storageServiceProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
});

/// Provides the [BookRepository] implementation.
final bookRepositoryProvider = Provider<BookRepository>((ref) {
  return SupabaseBookRepository(
    client: ref.watch(supabaseClientProvider),
    cacheService: ref.watch(localCacheServiceProvider),
    metadataService: ref.watch(externalMetadataServiceProvider),
    storageService: ref.watch(storageServiceProvider),
    realtimeSyncService: ref.watch(realtimeSyncServiceProvider),
  );
});

/// Provides the [ShelfRepository] implementation.
final shelfRepositoryProvider = Provider<ShelfRepository>((ref) {
  return SupabaseShelfRepository(
    client: ref.watch(supabaseClientProvider),
    cacheService: ref.watch(localCacheServiceProvider),
  );
});

/// Provides the [ReviewRepository] implementation.
final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return SupabaseReviewRepository(
    client: ref.watch(supabaseClientProvider),
    cacheService: ref.watch(localCacheServiceProvider),
  );
});

/// Provides the 18-node CFG [LogReadingProgressUseCase].
final logReadingProgressUseCaseProvider = Provider<LogReadingProgressUseCase>((
  ref,
) {
  return LogReadingProgressUseCase(
    authRepository: ref.watch(authRepositoryProvider),
    bookRepository: ref.watch(bookRepositoryProvider),
  );
});

/// Provides the [ComputeReadingAnalyticsUseCase].
final computeReadingAnalyticsUseCaseProvider =
    Provider<ComputeReadingAnalyticsUseCase>((ref) {
      return const ComputeReadingAnalyticsUseCase();
    });

/// Provides the [FilterAndSortCatalogUseCase].
final filterAndSortCatalogUseCaseProvider =
    Provider<FilterAndSortCatalogUseCase>((ref) {
      return const FilterAndSortCatalogUseCase();
    });

/// Provides the [AuthViewModel] managing reader authentication state.
final authViewModelProvider = NotifierProvider<AuthViewModel, AuthState>(
  AuthViewModel.new,
);

/// Provides the [DashboardViewModel] powering the Executive Reading Dashboard.
final dashboardViewModelProvider =
    NotifierProvider<DashboardViewModel, DashboardState>(
      DashboardViewModel.new,
    );

/// Provides the [LibraryViewModel] powering catalog browsing and shelf CRUD.
final libraryViewModelProvider =
    NotifierProvider<LibraryViewModel, LibraryState>(LibraryViewModel.new);

/// Provides the [BookDetailsViewModel] powering single-book inspection & logs.
final bookDetailsViewModelProvider =
    NotifierProvider<BookDetailsViewModel, BookDetailsState>(
      BookDetailsViewModel.new,
    );

/// Provides the [AnalyticsViewModel] powering reading charts and calendar logs.
final analyticsViewModelProvider =
    NotifierProvider<AnalyticsViewModel, AnalyticsState>(
      AnalyticsViewModel.new,
    );

/// Provides the [ProfileViewModel] powering profile preferences and sync.
final profileViewModelProvider =
    NotifierProvider<ProfileViewModel, ProfileState>(ProfileViewModel.new);

/// Controls whether the app launches in dashboard-only deployment mode.
///
/// Overridden to `true` in `main_dashboard_web.dart` for the standalone web
/// dashboard deployment.
final dashboardOnlyModeProvider = Provider<bool>((ref) => false);
