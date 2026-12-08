import 'dart:async';
import 'dart:typed_data';

import 'package:booknest/data/repositories/auth_repository.dart';
import 'package:booknest/data/repositories/book_repository.dart';
import 'package:booknest/data/repositories/public_profile_repository.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/data/repositories/review_repository.dart';
import 'package:booknest/data/repositories/shelf_repository.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:booknest/domain/models/public_reader_profile.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/domain/use_cases/compute_reading_analytics_use_case.dart';
import 'package:uuid/uuid.dart';

/// Deterministic in-memory [AuthRepository] for unit, widget, and E2E tests.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    UserProfile? initialUser,
    this._hasValidSession = true,
    this.requireEmailConfirmation = false,
  }) : _currentUser = initialUser;

  final StreamController<UserProfile?> _controller =
      StreamController<UserProfile?>.broadcast();
  final Map<String, String> _passwords = {};
  final Map<String, UserProfile> _accounts = {};

  UserProfile? _currentUser;
  bool _hasValidSession;
  bool requireEmailConfirmation;
  String? lastResentEmail;

  set validSession(bool value) => _hasValidSession = value;

  void seedUser(UserProfile profile, {String password = 'password123'}) {
    _accounts[profile.email] = profile;
    _passwords[profile.email] = password;
  }

  @override
  Stream<UserProfile?> get authStateChanges => _controller.stream;

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  Future<bool> hasValidSession() async =>
      _currentUser != null && _hasValidSession;

  @override
  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String displayName,
    int annualReadingGoal = 24,
  }) async {
    final normalizedEmail = email.trim();
    if (_accounts.containsKey(normalizedEmail)) {
      throw const AppAuthException('Email is already registered.');
    }
    final profile = UserProfile(
      userId: const Uuid().v4(),
      email: normalizedEmail,
      displayName: displayName.trim(),
      annualReadingGoal: annualReadingGoal,
      avatarUrl: '',
      themeMode: 'system',
      username: displayName.trim().toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9]+'),
        '-',
      ),
      bio: '',
      isPublic: true,
      createdAt: DateTime.now().toUtc(),
    );
    _accounts[normalizedEmail] = profile;
    _passwords[normalizedEmail] = password;
    if (requireEmailConfirmation) {
      throw EmailConfirmationRequiredException(
        email: normalizedEmail,
        message:
            'Account created! Check $normalizedEmail for your confirmation link, then sign in.',
      );
    }
    _currentUser = profile;
    _hasValidSession = true;
    _controller.add(profile);
    return profile;
  }

  @override
  Future<void> resendConfirmationEmail(String email) async {
    lastResentEmail = email.trim();
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim();
    final account = _accounts[normalizedEmail];
    if (account == null || _passwords[normalizedEmail] != password) {
      throw const AppAuthException('Invalid email or password.');
    }
    _currentUser = account;
    _hasValidSession = true;
    _controller.add(account);
    return account;
  }

  @override
  Future<UserProfile> startOfflineSession({
    String displayName = 'Offline Reader',
  }) async {
    final profile = UserProfile(
      userId: 'offline-local-reader',
      email: 'offline@local.device',
      displayName: displayName,
      annualReadingGoal: 24,
      avatarUrl: '',
      themeMode: 'system',
      username: 'local-reader',
      bio: '',
      isPublic: false,
      createdAt: DateTime.now().toUtc(),
    );
    _currentUser = profile;
    _accounts[profile.email] = profile;
    _hasValidSession = true;
    _controller.add(profile);
    return profile;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<UserProfile?> fetchProfile() async => _currentUser;

  @override
  Future<UserProfile> updateGoal(int annualGoal) =>
      updateProfile(annualReadingGoal: annualGoal);

  @override
  Future<UserProfile> updateProfile({
    String? displayName,
    int? annualReadingGoal,
    String? avatarUrl,
    String? themeMode,
    String? username,
    String? bio,
    bool? isPublic,
  }) async {
    final existing = _currentUser;
    if (existing == null) {
      throw const AppAuthException('No active user session.');
    }
    final cleanedUsername = username
        ?.trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .toLowerCase();
    if (cleanedUsername != null &&
        cleanedUsername.isNotEmpty &&
        !RegExp(r'^[a-z0-9][a-z0-9_-]{2,31}$').hasMatch(cleanedUsername)) {
      throw const AppAuthException(
        'Username must be 3–32 lowercase letters, numbers, hyphens, or underscores.',
      );
    }
    final updated = existing.copyWith(
      displayName: displayName,
      annualReadingGoal: annualReadingGoal,
      avatarUrl: avatarUrl,
      themeMode: themeMode,
      username: cleanedUsername != null && cleanedUsername.isEmpty
          ? null
          : cleanedUsername,
      bio: bio,
      isPublic: isPublic,
    );
    _currentUser = updated;
    _accounts[updated.email] = updated;
    _controller.add(updated);
    return updated;
  }

  /// Resolves a seeded/active account by public [username] for tests.
  UserProfile? findByUsername(String username) {
    final normalized = username.trim().toLowerCase();
    for (final user in [_currentUser, ..._accounts.values]) {
      if (user != null && user.username.toLowerCase() == normalized) {
        return user;
      }
    }
    return null;
  }

  @override
  Future<UserProfile> uploadAvatar({
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final uid = _currentUser?.userId ?? 'anon';
    return updateProfile(
      avatarUrl: 'https://cdn.booknest.test/avatars/$uid/avatar.$fileExtension',
    );
  }

  Future<void> dispose() => _controller.close();
}

/// Deterministic in-memory [BookRepository] supporting simulated offline queuing.
class FakeBookRepository implements BookRepository {
  FakeBookRepository({
    InMemoryLocalCacheService? cacheService,
    this._simulateOffline = false,
  }) : _cacheService = cacheService ?? InMemoryLocalCacheService();

  final InMemoryLocalCacheService _cacheService;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final Map<String, BookMetadata> isbnDirectory = {};
  final List<Book> _remoteBooks = [];
  final List<ReadingSession> _remoteSessions = [];

  bool _simulateOffline;
  int _pendingCount = 0;

  set simulateOffline(bool value) => _simulateOffline = value;

  void seedBooks(List<Book> books, {List<ReadingSession>? sessions}) {
    _remoteBooks
      ..clear()
      ..addAll(books);
    if (sessions != null) {
      _remoteSessions
        ..clear()
        ..addAll(sessions);
    }
    for (final book in books) {
      unawaited(_cacheService.upsertBook(book));
    }
    for (final session in _remoteSessions) {
      unawaited(_cacheService.upsertSession(session));
    }
  }

  @override
  int get pendingSyncCount => _pendingCount;

  @override
  bool get isOffline => _simulateOffline;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<Book>> fetchUserBooks(String userId) async {
    if (_simulateOffline) {
      return _cacheService.getBooks(userId);
    }
    final userBooks = _remoteBooks.where((b) => b.userId == userId).toList();
    await _cacheService.replaceBooks(userId, userBooks);
    return userBooks;
  }

  @override
  Future<Book> insertBook(Book book) async {
    final saved = book.bookId.isEmpty
        ? book.copyWith(bookId: const Uuid().v4())
        : book;
    await _cacheService.upsertBook(saved);
    if (_simulateOffline) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: const Uuid().v4(),
          userId: saved.userId,
          entityType: SyncEntityType.book,
          operation: 'insert',
          payload: saved.toJson(includeCustomShelves: true),
          createdAt: DateTime.now().toUtc(),
        ),
      );
      _pendingCount = (await _cacheService.getPendingSyncOperations(
        saved.userId,
      )).length;
      return saved;
    }
    _remoteBooks.removeWhere((b) => b.bookId == saved.bookId);
    _remoteBooks.add(saved);
    _changes.add(null);
    return saved;
  }

  @override
  Future<Book> updateBook(Book book) async {
    await _cacheService.upsertBook(book);
    if (_simulateOffline) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: const Uuid().v4(),
          userId: book.userId,
          entityType: SyncEntityType.book,
          operation: 'update',
          payload: book.toJson(includeCustomShelves: true),
          createdAt: DateTime.now().toUtc(),
        ),
      );
      _pendingCount = (await _cacheService.getPendingSyncOperations(
        book.userId,
      )).length;
      return book;
    }
    final idx = _remoteBooks.indexWhere((b) => b.bookId == book.bookId);
    if (idx >= 0) {
      _remoteBooks[idx] = book;
    } else {
      _remoteBooks.add(book);
    }
    _changes.add(null);
    return book;
  }

  @override
  Future<void> deleteBook(String bookId) async {
    await _cacheService.deleteBook(bookId);
    _remoteBooks.removeWhere((b) => b.bookId == bookId);
    _remoteSessions.removeWhere((s) => s.bookId == bookId);
    _changes.add(null);
  }

  @override
  Future<BookProgressSaveResult> updateProgress({
    required Book book,
    required int newPage,
    required int durationMinutes,
    String notes = '',
  }) async {
    final now = DateTime.now().toUtc();
    final updatedBook = book.withUpdatedProgress(newPage, at: now);
    final session = ReadingSession(
      sessionId: const Uuid().v4(),
      bookId: book.bookId,
      userId: book.userId,
      sessionDate: now,
      startPage: book.currentPage,
      endPage: newPage,
      durationMinutes: durationMinutes,
      notes: notes,
    );

    if (_simulateOffline) {
      await _cacheService.upsertBook(updatedBook);
      await _cacheService.upsertSession(session);
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: const Uuid().v4(),
          userId: book.userId,
          entityType: SyncEntityType.book,
          operation: 'progress',
          payload: {
            'book': updatedBook.toJson(includeCustomShelves: true),
            'session': session.toJson(),
          },
          createdAt: now,
        ),
      );
      _pendingCount = (await _cacheService.getPendingSyncOperations(
        book.userId,
      )).length;
      throw const SyncException(
        'Offline mode: cached locally and queued for sync.',
        queuedOffline: true,
      );
    }

    final idx = _remoteBooks.indexWhere((b) => b.bookId == book.bookId);
    if (idx >= 0) {
      _remoteBooks[idx] = updatedBook;
    } else {
      _remoteBooks.add(updatedBook);
    }
    _remoteSessions.insert(0, session);
    await _cacheService.upsertBook(updatedBook);
    await _cacheService.upsertSession(session);
    _changes.add(null);

    return BookProgressSaveResult(book: updatedBook, session: session);
  }

  @override
  Future<List<ReadingSession>> fetchSessionsForBook(String bookId) async {
    if (_simulateOffline) {
      final cached = <ReadingSession>[];
      for (final b in _remoteBooks) {
        cached.addAll(await _cacheService.getSessions(b.userId));
      }
      return cached.where((s) => s.bookId == bookId).toList()
        ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    }
    return _remoteSessions.where((s) => s.bookId == bookId).toList()
      ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
  }

  @override
  Future<List<ReadingSession>> fetchAllUserSessions(String userId) async {
    if (_simulateOffline) {
      return _cacheService.getSessions(userId);
    }
    return _remoteSessions.where((s) => s.userId == userId).toList()
      ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
  }

  @override
  Future<BookMetadata> lookupByIsbn(String isbn) async {
    final normalized = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '').toUpperCase();
    final found = isbnDirectory[normalized];
    if (found != null) {
      return found;
    }
    throw MetadataLookupException('No metadata found for ISBN $normalized.');
  }

  @override
  Future<String> uploadCoverImage({
    required String userId,
    required String bookId,
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    return 'https://cdn.booknest.test/book-covers/$userId/$bookId.$fileExtension';
  }

  @override
  Future<int> syncPendingChanges(String userId) async {
    if (_simulateOffline) {
      return 0;
    }
    final ops = await _cacheService.getPendingSyncOperations(userId);
    var count = 0;
    for (final op in ops) {
      if (op.operation == 'insert' || op.operation == 'update') {
        final book = Book.fromJson(op.payload);
        _remoteBooks.removeWhere((b) => b.bookId == book.bookId);
        _remoteBooks.add(book);
      } else if (op.operation == 'progress') {
        final book = Book.fromJson(op.payload['book'] as Map<String, dynamic>);
        final session = ReadingSession.fromJson(
          op.payload['session'] as Map<String, dynamic>,
        );
        _remoteBooks.removeWhere((b) => b.bookId == book.bookId);
        _remoteBooks.add(book);
        _remoteSessions.insert(0, session);
      }
      await _cacheService.removePendingSyncOperation(op.id);
      count += 1;
    }
    _pendingCount = 0;
    _changes.add(null);
    return count;
  }

  List<Book> get remoteBooksSnapshot => List.unmodifiable(_remoteBooks);

  Future<void> dispose() => _changes.close();
}

/// Deterministic in-memory [ShelfRepository] for tests.
class FakeShelfRepository implements ShelfRepository {
  final List<Shelf> _shelves = [];
  final Set<String> _seededUsers = {};

  void _ensureDefaults(String userId) {
    if (_seededUsers.contains(userId)) {
      return;
    }
    _seededUsers.add(userId);
    _shelves.addAll([
      Shelf(
        shelfId: 'default-reading-$userId',
        userId: userId,
        shelfName: 'Currently Reading',
        isDefault: true,
        systemStatus: ShelfStatus.currentlyReading,
        sortOrder: 1,
        bookCount: 0,
      ),
      Shelf(
        shelfId: 'default-want-$userId',
        userId: userId,
        shelfName: 'Want to Read',
        isDefault: true,
        systemStatus: ShelfStatus.wantToRead,
        sortOrder: 2,
        bookCount: 0,
      ),
      Shelf(
        shelfId: 'default-completed-$userId',
        userId: userId,
        shelfName: 'Completed',
        isDefault: true,
        systemStatus: ShelfStatus.completed,
        sortOrder: 3,
        bookCount: 0,
      ),
    ]);
  }

  @override
  Future<List<Shelf>> fetchUserShelves(String userId) async {
    _ensureDefaults(userId);
    return _shelves.where((s) => s.userId == userId).toList();
  }

  @override
  Future<Shelf> createShelf({
    required String userId,
    required String shelfName,
  }) async {
    _ensureDefaults(userId);
    final shelf = Shelf(
      shelfId: const Uuid().v4(),
      userId: userId,
      shelfName: shelfName.trim(),
      isDefault: false,
      sortOrder: 100,
      bookCount: 0,
    );
    _shelves.add(shelf);
    return shelf;
  }

  @override
  Future<Shelf> renameShelf({
    required String shelfId,
    required String newName,
  }) async {
    final idx = _shelves.indexWhere((s) => s.shelfId == shelfId);
    final updated = _shelves[idx].copyWith(shelfName: newName.trim());
    _shelves[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteShelf(String shelfId) async {
    _shelves.removeWhere((s) => s.shelfId == shelfId && !s.isDefault);
  }

  @override
  Future<void> addBookToShelf({
    required String userId,
    required String bookId,
    required String shelfId,
  }) async {
    final idx = _shelves.indexWhere((s) => s.shelfId == shelfId);
    if (idx >= 0) {
      _shelves[idx] = _shelves[idx].withAddedBook(bookId);
    }
  }

  @override
  Future<void> removeBookFromShelf({
    required String bookId,
    required String shelfId,
  }) async {
    final idx = _shelves.indexWhere((s) => s.shelfId == shelfId);
    if (idx >= 0) {
      _shelves[idx] = _shelves[idx].withRemovedBook(bookId);
    }
  }
}

/// Deterministic in-memory [ReviewRepository] for tests.
class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository({this._bookRepository});

  final FakeBookRepository? _bookRepository;
  final Map<String, Review> _reviewsByBook = {};

  @override
  Future<Review?> fetchReviewForBook(String bookId) async =>
      _reviewsByBook[bookId];

  @override
  Future<List<Review>> fetchAllUserReviews(String userId) async {
    return _reviewsByBook.values.where((r) => r.userId == userId).toList();
  }

  @override
  Future<Review> saveReview(Review review) async {
    _reviewsByBook[review.bookId] = review;
    if (_bookRepository != null) {
      final existing = _bookRepository.remoteBooksSnapshot.where(
        (b) => b.bookId == review.bookId,
      );
      if (existing.isNotEmpty) {
        await _bookRepository.updateBook(
          existing.first.copyWith(rating: review.starRating.toDouble()),
        );
      }
    }
    return review;
  }

  @override
  Future<void> deleteReview(String bookId) async {
    _reviewsByBook.remove(bookId);
    if (_bookRepository != null) {
      final existing = _bookRepository.remoteBooksSnapshot.where(
        (b) => b.bookId == bookId,
      );
      if (existing.isNotEmpty) {
        await _bookRepository.updateBook(existing.first.copyWith(rating: 0.0));
      }
    }
  }
}

/// Deterministic in-memory [PublicProfileRepository] for unit/E2E tests.
class FakePublicProfileRepository implements PublicProfileRepository {
  FakePublicProfileRepository({
    required FakeAuthRepository authRepository,
    required FakeBookRepository bookRepository,
    required FakeReviewRepository reviewRepository,
  }) : _auth = authRepository,
       _books = bookRepository,
       _reviews = reviewRepository;

  final FakeAuthRepository _auth;
  final FakeBookRepository _books;
  final FakeReviewRepository _reviews;

  @override
  Future<PublicReaderProfile?> fetchByUsername(String username) async {
    final profile = _auth.findByUsername(username);
    if (profile == null || !profile.isPublic) {
      return null;
    }
    final books = _books.remoteBooksSnapshot
        .where((b) => b.userId == profile.userId)
        .toList();
    final reviews = await _reviews.fetchAllUserReviews(profile.userId);
    final sessions = await _books.fetchAllUserSessions(profile.userId);
    final analytics = const ComputeReadingAnalyticsUseCase().execute(
      books: books,
      sessions: sessions,
      annualGoal: profile.annualReadingGoal,
      selectedYear: DateTime.now().year,
    );
    final scores = reviews
        .where((r) => r.starRating > 0)
        .map((r) => r.starRating.toDouble())
        .toList();
    final meanScore = scores.isEmpty
        ? 0.0
        : scores.reduce((a, b) => a + b) / scores.length;
    return PublicReaderProfile(
      profile: profile,
      books: books,
      reviews: reviews,
      sessions: sessions,
      analytics: analytics,
      meanScore: meanScore,
      currentlyReadingCount: books
          .where((b) => b.shelfStatus == ShelfStatus.currentlyReading)
          .length,
      completedCount: books
          .where((b) => b.shelfStatus == ShelfStatus.completed)
          .length,
      wantToReadCount: books
          .where((b) => b.shelfStatus == ShelfStatus.wantToRead)
          .length,
    );
  }
}
