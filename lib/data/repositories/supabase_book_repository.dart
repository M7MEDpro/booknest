import 'dart:async';
import 'dart:typed_data';

import 'package:booknest/data/repositories/book_repository.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/data/services/external_metadata_service.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/data/services/realtime_sync_service.dart';
import 'package:booknest/data/services/storage_service.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Supabase PostgreSQL + Hive offline-first implementation of [BookRepository].
class SupabaseBookRepository implements BookRepository {
  /// Creates a [SupabaseBookRepository].
  SupabaseBookRepository({
    required this._client,
    required this._cacheService,
    required this._metadataService,
    required this._storageService,
    this._realtimeSyncService,
    bool Function()? isFullyOfflineMode,
    Uuid? uuid,
  }) : _isFullyOfflineMode = isFullyOfflineMode ?? (() => false),
       _uuid = uuid ?? const Uuid();

  final SupabaseClient _client;
  final LocalCacheService _cacheService;
  final ExternalMetadataService _metadataService;
  final StorageService _storageService;
  final RealtimeSyncService? _realtimeSyncService;
  final bool Function() _isFullyOfflineMode;
  final Uuid _uuid;

  Future<String?> _effectiveUserId() async {
    return _client.auth.currentUser?.id ??
        await _cacheService.getActiveUserId();
  }

  int _pendingSyncCount = 0;
  bool _isOffline = false;

  @override
  int get pendingSyncCount => _pendingSyncCount;

  @override
  bool get isOffline => _isOffline;

  @override
  Stream<void> get changes =>
      _realtimeSyncService?.changes ?? const Stream<void>.empty();

  @override
  Future<List<Book>> fetchUserBooks(String userId) async {
    await _refreshPendingCount(userId);
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      return _cacheService.getBooks(userId);
    }
    try {
      final rows = await _client
          .from('books')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final shelfLinks = await _client
          .from('book_shelves')
          .select('book_id, shelf_id')
          .eq('user_id', userId);

      final mapLinks = <String, List<String>>{};
      for (final link in shelfLinks) {
        final bookId = link['book_id'] as String;
        final shelfId = link['shelf_id'] as String;
        mapLinks.putIfAbsent(bookId, () => []).add(shelfId);
      }

      final remoteBooks = rows.map((row) {
        final book = Book.fromJson(row);
        return book.copyWith(customShelfIds: mapLinks[book.bookId] ?? const []);
      }).toList();

      // Preserve pending local mutations if offline queue still has items.
      final pending = await _cacheService.getPendingSyncOperations(userId);
      if (pending.isEmpty) {
        await _cacheService.replaceBooks(userId, remoteBooks);
        _isOffline = false;
        return remoteBooks;
      }

      await syncPendingChanges(userId);
      final refreshed = await _cacheService.getBooks(userId);
      _isOffline = false;
      return refreshed;
    } catch (_) {
      _isOffline = true;
      return _cacheService.getBooks(userId);
    }
  }

  @override
  Future<Book> insertBook(Book book) async {
    final normalizedBook = book.bookId.isEmpty
        ? book.copyWith(bookId: _uuid.v4())
        : book;
    await _cacheService.upsertBook(normalizedBook);
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      return normalizedBook;
    }

    try {
      final payload = normalizedBook.toJson();
      final row = await _client.from('books').insert(payload).select().single();
      for (final shelfId in normalizedBook.customShelfIds) {
        await _client.from('book_shelves').upsert({
          'book_id': normalizedBook.bookId,
          'shelf_id': shelfId,
          'user_id': normalizedBook.userId,
        });
      }
      final saved = Book.fromJson(
        row,
      ).copyWith(customShelfIds: normalizedBook.customShelfIds);
      await _cacheService.upsertBook(saved);
      _isOffline = false;
      return saved;
    } catch (_) {
      _isOffline = true;
      await _enqueue(
        userId: normalizedBook.userId,
        entityType: SyncEntityType.book,
        operation: 'insert',
        payload: normalizedBook.toJson(includeCustomShelves: true),
      );
      return normalizedBook;
    }
  }

  @override
  Future<Book> updateBook(Book book) async {
    await _cacheService.upsertBook(book);
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      return book;
    }
    try {
      final row = await _client
          .from('books')
          .update({
            'title': book.title,
            'author': book.author,
            'isbn': book.isbn,
            'total_pages': book.totalPages,
            'current_page': book.currentPage,
            'cover_url': book.coverUrl,
            'shelf_status': book.shelfStatus.dbValue,
            'genre': book.genre,
            'publication_year': book.publicationYear,
            'publisher': book.publisher,
            'description': book.description,
            'rating': book.rating,
            'completed_at': book.completedAt?.toUtc().toIso8601String(),
            'last_read_at': book.lastReadAt?.toUtc().toIso8601String(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', book.bookId)
          .eq('user_id', book.userId)
          .select()
          .single();

      await _client
          .from('book_shelves')
          .delete()
          .eq('book_id', book.bookId)
          .eq('user_id', book.userId);
      for (final shelfId in book.customShelfIds) {
        await _client.from('book_shelves').insert({
          'book_id': book.bookId,
          'shelf_id': shelfId,
          'user_id': book.userId,
        });
      }

      final saved = Book.fromJson(
        row,
      ).copyWith(customShelfIds: book.customShelfIds);
      await _cacheService.upsertBook(saved);
      _isOffline = false;
      return saved;
    } catch (_) {
      _isOffline = true;
      await _enqueue(
        userId: book.userId,
        entityType: SyncEntityType.book,
        operation: 'update',
        payload: book.toJson(includeCustomShelves: true),
      );
      return book;
    }
  }

  @override
  Future<void> deleteBook(String bookId) async {
    final uid = await _effectiveUserId();
    await _cacheService.deleteBook(bookId);
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      return;
    }
    try {
      await _client.from('books').delete().eq('id', bookId);
      _isOffline = false;
    } catch (_) {
      _isOffline = true;
      if (uid != null) {
        await _enqueue(
          userId: uid,
          entityType: SyncEntityType.book,
          operation: 'delete',
          payload: {'id': bookId},
        );
      }
    }
  }

  @override
  Future<BookProgressSaveResult> updateProgress({
    required Book book,
    required int newPage,
    required int durationMinutes,
    String notes = '',
  }) async {
    final now = DateTime.now().toUtc();
    final localBook = book.withUpdatedProgress(newPage, at: now);
    final localSession = ReadingSession(
      sessionId: _uuid.v4(),
      bookId: book.bookId,
      userId: book.userId,
      sessionDate: now,
      startPage: book.currentPage,
      endPage: newPage,
      durationMinutes: durationMinutes,
      notes: notes,
    );

    if (_isFullyOfflineMode()) {
      _isOffline = true;
      await _cacheService.upsertBook(localBook);
      await _cacheService.upsertSession(localSession);
      return BookProgressSaveResult(book: localBook, session: localSession);
    }

    try {
      final response = await _client.rpc<Map<String, dynamic>>(
        'log_reading_progress',
        params: {
          'p_book_id': book.bookId,
          'p_new_page': newPage,
          'p_duration_minutes': durationMinutes,
          'p_notes': notes,
        },
      );
      final remoteBook = Book.fromJson(
        response,
      ).copyWith(customShelfIds: book.customShelfIds);

      final latestSessions = await _client
          .from('reading_sessions')
          .select()
          .eq('book_id', book.bookId)
          .order('session_date', ascending: false)
          .limit(1);

      final persistedSession = latestSessions.isNotEmpty
          ? ReadingSession.fromJson(latestSessions.first)
          : localSession;

      await _cacheService.upsertBook(remoteBook);
      await _cacheService.upsertSession(persistedSession);
      _isOffline = false;

      return BookProgressSaveResult(
        book: remoteBook,
        session: persistedSession,
      );
    } on PostgrestException catch (error) {
      throw SyncException(error.message, queuedOffline: false);
    } catch (error) {
      // Network/offline failure: persist locally and queue for replay.
      _isOffline = true;
      await _cacheService.upsertBook(localBook);
      await _cacheService.upsertSession(localSession);
      await _enqueue(
        userId: book.userId,
        entityType: SyncEntityType.book,
        operation: 'progress',
        payload: {
          'p_book_id': book.bookId,
          'p_new_page': newPage,
          'p_duration_minutes': durationMinutes,
          'p_notes': notes,
        },
      );
      throw SyncException(
        'Saved offline and queued for cloud sync: $error',
        queuedOffline: true,
      );
    }
  }

  @override
  Future<List<ReadingSession>> fetchSessionsForBook(String bookId) async {
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      final uid = await _effectiveUserId();
      if (uid == null) {
        return const [];
      }
      final cached = await _cacheService.getSessions(uid);
      return cached.where((s) => s.bookId == bookId).toList()
        ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    }
    try {
      final rows = await _client
          .from('reading_sessions')
          .select()
          .eq('book_id', bookId)
          .order('session_date', ascending: false);
      final sessions = rows.map(ReadingSession.fromJson).toList();
      for (final session in sessions) {
        await _cacheService.upsertSession(session);
      }
      _isOffline = false;
      return sessions;
    } catch (_) {
      final uid = await _effectiveUserId();
      if (uid == null) {
        return const [];
      }
      final cached = await _cacheService.getSessions(uid);
      return cached.where((s) => s.bookId == bookId).toList()
        ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    }
  }

  @override
  Future<List<ReadingSession>> fetchAllUserSessions(String userId) async {
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      final cached = await _cacheService.getSessions(userId);
      return cached..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    }
    try {
      final rows = await _client
          .from('reading_sessions')
          .select()
          .eq('user_id', userId)
          .order('session_date', ascending: false);
      final sessions = rows.map(ReadingSession.fromJson).toList();
      await _cacheService.replaceSessions(userId, sessions);
      _isOffline = false;
      return sessions;
    } catch (_) {
      _isOffline = true;
      final cached = await _cacheService.getSessions(userId);
      return cached..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    }
  }

  @override
  Future<BookMetadata> lookupByIsbn(String isbn) {
    return _metadataService.searchByISBN(isbn);
  }

  @override
  Future<String> uploadCoverImage({
    required String userId,
    required String bookId,
    required Uint8List bytes,
    required String fileExtension,
  }) {
    return _storageService.uploadBookCover(
      userId: userId,
      bookId: bookId,
      bytes: bytes,
      fileExtension: fileExtension,
    );
  }

  @override
  Future<int> syncPendingChanges(String userId) async {
    if (_isFullyOfflineMode()) {
      _isOffline = true;
      await _refreshPendingCount(userId);
      return 0;
    }
    final ops = await _cacheService.getPendingSyncOperations(userId);
    var synced = 0;
    for (final op in ops) {
      try {
        await _replayOperation(op);
        await _cacheService.removePendingSyncOperation(op.id);
        synced += 1;
      } catch (_) {
        _isOffline = true;
        break;
      }
    }
    await _refreshPendingCount(userId);
    if (_pendingSyncCount == 0) {
      _isOffline = false;
    }
    return synced;
  }

  Future<void> _replayOperation(PendingSyncOperation op) async {
    switch (op.entityType) {
      case SyncEntityType.book:
        if (op.operation == 'insert' || op.operation == 'update') {
          final book = Book.fromJson(op.payload);
          await _client.from('books').upsert(book.toJson());
          await _client
              .from('book_shelves')
              .delete()
              .eq('book_id', book.bookId)
              .eq('user_id', book.userId);
          for (final shelfId in book.customShelfIds) {
            await _client.from('book_shelves').upsert({
              'book_id': book.bookId,
              'shelf_id': shelfId,
              'user_id': book.userId,
            });
          }
        } else if (op.operation == 'delete') {
          await _client
              .from('books')
              .delete()
              .eq('id', op.payload['id'] as String);
        } else if (op.operation == 'progress') {
          await _client.rpc<Map<String, dynamic>>(
            'log_reading_progress',
            params: {
              'p_book_id': op.payload['p_book_id'],
              'p_new_page': op.payload['p_new_page'],
              'p_duration_minutes': op.payload['p_duration_minutes'],
              'p_notes': op.payload['p_notes'],
            },
          );
        }
      case SyncEntityType.shelf:
        if (op.operation == 'insert' || op.operation == 'update') {
          await _client.from('shelves').upsert(op.payload);
        } else if (op.operation == 'delete') {
          await _client
              .from('shelves')
              .delete()
              .eq('id', op.payload['id'] as String);
        }
      case SyncEntityType.bookShelf:
        if (op.operation == 'assign') {
          await _client.from('book_shelves').upsert(op.payload);
        } else if (op.operation == 'unassign') {
          await _client
              .from('book_shelves')
              .delete()
              .eq('book_id', op.payload['book_id'] as String)
              .eq('shelf_id', op.payload['shelf_id'] as String);
        }
      case SyncEntityType.review:
        if (op.operation == 'upsert') {
          await _client
              .from('reviews')
              .upsert(op.payload, onConflict: 'book_id');
          final starRating = (op.payload['star_rating'] as num?)?.toDouble();
          final bookId = op.payload['book_id'] as String?;
          final userId = op.payload['user_id'] as String?;
          if (starRating != null && bookId != null && userId != null) {
            await _client
                .from('books')
                .update({'rating': starRating})
                .eq('id', bookId)
                .eq('user_id', userId);
          }
        } else if (op.operation == 'delete') {
          await _client
              .from('reviews')
              .delete()
              .eq('book_id', op.payload['book_id'] as String);
        }
      case SyncEntityType.profile:
        await _client.from('profiles').upsert(op.payload);
    }
  }

  Future<void> _enqueue({
    required String userId,
    required SyncEntityType entityType,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    await _cacheService.enqueueSyncOperation(
      PendingSyncOperation(
        id: _uuid.v4(),
        userId: userId,
        entityType: entityType,
        operation: operation,
        payload: payload,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await _refreshPendingCount(userId);
  }

  Future<void> _refreshPendingCount(String userId) async {
    final ops = await _cacheService.getPendingSyncOperations(userId);
    _pendingSyncCount = ops.length;
  }
}
