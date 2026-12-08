import 'package:booknest/data/repositories/auth_repository.dart';
import 'package:booknest/data/repositories/book_repository.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/domain/models/reading_session.dart';

/// Executes the 18-node reading progress logging workflow (`V(G) = 5`).
///
/// Implements the exact Control Flow Graph (`n1..n18`) specified in the
/// BookNest architecture:
/// - `n3`: validates `0 <= inputPage <= book.totalPages` (loops on `n4`).
/// - `n5`: computes `(inputPage / book.totalPages) * 100`.
/// - `n6`: evaluates `inputPage == book.totalPages` (`n7` vs `n8`).
/// - `n9`: builds the [ReadingSession] entity.
/// - `n10`: validates the active JWT session (`n11` on expiration).
/// - `n12` / `n13`: commits via [BookRepository.updateProgress] (`n14` on sync
///   failure, `n15`–`n17` on success).
class LogReadingProgressUseCase {
  /// Creates a [LogReadingProgressUseCase] with injected repositories.
  const LogReadingProgressUseCase({
    required this._authRepository,
    required this._bookRepository,
  });

  final AuthRepository _authRepository;
  final BookRepository _bookRepository;

  /// Logs [inputPage] for [book] with optional [durationMinutes] and [notes].
  ///
  /// Returns a [ProgressLogResult] matching one of the five basis outcomes:
  /// [ProgressValidationError], [ProgressSessionExpired], [ProgressSyncError],
  /// [ProgressUpdatedInProgress], or [ProgressCompletedCelebration].
  Future<ProgressLogResult> execute({
    required Book book,
    required int inputPage,
    int durationMinutes = 0,
    String notes = '',
  }) async {
    // n3: Predicate node — Validate page number range (0 <= inputPage <= totalPages).
    if (inputPage < 0 || inputPage > book.totalPages) {
      // n4: Execution branch — Return validation error so UI loops back to input.
      return ProgressValidationError(
        'Enter a page between 0 and ${book.totalPages}.',
      );
    }

    // n5: Compute completion percentage = (inputPage / totalPages) * 100%.
    final progressPercent = book.totalPages > 0
        ? (inputPage / book.totalPages) * 100.0
        : 0.0;

    // n6: Predicate node — Evaluate completion condition (inputPage == totalPages).
    final bool isCompleted = inputPage == book.totalPages;
    // n7 vs n8: Apply status transition and completion timestamp on domain copy.
    final Book candidateBook = book.withUpdatedProgress(inputPage);

    // n9: Construct structured reading session log entity.
    final int safeDuration = durationMinutes < 0 ? 0 : durationMinutes;

    // n10: Predicate node — Validate active JWT user session validity.
    final bool hasSession = await _authRepository.hasValidSession();
    if (!hasSession) {
      // n11: Execution branch — Session expired error, redirect to Login Screen.
      return const ProgressSessionExpired(
        'Your reading session expired. Please sign in again to sync progress.',
      );
    }

    // n12 -> n13: Transmit update to Supabase PostgREST & evaluate RLS outcome.
    try {
      final saved = await _bookRepository.updateProgress(
        book: book,
        newPage: inputPage,
        durationMinutes: safeDuration,
        notes: notes,
      );

      // n15 -> n16 -> n17: Commit ACID update and return celebration or progress.
      if (isCompleted) {
        return ProgressCompletedCelebration(
          book: saved.book,
          session: saved.session,
        );
      }
      return ProgressUpdatedInProgress(
        book: saved.book,
        session: saved.session,
        progressPercent: progressPercent,
      );
    } on SyncException catch (error) {
      // n14: Execution branch — Render synchronization error alert to user.
      return ProgressSyncError(
        error.message,
        queuedOffline: error.queuedOffline,
        locallyUpdatedBook: error.queuedOffline ? candidateBook : null,
      );
    } catch (error) {
      // n14: Unexpected storage/RLS failure.
      return ProgressSyncError(
        'Unable to synchronize reading progress: $error',
        queuedOffline: false,
      );
    }
  }
}
