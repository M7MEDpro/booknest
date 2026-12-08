import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Listens to Supabase Realtime WebSocket channels for multi-device sync.
class RealtimeSyncService {
  /// Creates a [RealtimeSyncService] backed by a [SupabaseClient].
  RealtimeSyncService(this._client);

  final SupabaseClient _client;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();
  RealtimeChannel? _channel;

  /// Broadcast stream emitting whenever any BookNest table changes remotely.
  Stream<void> get changes => _changesController.stream;

  /// Subscribes to Postgres changes scoped to [userId].
  Future<void> subscribeForUser(String userId) async {
    await unsubscribe();
    final channel = _client.channel('booknest:user:$userId');
    for (final table in const [
      'books',
      'shelves',
      'book_shelves',
      'reading_sessions',
      'reviews',
      'profiles',
    ]) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) {
          if (!_changesController.isClosed) {
            _changesController.add(null);
          }
        },
      );
    }
    _channel = channel..subscribe();
  }

  /// Unsubscribes from the active Realtime channel if present.
  Future<void> unsubscribe() async {
    final existing = _channel;
    _channel = null;
    if (existing != null) {
      await _client.removeChannel(existing);
    }
  }

  /// Releases the stream controller and active channel subscription.
  Future<void> dispose() async {
    await unsubscribe();
    await _changesController.close();
  }
}
