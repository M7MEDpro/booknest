import 'dart:convert';

import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Entity category for queued offline synchronization mutations.
enum SyncEntityType {
  /// Book catalog entity (`insert`, `update`, `delete`, `progress`).
  book('book'),

  /// Shelf taxonomy entity (`insert`, `update`, `delete`).
  shelf('shelf'),

  /// Book-to-shelf assignment (`assign`, `unassign`).
  bookShelf('book_shelf'),

  /// Book review entity (`upsert`, `delete`).
  review('review'),

  /// User profile update (`update`).
  profile('profile');

  /// Creates a [SyncEntityType] with its persisted [wireName].
  const SyncEntityType(this.wireName);

  /// String identifier stored in the Hive sync queue box.
  final String wireName;

  /// Parses a [SyncEntityType] from its persisted [wireName].
  static SyncEntityType fromWireName(String value) {
    return SyncEntityType.values.firstWhere(
      (type) => type.wireName == value,
      orElse: () => SyncEntityType.book,
    );
  }
}

/// Queued local mutation awaiting replay against the Supabase cloud backend.
class PendingSyncOperation {
  /// Creates a [PendingSyncOperation].
  const PendingSyncOperation({
    required this.id,
    required this.userId,
    required this.entityType,
    required this.operation,
    required this.payload,
    required this.createdAt,
  });

  /// Deserializes a [PendingSyncOperation] from a persisted Hive JSON map.
  factory PendingSyncOperation.fromDbRow(Map<String, Object?> row) {
    return PendingSyncOperation(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      entityType: SyncEntityType.fromWireName(row['entity_type'] as String),
      operation: row['operation'] as String,
      payload:
          jsonDecode(row['payload_json'] as String) as Map<String, dynamic>,
      createdAt:
          DateTime.tryParse(row['created_at'] as String) ??
          DateTime.now().toUtc(),
    );
  }

  /// Unique operation identifier.
  final String id;

  /// Identifier of the user who originated the offline mutation.
  final String userId;

  /// Target entity category.
  final SyncEntityType entityType;

  /// Mutation verb (`insert`, `update`, `delete`, `progress`, `upsert`, etc.).
  final String operation;

  /// Serialized entity or RPC argument payload.
  final Map<String, dynamic> payload;

  /// UTC timestamp when the mutation was queued.
  final DateTime createdAt;

  /// Converts this operation into a serialized map for Hive storage.
  Map<String, Object?> toDbRow() {
    return {
      'id': id,
      'user_id': userId,
      'entity_type': entityType.wireName,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }
}

/// Local persistence contract supporting offline reads and queued sync replay.
abstract interface class LocalCacheService {
  /// Saves [profile] to local cache.
  Future<void> saveProfile(UserProfile profile);

  /// Loads the cached [UserProfile] for [userId], or `null` if absent.
  Future<UserProfile?> getProfile(String userId);

  /// Replaces cached books for [userId] with [books].
  Future<void> replaceBooks(String userId, List<Book> books);

  /// Inserts or updates a single [book] in local cache.
  Future<void> upsertBook(Book book);

  /// Deletes the cached book identified by [bookId].
  Future<void> deleteBook(String bookId);

  /// Returns all cached books belonging to [userId].
  Future<List<Book>> getBooks(String userId);

  /// Replaces cached shelves for [userId] with [shelves].
  Future<void> replaceShelves(String userId, List<Shelf> shelves);

  /// Inserts or updates a single [shelf] in local cache.
  Future<void> upsertShelf(Shelf shelf);

  /// Deletes the cached shelf identified by [shelfId].
  Future<void> deleteShelf(String shelfId);

  /// Returns all cached shelves belonging to [userId].
  Future<List<Shelf>> getShelves(String userId);

  /// Replaces cached reading sessions for [userId] with [sessions].
  Future<void> replaceSessions(String userId, List<ReadingSession> sessions);

  /// Inserts or updates a single [session] in local cache.
  Future<void> upsertSession(ReadingSession session);

  /// Returns all cached reading sessions belonging to [userId].
  Future<List<ReadingSession>> getSessions(String userId);

  /// Replaces cached reviews for [userId] with [reviews].
  Future<void> replaceReviews(String userId, List<Review> reviews);

  /// Inserts or updates a single [review] in local cache.
  Future<void> upsertReview(Review review);

  /// Deletes the cached review associated with [bookId].
  Future<void> deleteReviewByBook(String bookId);

  /// Returns all cached reviews belonging to [userId].
  Future<List<Review>> getReviews(String userId);

  /// Enqueues an offline mutation [operation] for deterministic cloud replay.
  Future<void> enqueueSyncOperation(PendingSyncOperation operation);

  /// Returns all pending sync operations for [userId] ordered FIFO.
  Future<List<PendingSyncOperation>> getPendingSyncOperations(String userId);

  /// Removes a successfully synchronized operation identified by [operationId].
  Future<void> removePendingSyncOperation(String operationId);

  /// Clears all cached data for [userId].
  Future<void> clearUserCache(String userId);

  /// Returns whether fully local offline-only mode is enabled on this device.
  Future<bool> getFullyOfflineMode();

  /// Persists whether fully local offline-only mode is [enabled].
  Future<void> setFullyOfflineMode(bool enabled);

  /// Returns the persisted active session `userId`, or `null` when signed out.
  Future<String?> getActiveUserId();

  /// Persists or clears the active session [userId].
  Future<void> setActiveUserId(String? userId);

  /// Exports all locally cached entities for [userId] as a JSON-serializable map.
  Future<Map<String, dynamic>> exportUserBackup(String userId);

  /// Imports [backup] entities into [userId]'s local cache, returning book count.
  Future<int> importUserBackup(String userId, Map<String, dynamic> backup);
}

/// Hive-backed [LocalCacheService] across Android, iOS, desktop, and web IndexedDB.
class HiveLocalCacheService implements LocalCacheService {
  /// Creates a [HiveLocalCacheService].
  ///
  /// When [storagePathOverride] is provided, initializes Hive directly at that
  /// filesystem path without platform channel lookups (used in unit tests).
  HiveLocalCacheService({this.storagePathOverride});

  static const _profilesBoxName = 'booknest_profiles';
  static const _booksBoxName = 'booknest_books';
  static const _shelvesBoxName = 'booknest_shelves';
  static const _sessionsBoxName = 'booknest_sessions';
  static const _reviewsBoxName = 'booknest_reviews';
  static const _syncQueueBoxName = 'booknest_sync_queue';
  static const _settingsBoxName = 'booknest_settings';

  static const _offlineModeKey = 'fully_offline_mode';
  static const _activeUserIdKey = 'active_user_id';

  /// Optional directory override used by isolated persistence tests.
  final String? storagePathOverride;
  Future<void>? _openingFuture;

  Box<String>? _profilesBox;
  Box<String>? _booksBox;
  Box<String>? _shelvesBox;
  Box<String>? _sessionsBox;
  Box<String>? _reviewsBox;
  Box<String>? _syncQueueBox;
  Box<String>? _settingsBox;

  Future<void> _ensureBoxesOpen() {
    if (_profilesBox != null &&
        _profilesBox!.isOpen &&
        _booksBox != null &&
        _booksBox!.isOpen &&
        _shelvesBox != null &&
        _shelvesBox!.isOpen &&
        _sessionsBox != null &&
        _sessionsBox!.isOpen &&
        _reviewsBox != null &&
        _reviewsBox!.isOpen &&
        _syncQueueBox != null &&
        _syncQueueBox!.isOpen &&
        _settingsBox != null &&
        _settingsBox!.isOpen) {
      return Future<void>.value();
    }
    return _openingFuture ??= _openBoxes();
  }

  Future<void> _openBoxes() async {
    try {
      if (storagePathOverride != null) {
        Hive.init(storagePathOverride);
      } else if (!Hive.isBoxOpen(_profilesBoxName)) {
        await Hive.initFlutter();
      }

      _profilesBox = await Hive.openBox<String>(_profilesBoxName);
      _booksBox = await Hive.openBox<String>(_booksBoxName);
      _shelvesBox = await Hive.openBox<String>(_shelvesBoxName);
      _sessionsBox = await Hive.openBox<String>(_sessionsBoxName);
      _reviewsBox = await Hive.openBox<String>(_reviewsBoxName);
      _syncQueueBox = await Hive.openBox<String>(_syncQueueBoxName);
      _settingsBox = await Hive.openBox<String>(_settingsBoxName);
    } catch (_) {
      _openingFuture = null;
      rethrow;
    }
  }

  /// Closes all open Hive boxes cleanly.
  Future<void> close() async {
    _openingFuture = null;
    final boxes = <Box<String>?>[
      _profilesBox,
      _booksBox,
      _shelvesBox,
      _sessionsBox,
      _reviewsBox,
      _syncQueueBox,
      _settingsBox,
    ];
    for (final box in boxes) {
      if (box != null && box.isOpen) {
        await box.close();
      }
    }
    _profilesBox = null;
    _booksBox = null;
    _shelvesBox = null;
    _sessionsBox = null;
    _reviewsBox = null;
    _syncQueueBox = null;
    _settingsBox = null;
  }

  Map<String, dynamic> _decode(String raw) =>
      jsonDecode(raw) as Map<String, dynamic>;

  Future<void> _deleteWhereUser(Box<String> box, String userId) async {
    final keysToRemove = <dynamic>[];
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw == null) {
        continue;
      }
      final map = _decode(raw);
      if (map['user_id'] == userId) {
        keysToRemove.add(key);
      }
    }
    if (keysToRemove.isNotEmpty) {
      await box.deleteAll(keysToRemove);
    }
  }

  Future<void> _deleteWhereBook(Box<String> box, String bookId) async {
    final keysToRemove = <dynamic>[];
    for (final key in box.keys) {
      final raw = box.get(key);
      if (raw == null) {
        continue;
      }
      final map = _decode(raw);
      if (map['book_id'] == bookId) {
        keysToRemove.add(key);
      }
    }
    if (keysToRemove.isNotEmpty) {
      await box.deleteAll(keysToRemove);
    }
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await _ensureBoxesOpen();
    await _profilesBox!.put(profile.userId, jsonEncode(profile.toJson()));
  }

  @override
  Future<UserProfile?> getProfile(String userId) async {
    await _ensureBoxesOpen();
    final raw = _profilesBox!.get(userId);
    if (raw == null) {
      return null;
    }
    return UserProfile.fromJson(_decode(raw));
  }

  @override
  Future<void> replaceBooks(String userId, List<Book> books) async {
    await _ensureBoxesOpen();
    await _deleteWhereUser(_booksBox!, userId);
    final entries = <String, String>{
      for (final book in books)
        book.bookId: jsonEncode({
          'user_id': userId,
          'data': book.toJson(includeCustomShelves: true),
        }),
    };
    if (entries.isNotEmpty) {
      await _booksBox!.putAll(entries);
    }
  }

  @override
  Future<void> upsertBook(Book book) async {
    await _ensureBoxesOpen();
    await _booksBox!.put(
      book.bookId,
      jsonEncode({
        'user_id': book.userId,
        'data': book.toJson(includeCustomShelves: true),
      }),
    );
  }

  @override
  Future<void> deleteBook(String bookId) async {
    await _ensureBoxesOpen();
    await _booksBox!.delete(bookId);
    await _deleteWhereBook(_sessionsBox!, bookId);
    await _deleteWhereBook(_reviewsBox!, bookId);
  }

  @override
  Future<List<Book>> getBooks(String userId) async {
    await _ensureBoxesOpen();
    final items = <Book>[];
    for (final raw in _booksBox!.values) {
      final envelope = _decode(raw);
      if (envelope['user_id'] == userId) {
        items.add(Book.fromJson(envelope['data'] as Map<String, dynamic>));
      }
    }
    return items;
  }

  @override
  Future<void> replaceShelves(String userId, List<Shelf> shelves) async {
    await _ensureBoxesOpen();
    await _deleteWhereUser(_shelvesBox!, userId);
    final entries = <String, String>{
      for (final shelf in shelves)
        shelf.shelfId: jsonEncode({
          'user_id': userId,
          'data': shelf.toJson(includeBookIds: true),
        }),
    };
    if (entries.isNotEmpty) {
      await _shelvesBox!.putAll(entries);
    }
  }

  @override
  Future<void> upsertShelf(Shelf shelf) async {
    await _ensureBoxesOpen();
    await _shelvesBox!.put(
      shelf.shelfId,
      jsonEncode({
        'user_id': shelf.userId,
        'data': shelf.toJson(includeBookIds: true),
      }),
    );
  }

  @override
  Future<void> deleteShelf(String shelfId) async {
    await _ensureBoxesOpen();
    await _shelvesBox!.delete(shelfId);
  }

  @override
  Future<List<Shelf>> getShelves(String userId) async {
    await _ensureBoxesOpen();
    final items = <Shelf>[];
    for (final raw in _shelvesBox!.values) {
      final envelope = _decode(raw);
      if (envelope['user_id'] == userId) {
        items.add(Shelf.fromJson(envelope['data'] as Map<String, dynamic>));
      }
    }
    return items;
  }

  @override
  Future<void> replaceSessions(
    String userId,
    List<ReadingSession> sessions,
  ) async {
    await _ensureBoxesOpen();
    await _deleteWhereUser(_sessionsBox!, userId);
    final entries = <String, String>{
      for (final session in sessions)
        session.sessionId: jsonEncode({
          'user_id': userId,
          'book_id': session.bookId,
          'data': session.toJson(),
        }),
    };
    if (entries.isNotEmpty) {
      await _sessionsBox!.putAll(entries);
    }
  }

  @override
  Future<void> upsertSession(ReadingSession session) async {
    await _ensureBoxesOpen();
    await _sessionsBox!.put(
      session.sessionId,
      jsonEncode({
        'user_id': session.userId,
        'book_id': session.bookId,
        'data': session.toJson(),
      }),
    );
  }

  @override
  Future<List<ReadingSession>> getSessions(String userId) async {
    await _ensureBoxesOpen();
    final items = <ReadingSession>[];
    for (final raw in _sessionsBox!.values) {
      final envelope = _decode(raw);
      if (envelope['user_id'] == userId) {
        items.add(
          ReadingSession.fromJson(envelope['data'] as Map<String, dynamic>),
        );
      }
    }
    return items;
  }

  @override
  Future<void> replaceReviews(String userId, List<Review> reviews) async {
    await _ensureBoxesOpen();
    await _deleteWhereUser(_reviewsBox!, userId);
    final entries = <String, String>{
      for (final review in reviews)
        review.bookId: jsonEncode({
          'user_id': userId,
          'book_id': review.bookId,
          'data': review.toJson(),
        }),
    };
    if (entries.isNotEmpty) {
      await _reviewsBox!.putAll(entries);
    }
  }

  @override
  Future<void> upsertReview(Review review) async {
    await _ensureBoxesOpen();
    await _reviewsBox!.put(
      review.bookId,
      jsonEncode({
        'user_id': review.userId,
        'book_id': review.bookId,
        'data': review.toJson(),
      }),
    );
  }

  @override
  Future<void> deleteReviewByBook(String bookId) async {
    await _ensureBoxesOpen();
    await _deleteWhereBook(_reviewsBox!, bookId);
  }

  @override
  Future<List<Review>> getReviews(String userId) async {
    await _ensureBoxesOpen();
    final items = <Review>[];
    for (final raw in _reviewsBox!.values) {
      final envelope = _decode(raw);
      if (envelope['user_id'] == userId) {
        items.add(Review.fromJson(envelope['data'] as Map<String, dynamic>));
      }
    }
    return items;
  }

  @override
  Future<void> enqueueSyncOperation(PendingSyncOperation operation) async {
    await _ensureBoxesOpen();
    await _syncQueueBox!.put(operation.id, jsonEncode(operation.toDbRow()));
  }

  @override
  Future<List<PendingSyncOperation>> getPendingSyncOperations(
    String userId,
  ) async {
    await _ensureBoxesOpen();
    final ops = <PendingSyncOperation>[];
    for (final raw in _syncQueueBox!.values) {
      final op = PendingSyncOperation.fromDbRow(_decode(raw));
      if (op.userId == userId) {
        ops.add(op);
      }
    }
    ops.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return ops;
  }

  @override
  Future<void> removePendingSyncOperation(String operationId) async {
    await _ensureBoxesOpen();
    await _syncQueueBox!.delete(operationId);
  }

  @override
  Future<void> clearUserCache(String userId) async {
    await _ensureBoxesOpen();
    await _profilesBox!.delete(userId);
    await _deleteWhereUser(_booksBox!, userId);
    await _deleteWhereUser(_shelvesBox!, userId);
    await _deleteWhereUser(_sessionsBox!, userId);
    await _deleteWhereUser(_reviewsBox!, userId);
    await _deleteWhereUser(_syncQueueBox!, userId);
  }

  @override
  Future<bool> getFullyOfflineMode() async {
    await _ensureBoxesOpen();
    return _settingsBox!.get(_offlineModeKey) == 'true';
  }

  @override
  Future<void> setFullyOfflineMode(bool enabled) async {
    await _ensureBoxesOpen();
    await _settingsBox!.put(_offlineModeKey, enabled ? 'true' : 'false');
  }

  @override
  Future<String?> getActiveUserId() async {
    await _ensureBoxesOpen();
    final value = _settingsBox!.get(_activeUserIdKey);
    return (value == null || value.isEmpty) ? null : value;
  }

  @override
  Future<void> setActiveUserId(String? userId) async {
    await _ensureBoxesOpen();
    if (userId == null || userId.isEmpty) {
      await _settingsBox!.delete(_activeUserIdKey);
    } else {
      await _settingsBox!.put(_activeUserIdKey, userId);
    }
  }

  @override
  Future<Map<String, dynamic>> exportUserBackup(String userId) async {
    return _buildUserBackupPayload(this, userId);
  }

  @override
  Future<int> importUserBackup(
    String userId,
    Map<String, dynamic> backup,
  ) async {
    return _restoreUserBackupPayload(this, userId, backup);
  }
}

/// In-memory [LocalCacheService] implementation for isolated unit/E2E tests.
class InMemoryLocalCacheService implements LocalCacheService {
  final Map<String, UserProfile> _profiles = {};
  final Map<String, List<Book>> _books = {};
  final Map<String, List<Shelf>> _shelves = {};
  final Map<String, List<ReadingSession>> _sessions = {};
  final Map<String, List<Review>> _reviews = {};
  final List<PendingSyncOperation> _queue = [];

  @override
  Future<void> saveProfile(UserProfile profile) async {
    _profiles[profile.userId] = profile;
  }

  @override
  Future<UserProfile?> getProfile(String userId) async => _profiles[userId];

  @override
  Future<void> replaceBooks(String userId, List<Book> books) async {
    _books[userId] = List<Book>.from(books);
  }

  @override
  Future<void> upsertBook(Book book) async {
    final list = _books.putIfAbsent(book.userId, () => []);
    final idx = list.indexWhere((b) => b.bookId == book.bookId);
    if (idx >= 0) {
      list[idx] = book;
    } else {
      list.add(book);
    }
  }

  @override
  Future<void> deleteBook(String bookId) async {
    for (final list in _books.values) {
      list.removeWhere((b) => b.bookId == bookId);
    }
    for (final list in _sessions.values) {
      list.removeWhere((s) => s.bookId == bookId);
    }
    for (final list in _reviews.values) {
      list.removeWhere((r) => r.bookId == bookId);
    }
  }

  @override
  Future<List<Book>> getBooks(String userId) async {
    return List<Book>.unmodifiable(_books[userId] ?? const []);
  }

  @override
  Future<void> replaceShelves(String userId, List<Shelf> shelves) async {
    _shelves[userId] = List<Shelf>.from(shelves);
  }

  @override
  Future<void> upsertShelf(Shelf shelf) async {
    final list = _shelves.putIfAbsent(shelf.userId, () => []);
    final idx = list.indexWhere((s) => s.shelfId == shelf.shelfId);
    if (idx >= 0) {
      list[idx] = shelf;
    } else {
      list.add(shelf);
    }
  }

  @override
  Future<void> deleteShelf(String shelfId) async {
    for (final list in _shelves.values) {
      list.removeWhere((s) => s.shelfId == shelfId);
    }
  }

  @override
  Future<List<Shelf>> getShelves(String userId) async {
    return List<Shelf>.unmodifiable(_shelves[userId] ?? const []);
  }

  @override
  Future<void> replaceSessions(
    String userId,
    List<ReadingSession> sessions,
  ) async {
    _sessions[userId] = List<ReadingSession>.from(sessions);
  }

  @override
  Future<void> upsertSession(ReadingSession session) async {
    final list = _sessions.putIfAbsent(session.userId, () => []);
    final idx = list.indexWhere((s) => s.sessionId == session.sessionId);
    if (idx >= 0) {
      list[idx] = session;
    } else {
      list.add(session);
    }
  }

  @override
  Future<List<ReadingSession>> getSessions(String userId) async {
    return List<ReadingSession>.unmodifiable(_sessions[userId] ?? const []);
  }

  @override
  Future<void> replaceReviews(String userId, List<Review> reviews) async {
    _reviews[userId] = List<Review>.from(reviews);
  }

  @override
  Future<void> upsertReview(Review review) async {
    final list = _reviews.putIfAbsent(review.userId, () => []);
    final idx = list.indexWhere((r) => r.bookId == review.bookId);
    if (idx >= 0) {
      list[idx] = review;
    } else {
      list.add(review);
    }
  }

  @override
  Future<void> deleteReviewByBook(String bookId) async {
    for (final list in _reviews.values) {
      list.removeWhere((r) => r.bookId == bookId);
    }
  }

  @override
  Future<List<Review>> getReviews(String userId) async {
    return List<Review>.unmodifiable(_reviews[userId] ?? const []);
  }

  @override
  Future<void> enqueueSyncOperation(PendingSyncOperation operation) async {
    _queue.removeWhere((op) => op.id == operation.id);
    _queue.add(operation);
  }

  @override
  Future<List<PendingSyncOperation>> getPendingSyncOperations(
    String userId,
  ) async {
    final filtered = _queue.where((op) => op.userId == userId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return filtered;
  }

  @override
  Future<void> removePendingSyncOperation(String operationId) async {
    _queue.removeWhere((op) => op.id == operationId);
  }

  @override
  Future<void> clearUserCache(String userId) async {
    _profiles.remove(userId);
    _books.remove(userId);
    _shelves.remove(userId);
    _sessions.remove(userId);
    _reviews.remove(userId);
    _queue.removeWhere((op) => op.userId == userId);
  }

  bool _fullyOfflineMode = false;
  String? _activeUserId;

  @override
  Future<bool> getFullyOfflineMode() async => _fullyOfflineMode;

  @override
  Future<void> setFullyOfflineMode(bool enabled) async {
    _fullyOfflineMode = enabled;
  }

  @override
  Future<String?> getActiveUserId() async => _activeUserId;

  @override
  Future<void> setActiveUserId(String? userId) async {
    _activeUserId = (userId == null || userId.isEmpty) ? null : userId;
  }

  @override
  Future<Map<String, dynamic>> exportUserBackup(String userId) async {
    return _buildUserBackupPayload(this, userId);
  }

  @override
  Future<int> importUserBackup(
    String userId,
    Map<String, dynamic> backup,
  ) async {
    return _restoreUserBackupPayload(this, userId, backup);
  }
}

Future<Map<String, dynamic>> _buildUserBackupPayload(
  LocalCacheService cache,
  String userId,
) async {
  final profile = await cache.getProfile(userId);
  final shelves = await cache.getShelves(userId);
  final books = await cache.getBooks(userId);
  final sessions = await cache.getSessions(userId);
  final reviews = await cache.getReviews(userId);
  return {
    'version': 1,
    'exported_at': DateTime.now().toUtc().toIso8601String(),
    'profile': profile?.toJson(),
    'shelves': [for (final s in shelves) s.toJson(includeBookIds: true)],
    'books': [for (final b in books) b.toJson(includeCustomShelves: true)],
    'sessions': [for (final s in sessions) s.toJson()],
    'reviews': [for (final r in reviews) r.toJson()],
  };
}

Future<int> _restoreUserBackupPayload(
  LocalCacheService cache,
  String userId,
  Map<String, dynamic> backup,
) async {
  final rawProfile = backup['profile'];
  if (rawProfile is Map) {
    final map = Map<String, dynamic>.from(rawProfile)..['id'] = userId;
    await cache.saveProfile(UserProfile.fromJson(map));
  }

  final shelves = <Shelf>[];
  final rawShelves = backup['shelves'];
  if (rawShelves is List) {
    for (final entry in rawShelves) {
      if (entry is Map) {
        final map = Map<String, dynamic>.from(entry)..['user_id'] = userId;
        shelves.add(Shelf.fromJson(map));
      }
    }
  }
  await cache.replaceShelves(userId, shelves);

  final books = <Book>[];
  final rawBooks = backup['books'];
  if (rawBooks is List) {
    for (final entry in rawBooks) {
      if (entry is Map) {
        final map = Map<String, dynamic>.from(entry)..['user_id'] = userId;
        books.add(Book.fromJson(map));
      }
    }
  }
  await cache.replaceBooks(userId, books);

  final sessions = <ReadingSession>[];
  final rawSessions = backup['sessions'];
  if (rawSessions is List) {
    for (final entry in rawSessions) {
      if (entry is Map) {
        final map = Map<String, dynamic>.from(entry)..['user_id'] = userId;
        sessions.add(ReadingSession.fromJson(map));
      }
    }
  }
  await cache.replaceSessions(userId, sessions);

  final reviews = <Review>[];
  final rawReviews = backup['reviews'];
  if (rawReviews is List) {
    for (final entry in rawReviews) {
      if (entry is Map) {
        final map = Map<String, dynamic>.from(entry)..['user_id'] = userId;
        reviews.add(Review.fromJson(map));
      }
    }
  }
  await cache.replaceReviews(userId, reviews);

  return books.length;
}
