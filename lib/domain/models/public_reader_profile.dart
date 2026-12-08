import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/reading_session.dart';
import 'package:booknest/domain/models/review.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:equatable/equatable.dart';

/// Public MyAnimeList-style reader showcase bundle loaded by public username.
class PublicReaderProfile extends Equatable {
  /// Creates an immutable [PublicReaderProfile].
  const PublicReaderProfile({
    required this.profile,
    required this.books,
    required this.reviews,
    required this.sessions,
    required this.analytics,
    required this.meanScore,
    required this.currentlyReadingCount,
    required this.completedCount,
    required this.wantToReadCount,
  });

  /// Public-safe reader profile details (no private email).
  final UserProfile profile;

  /// All books in the reader's catalog.
  final List<Book> books;

  /// Reviews and memorable quotes authored by this reader.
  final List<Review> reviews;

  /// Reading activity sessions used to calculate metrics.
  final List<ReadingSession> sessions;

  /// Quantitative reading summary matching the reader's catalog and logs.
  final ReadingAnalytics analytics;

  /// Mean 1–5 star rating across rated books or reviews (`0.0` if unrated).
  final double meanScore;

  /// Count of books currently being read.
  final int currentlyReadingCount;

  /// Count of completed books.
  final int completedCount;

  /// Count of books queued on Want to Read.
  final int wantToReadCount;

  @override
  List<Object?> get props => [
    profile,
    books,
    reviews,
    sessions,
    analytics,
    meanScore,
    currentlyReadingCount,
    completedCount,
    wantToReadCount,
  ];
}
