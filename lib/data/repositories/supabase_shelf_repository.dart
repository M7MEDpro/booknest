import 'package:booknest/data/repositories/shelf_repository.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Supabase PostgreSQL + Hive implementation of [ShelfRepository].
class SupabaseShelfRepository implements ShelfRepository {
  /// Creates a [SupabaseShelfRepository].
  SupabaseShelfRepository({
    required this._client,
    required this._cacheService,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final SupabaseClient _client;
  final LocalCacheService _cacheService;
  final Uuid _uuid;

  @override
  Future<List<Shelf>> fetchUserShelves(String userId) async {
    try {
      final shelfRows = await _client
          .from('shelves')
          .select()
          .eq('user_id', userId)
          .order('sort_order', ascending: true);

      final linkRows = await _client
          .from('book_shelves')
          .select('book_id, shelf_id')
          .eq('user_id', userId);

      final bookRows = await _client
          .from('books')
          .select('id, shelf_status')
          .eq('user_id', userId);

      final linksByShelf = <String, List<String>>{};
      for (final row in linkRows) {
        final shelfId = row['shelf_id'] as String;
        final bookId = row['book_id'] as String;
        linksByShelf.putIfAbsent(shelfId, () => []).add(bookId);
      }

      final statusCounts = <String, int>{};
      for (final row in bookRows) {
        final status = row['shelf_status'] as String?;
        if (status != null) {
          statusCounts[status] = (statusCounts[status] ?? 0) + 1;
        }
      }

      final shelves = shelfRows.map((row) {
        final base = Shelf.fromJson(row);
        if (base.isDefault && base.systemStatus != null) {
          return base.copyWith(
            bookCount: statusCounts[base.systemStatus!.dbValue] ?? 0,
          );
        }
        final ids = linksByShelf[base.shelfId] ?? const <String>[];
        return base.copyWith(bookIds: ids, bookCount: ids.length);
      }).toList();

      await _cacheService.replaceShelves(userId, shelves);
      return shelves;
    } catch (_) {
      final cachedShelves = await _cacheService.getShelves(userId);
      final cachedBooks = await _cacheService.getBooks(userId);
      return Shelf.recalculateCounts(cachedShelves, cachedBooks);
    }
  }

  @override
  Future<Shelf> createShelf({
    required String userId,
    required String shelfName,
  }) async {
    final trimmed = shelfName.trim();
    final shelf = Shelf(
      shelfId: _uuid.v4(),
      userId: userId,
      shelfName: trimmed,
      isDefault: false,
      sortOrder: 100,
      bookCount: 0,
    );
    await _cacheService.upsertShelf(shelf);

    try {
      final row = await _client
          .from('shelves')
          .insert(shelf.toJson())
          .select()
          .single();
      final saved = Shelf.fromJson(row);
      await _cacheService.upsertShelf(saved);
      return saved;
    } catch (_) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: _uuid.v4(),
          userId: userId,
          entityType: SyncEntityType.shelf,
          operation: 'insert',
          payload: shelf.toJson(),
          createdAt: DateTime.now().toUtc(),
        ),
      );
      return shelf;
    }
  }

  @override
  Future<Shelf> renameShelf({
    required String shelfId,
    required String newName,
  }) async {
    final trimmed = newName.trim();
    final uid = _client.auth.currentUser?.id;
    Shelf? cachedMatch;
    if (uid != null) {
      final cached = await _cacheService.getShelves(uid);
      for (final item in cached) {
        if (item.shelfId == shelfId) {
          cachedMatch = item.copyWith(shelfName: trimmed);
          await _cacheService.upsertShelf(cachedMatch);
          break;
        }
      }
    }

    try {
      final row = await _client
          .from('shelves')
          .update({'shelf_name': trimmed})
          .eq('id', shelfId)
          .select()
          .single();
      final updated = Shelf.fromJson(row);
      await _cacheService.upsertShelf(updated);
      return updated;
    } catch (_) {
      if (uid != null) {
        final fallback =
            cachedMatch ??
            Shelf(
              shelfId: shelfId,
              userId: uid,
              shelfName: trimmed,
              isDefault: false,
              bookCount: 0,
            );
        await _cacheService.upsertShelf(fallback);
        await _cacheService.enqueueSyncOperation(
          PendingSyncOperation(
            id: _uuid.v4(),
            userId: uid,
            entityType: SyncEntityType.shelf,
            operation: 'update',
            payload: fallback.toJson(),
            createdAt: DateTime.now().toUtc(),
          ),
        );
        return fallback;
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteShelf(String shelfId) async {
    final uid = _client.auth.currentUser?.id;
    await _cacheService.deleteShelf(shelfId);
    try {
      await _client
          .from('shelves')
          .delete()
          .eq('id', shelfId)
          .eq('is_default', false);
    } catch (_) {
      if (uid != null) {
        await _cacheService.enqueueSyncOperation(
          PendingSyncOperation(
            id: _uuid.v4(),
            userId: uid,
            entityType: SyncEntityType.shelf,
            operation: 'delete',
            payload: {'id': shelfId},
            createdAt: DateTime.now().toUtc(),
          ),
        );
      }
    }
  }

  @override
  Future<void> addBookToShelf({
    required String userId,
    required String bookId,
    required String shelfId,
  }) async {
    final payload = {
      'user_id': userId,
      'book_id': bookId,
      'shelf_id': shelfId,
    };
    try {
      await _client.from('book_shelves').upsert(payload);
    } catch (_) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: _uuid.v4(),
          userId: userId,
          entityType: SyncEntityType.bookShelf,
          operation: 'assign',
          payload: payload,
          createdAt: DateTime.now().toUtc(),
        ),
      );
    }
  }

  @override
  Future<void> removeBookFromShelf({
    required String bookId,
    required String shelfId,
  }) async {
    final uid = _client.auth.currentUser?.id;
    try {
      await _client
          .from('book_shelves')
          .delete()
          .eq('book_id', bookId)
          .eq('shelf_id', shelfId);
    } catch (_) {
      if (uid != null) {
        await _cacheService.enqueueSyncOperation(
          PendingSyncOperation(
            id: _uuid.v4(),
            userId: uid,
            entityType: SyncEntityType.bookShelf,
            operation: 'unassign',
            payload: {'book_id': bookId, 'shelf_id': shelfId},
            createdAt: DateTime.now().toUtc(),
          ),
        );
      }
    }
  }
}
