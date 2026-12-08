import 'package:booknest/data/repositories/public_profile_repository.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/public_reader_profile.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/domain/use_cases/compute_reading_analytics_use_case.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase PostgreSQL implementation of [PublicProfileRepository].
class SupabasePublicProfileRepository implements PublicProfileRepository {
  /// Creates a [SupabasePublicProfileRepository].
  SupabasePublicProfileRepository({
    required SupabaseClient client,
    ComputeReadingAnalyticsUseCase analyticsUseCase =
        const ComputeReadingAnalyticsUseCase(),
  }) : this._internal(client, analyticsUseCase);

  SupabasePublicProfileRepository._internal(
    this._client,
    this._analyticsUseCase,
  );

  final SupabaseClient _client;
  final ComputeReadingAnalyticsUseCase _analyticsUseCase;

  @override
  Future<PublicReaderProfile?> fetchByUsername(String username) async {
    final normalized = username.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }

    final profileRow = await _client
        .from('public_profiles')
        .select()
        .ilike('username', normalized)
        .maybeSingle();

    if (profileRow == null || profileRow['is_public'] != true) {
      return null;
    }

    final userId = profileRow['user_id'] as String;
    final profile = UserProfile.fromJson({
      'id': userId,
      'email': '',
      'display_name': profileRow['display_name'],
      'annual_reading_goal': profileRow['annual_reading_goal'],
      'avatar_url': profileRow['avatar_url'],
      'username': profileRow['username'],
      'bio': profileRow['bio'],
      'is_public': profileRow['is_public'],
      'created_at': profileRow['created_at'],
    });

    final results = await Future.wait<List<dynamic>>([
      _client
          .from('books')
          .select()
          .eq('user_id', userId)
          .order('updated_at', ascending: false),
      _client
          .from('reviews')
          .select()
          .eq('user_id', userId)
          .order('updated_at', ascending: false),
      _client
          .from('reading_sessions')
          .select()
          .eq('user_id', userId)
          .order('session_date', ascending: false),
    ]);

    final books = results[0]
        .map((e) => Book.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final reviews = results[1]
        .map((e) => Review.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final sessions = results[2]
        .map(
          (e) => ReadingSession.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();

    final analytics = _analyticsUseCase.execute(
      books: books,
      sessions: sessions,
      annualGoal: profile.annualReadingGoal,
      selectedYear: DateTime.now().year,
    );

    final reviewRatings = reviews
        .where((r) => r.starRating > 0)
        .map((r) => r.starRating.toDouble())
        .toList();
    final bookRatings = books
        .where((b) => b.rating > 0)
        .map((b) => b.rating)
        .toList();
    final combinedScores = reviewRatings.isNotEmpty
        ? reviewRatings
        : bookRatings;
    final meanScore = combinedScores.isEmpty
        ? 0.0
        : combinedScores.reduce((a, b) => a + b) / combinedScores.length;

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
