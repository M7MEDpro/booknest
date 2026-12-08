import 'package:equatable/equatable.dart';

/// Discrete reading session log capturing pages read and duration.
class ReadingSession extends Equatable {
  /// Creates an immutable [ReadingSession] record.
  const ReadingSession({
    required this.sessionId,
    required this.bookId,
    required this.userId,
    required this.sessionDate,
    required this.startPage,
    required this.endPage,
    required this.durationMinutes,
    this.notes = '',
  });

  /// Deserializes a [ReadingSession] from a Supabase or Hive JSON [json] map.
  factory ReadingSession.fromJson(Map<String, dynamic> json) {
    return ReadingSession(
      sessionId: (json['id'] ?? json['session_id'] ?? '') as String,
      bookId: (json['book_id'] ?? '') as String,
      userId: (json['user_id'] ?? '') as String,
      sessionDate:
          DateTime.tryParse((json['session_date'] ?? '') as String) ??
          DateTime.now().toUtc(),
      startPage: (json['start_page'] as num?)?.toInt() ?? 0,
      endPage: (json['end_page'] as num?)?.toInt() ?? 0,
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 0,
      notes: (json['notes'] ?? '') as String,
    );
  }

  /// Unique identifier of the reading session.
  final String sessionId;

  /// Identifier of the associated book.
  final String bookId;

  /// Identifier of the owning reader.
  final String userId;

  /// Timestamp when the reading session took place.
  final DateTime sessionDate;

  /// Page number before the session started.
  final int startPage;

  /// Page number reached at the end of the session.
  final int endPage;

  /// Duration of the reading session in minutes.
  final int durationMinutes;

  /// Optional quick reflection or session note.
  final String notes;

  /// Computes net positive pages read during this session.
  int getPagesRead() {
    final delta = endPage - startPage;
    return delta > 0 ? delta : 0;
  }

  /// Serializes this [ReadingSession] into a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': sessionId,
      'book_id': bookId,
      'user_id': userId,
      'session_date': sessionDate.toUtc().toIso8601String(),
      'start_page': startPage,
      'end_page': endPage,
      'duration_minutes': durationMinutes,
      'notes': notes,
    };
  }

  @override
  List<Object?> get props => [
    sessionId,
    bookId,
    userId,
    sessionDate,
    startPage,
    endPage,
    durationMinutes,
    notes,
  ];
}
