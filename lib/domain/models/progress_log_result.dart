import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/shelf_status.dart';

/// Outcome of executing the 18-node reading progress logging workflow.
sealed class ProgressLogResult {
  /// Base constructor for [ProgressLogResult] variants.
  const ProgressLogResult();
}

/// Validation failure outcome when the input page is outside `0..totalPages`.
final class ProgressValidationError extends ProgressLogResult {
  /// Creates a [ProgressValidationError] with a user-facing [message].
  const ProgressValidationError(this.message);

  /// Validation error message explaining the valid page range.
  final String message;
}

/// Authentication failure outcome when the active JWT session has expired.
final class ProgressSessionExpired extends ProgressLogResult {
  /// Creates a [ProgressSessionExpired] with a re-authentication [message].
  const ProgressSessionExpired(this.message);

  /// Session expiration message prompting login.
  final String message;
}

/// Synchronization failure outcome when remote persistence fails or queues offline.
final class ProgressSyncError extends ProgressLogResult {
  /// Creates a [ProgressSyncError] outcome.
  const ProgressSyncError(
    this.message, {
    required this.queuedOffline,
    this.locallyUpdatedBook,
  });

  /// Human-readable synchronization failure description.
  final String message;

  /// Whether the mutation was safely cached locally for later replay.
  final bool queuedOffline;

  /// Locally updated [Book] snapshot when [queuedOffline] is `true`.
  final Book? locallyUpdatedBook;
}

/// Nominal outcome when progress was saved and the book remains in progress.
final class ProgressUpdatedInProgress extends ProgressLogResult {
  /// Creates a [ProgressUpdatedInProgress] outcome.
  const ProgressUpdatedInProgress({
    required this.book,
    required this.session,
    required this.progressPercent,
  });

  /// Updated [Book] persisted to Supabase and local cache.
  final Book book;

  /// Newly recorded [ReadingSession] entry.
  final ReadingSession session;

  /// Computed completion percentage in `0.0..100.0`.
  final double progressPercent;
}

/// Celebration outcome when logged page reaches `totalPages` (`100%`).
final class ProgressCompletedCelebration extends ProgressLogResult {
  /// Creates a [ProgressCompletedCelebration] outcome.
  const ProgressCompletedCelebration({
    required this.book,
    required this.session,
  });

  /// Completed [Book] transitioned to [ShelfStatus.completed].
  final Book book;

  /// Final [ReadingSession] that completed the book.
  final ReadingSession session;
}
