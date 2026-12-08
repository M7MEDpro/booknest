import 'package:booknest/data/repositories/review_repository.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Supabase PostgreSQL + Hive implementation of [ReviewRepository].
class SupabaseReviewRepository implements ReviewRepository {
  /// Creates a [SupabaseReviewRepository].
  SupabaseReviewRepository({
    required this._client,
    required this._cacheService,
    bool Function()? isFullyOfflineMode,
    Uuid? uuid,
  }) : _isFullyOfflineMode = isFullyOfflineMode ?? (() => false),
       _uuid = uuid ?? const Uuid();

  final SupabaseClient _client;
  final LocalCacheService _cacheService;
  final bool Function() _isFullyOfflineMode;
  final Uuid _uuid;

  Future<String?> _effectiveUserId() async {
    return _client.auth.currentUser?.id ??
        await _cacheService.getActiveUserId();
  }

  @override
  Future<Review?> fetchReviewForBook(String bookId) async {
    if (_isFullyOfflineMode()) {
      final uid = await _effectiveUserId();
      if (uid == null) {
        return null;
      }
      final cached = await _cacheService.getReviews(uid);
      for (final review in cached) {
        if (review.bookId == bookId) {
          return review;
        }
      }
      return null;
    }
    try {
      final row = await _client
          .from('reviews')
          .select()
          .eq('book_id', bookId)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      final review = Review.fromJson(row);
      await _cacheService.upsertReview(review);
      return review;
    } catch (_) {
      final uid = await _effectiveUserId();
      if (uid == null) {
        return null;
      }
      final cached = await _cacheService.getReviews(uid);
      for (final review in cached) {
        if (review.bookId == bookId) {
          return review;
        }
      }
      return null;
    }
  }

  @override
  Future<List<Review>> fetchAllUserReviews(String userId) async {
    if (_isFullyOfflineMode()) {
      return _cacheService.getReviews(userId);
    }
    try {
      final rows = await _client
          .from('reviews')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      final reviews = rows.map(Review.fromJson).toList();
      await _cacheService.replaceReviews(userId, reviews);
      return reviews;
    } catch (_) {
      return _cacheService.getReviews(userId);
    }
  }

  @override
  Future<Review> saveReview(Review review) async {
    final normalized = review.reviewId.isEmpty
        ? review.copyWith(reviewId: _uuid.v4())
        : review;
    await _cacheService.upsertReview(normalized);
    if (_isFullyOfflineMode()) {
      final uid = await _effectiveUserId();
      if (uid != null) {
        final books = await _cacheService.getBooks(uid);
        for (final book in books) {
          if (book.bookId == normalized.bookId) {
            await _cacheService.upsertBook(
              book.copyWith(rating: normalized.starRating.toDouble()),
            );
            break;
          }
        }
      }
      return normalized;
    }

    try {
      final row = await _client
          .from('reviews')
          .upsert(normalized.toJson(), onConflict: 'book_id')
          .select()
          .single();

      await _client
          .from('books')
          .update({'rating': normalized.starRating.toDouble()})
          .eq('id', normalized.bookId)
          .eq('user_id', normalized.userId);

      final saved = Review.fromJson(row);
      await _cacheService.upsertReview(saved);
      return saved;
    } catch (_) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: _uuid.v4(),
          userId: normalized.userId,
          entityType: SyncEntityType.review,
          operation: 'upsert',
          payload: normalized.toJson(),
          createdAt: DateTime.now().toUtc(),
        ),
      );
      return normalized;
    }
  }

  @override
  Future<void> deleteReview(String bookId) async {
    final uid = await _effectiveUserId();
    await _cacheService.deleteReviewByBook(bookId);
    if (_isFullyOfflineMode()) {
      if (uid != null) {
        final books = await _cacheService.getBooks(uid);
        for (final book in books) {
          if (book.bookId == bookId) {
            await _cacheService.upsertBook(book.copyWith(rating: 0.0));
            break;
          }
        }
      }
      return;
    }
    try {
      await _client.from('reviews').delete().eq('book_id', bookId);
      if (uid != null) {
        await _client
            .from('books')
            .update({'rating': 0.0})
            .eq('id', bookId)
            .eq('user_id', uid);
      }
    } catch (_) {
      if (uid != null) {
        await _cacheService.enqueueSyncOperation(
          PendingSyncOperation(
            id: _uuid.v4(),
            userId: uid,
            entityType: SyncEntityType.review,
            operation: 'delete',
            payload: {'book_id': bookId},
            createdAt: DateTime.now().toUtc(),
          ),
        );
      }
    }
  }
}
