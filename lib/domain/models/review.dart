import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Qualitative book critique, star rating, and saved memorable quotations.
class Review extends Equatable {
  /// Creates an immutable [Review] entity.
  const Review({
    required this.reviewId,
    required this.bookId,
    required this.userId,
    required this.starRating,
    required this.reviewText,
    required this.quotes,
    required this.createdAt,
    this.updatedAt,
  });

  /// Deserializes a [Review] from a Supabase or Hive JSON [json] map.
  factory Review.fromJson(Map<String, dynamic> json) {
    final rawQuotes = json['quotes'];
    List<String> parsedQuotes;
    if (rawQuotes is List) {
      parsedQuotes = rawQuotes.map((e) => e.toString()).toList();
    } else if (rawQuotes is String && rawQuotes.isNotEmpty) {
      final decoded = jsonDecode(rawQuotes);
      parsedQuotes = decoded is List
          ? decoded.map((e) => e.toString()).toList()
          : const <String>[];
    } else {
      parsedQuotes = const <String>[];
    }

    return Review(
      reviewId: (json['id'] ?? json['review_id'] ?? '') as String,
      bookId: (json['book_id'] ?? '') as String,
      userId: (json['user_id'] ?? '') as String,
      starRating: (json['star_rating'] as num?)?.toInt().clamp(1, 5) ?? 5,
      reviewText: (json['review_text'] ?? '') as String,
      quotes: parsedQuotes,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '') as String) ??
          DateTime.now().toUtc(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  /// Unique identifier of the review.
  final String reviewId;

  /// Identifier of the reviewed book.
  final String bookId;

  /// Identifier of the authoring reader.
  final String userId;

  /// Integer star rating in the range `1..5`.
  final int starRating;

  /// Written review and key takeaways.
  final String reviewText;

  /// Collection of memorable quotations saved from the book.
  final List<String> quotes;

  /// Timestamp when the review was originally created.
  final DateTime createdAt;

  /// Timestamp when the review was last edited.
  final DateTime? updatedAt;

  /// Serializes this [Review] into a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': reviewId,
      'book_id': bookId,
      'user_id': userId,
      'star_rating': starRating,
      'review_text': reviewText,
      'quotes': quotes,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': (updatedAt ?? createdAt).toUtc().toIso8601String(),
    };
  }

  /// Returns a copy of this review with the specified fields updated.
  Review copyWith({
    String? reviewId,
    String? bookId,
    String? userId,
    int? starRating,
    String? reviewText,
    List<String>? quotes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Review(
      reviewId: reviewId ?? this.reviewId,
      bookId: bookId ?? this.bookId,
      userId: userId ?? this.userId,
      starRating: starRating ?? this.starRating,
      reviewText: reviewText ?? this.reviewText,
      quotes: quotes ?? this.quotes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    reviewId,
    bookId,
    userId,
    starRating,
    reviewText,
    quotes,
    createdAt,
    updatedAt,
  ];
}
