import 'package:booknest/domain/models/review.dart';

/// Contract for persisting qualitative book reviews, ratings, and quotes.
abstract interface class ReviewRepository {
  /// Fetches the review for [bookId], or `null` if the book is unreviewed.
  Future<Review?> fetchReviewForBook(String bookId);

  /// Fetches all reviews authored by [userId].
  Future<List<Review>> fetchAllUserReviews(String userId);

  /// Creates or updates [review] and synchronizes the book's cached star rating.
  Future<Review> saveReview(Review review);

  /// Deletes the review for [bookId] and resets the book's rating to `0.0`.
  Future<void> deleteReview(String bookId);
}
