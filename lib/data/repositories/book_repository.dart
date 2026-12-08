import 'dart:typed_data';

import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:booknest/domain/models/reading_session.dart';

/// Result of saving progress via [BookRepository.updateProgress].
class BookProgressSaveResult {
  /// Creates a [BookProgressSaveResult].
  const BookProgressSaveResult({
    required this.book,
    required this.session,
  });

  /// Persisted [Book] entity after applying the progress update.
  final Book book;

  /// Newly inserted [ReadingSession] log entry.
  final ReadingSession session;
}

/// Contract for book catalog persistence, progress updates, and offline sync.
abstract interface class BookRepository {
  /// Number of local mutations currently queued for cloud synchronization.
  int get pendingSyncCount;

  /// Whether the repository is currently operating in offline fallback mode.
  bool get isOffline;

  /// Stream notified whenever remote or local book catalog data changes.
  Stream<void> get changes;

  /// Fetches all books belonging to [userId], falling back to local cache offline.
  Future<List<Book>> fetchUserBooks(String userId);

  /// Inserts a new [book] into the catalog and returns the persisted record.
  Future<Book> insertBook(Book book);

  /// Updates an existing [book] record and returns the saved copy.
  Future<Book> updateBook(Book book);

  /// Deletes the book identified by [bookId].
  Future<void> deleteBook(String bookId);

  /// Atomically updates reading progress for [book] to [newPage] and logs a session.
  ///
  /// Throws a [SyncException] if remote synchronization fails or is queued
  /// offline.
  Future<BookProgressSaveResult> updateProgress({
    required Book book,
    required int newPage,
    required int durationMinutes,
    String notes = '',
  });

  /// Fetches reading sessions recorded for [bookId].
  Future<List<ReadingSession>> fetchSessionsForBook(String bookId);

  /// Fetches all reading sessions recorded by [userId].
  Future<List<ReadingSession>> fetchAllUserSessions(String userId);

  /// Queries OpenLibrary and Google Books metadata by [isbn].
  Future<BookMetadata> lookupByIsbn(String isbn);

  /// Uploads cover image [bytes] for [bookId] and returns its public CDN URL.
  Future<String> uploadCoverImage({
    required String userId,
    required String bookId,
    required Uint8List bytes,
    required String fileExtension,
  });

  /// Replays queued offline mutations to the Supabase cloud backend.
  Future<int> syncPendingChanges(String userId);
}
