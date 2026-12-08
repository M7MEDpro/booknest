/// Exception thrown when synchronizing a local mutation with Supabase fails.
class SyncException implements Exception {
  /// Creates a [SyncException].
  const SyncException(
    this.message, {
    this.queuedOffline = false,
  });

  /// Human-readable reason the remote synchronization failed.
  final String message;

  /// Whether the mutation was queued locally for automatic retry.
  final bool queuedOffline;

  @override
  String toString() =>
      'SyncException: $message (queuedOffline: $queuedOffline)';
}

/// Exception thrown when bibliographic metadata lookup fails or yields no match.
class MetadataLookupException implements Exception {
  /// Creates a [MetadataLookupException] with a [message].
  const MetadataLookupException(this.message);

  /// Description of the lookup failure.
  final String message;

  @override
  String toString() => 'MetadataLookupException: $message';
}

/// Exception thrown when authentication or session validation fails.
class AppAuthException implements Exception {
  /// Creates an [AppAuthException] with a user-facing [message].
  const AppAuthException(this.message);

  /// User-facing authentication error message.
  final String message;

  @override
  String toString() => 'AppAuthException: $message';
}

/// Exception thrown when signup succeeded and awaits email verification.
class EmailConfirmationRequiredException extends AppAuthException {
  /// Creates an [EmailConfirmationRequiredException] for [email].
  const EmailConfirmationRequiredException({
    required this.email,
    required String message,
  }) : super(message);

  /// Registered email address awaiting confirmation.
  final String email;
}
