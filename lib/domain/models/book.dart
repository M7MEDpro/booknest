import 'package:booknest/domain/models/shelf_status.dart';
import 'package:equatable/equatable.dart';

/// Core aggregate root representing a book in a reader's personal catalog.
class Book extends Equatable {
  /// Creates an immutable [Book] domain entity.
  const Book({
    required this.bookId,
    required this.userId,
    required this.title,
    required this.author,
    required this.isbn,
    required this.totalPages,
    required this.currentPage,
    required this.coverUrl,
    required this.shelfStatus,
    required this.genre,
    required this.createdAt,
    this.publicationYear,
    this.publisher = '',
    this.description = '',
    this.rating = 0.0,
    this.completedAt,
    this.lastReadAt,
    this.customShelfIds = const [],
  });

  /// Deserializes a [Book] from a Supabase or local Hive JSON [json] map.
  factory Book.fromJson(Map<String, dynamic> json) {
    final rawCustomShelves = json['custom_shelf_ids'];
    final customShelfIds = rawCustomShelves is List
        ? rawCustomShelves.map((e) => e.toString()).toList()
        : const <String>[];

    return Book(
      bookId: (json['id'] ?? json['book_id'] ?? '') as String,
      userId: (json['user_id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      author: (json['author'] ?? '') as String,
      isbn: (json['isbn'] ?? '') as String,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 1,
      currentPage: (json['current_page'] as num?)?.toInt() ?? 0,
      coverUrl: (json['cover_url'] ?? '') as String,
      shelfStatus: ShelfStatus.fromDbValue(json['shelf_status'] as String?),
      genre: (json['genre'] ?? 'General') as String,
      publicationYear: (json['publication_year'] as num?)?.toInt(),
      publisher: (json['publisher'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
      lastReadAt: json['last_read_at'] != null
          ? DateTime.tryParse(json['last_read_at'] as String)
          : null,
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '') as String) ??
          DateTime.now().toUtc(),
      customShelfIds: customShelfIds,
    );
  }

  /// Unique identifier of the book record.
  final String bookId;

  /// Identifier of the owning reader.
  final String userId;

  /// Primary book title.
  final String title;

  /// Primary author name or comma-separated author list.
  final String author;

  /// Normalized ISBN-10 or ISBN-13 string, or empty if added manually.
  final String isbn;

  /// Total page count of the book (must be greater than zero).
  final int totalPages;

  /// Most recently logged page number in `0..totalPages`.
  final int currentPage;

  /// Public CDN or OpenLibrary cover image URL.
  final String coverUrl;

  /// System reading shelf status.
  final ShelfStatus shelfStatus;

  /// Primary genre or subject classification.
  final String genre;

  /// Four-digit publication year when known.
  final int? publicationYear;

  /// Publisher name when known.
  final String publisher;

  /// Optional synopsis or bibliographic notes.
  final String description;

  /// Cached user star rating from `0.0` (unrated) to `5.0`.
  final double rating;

  /// Timestamp when the book reached 100% completion.
  final DateTime? completedAt;

  /// Timestamp of the most recent reading progress update.
  final DateTime? lastReadAt;

  /// Timestamp when the book was added to the library.
  final DateTime createdAt;

  /// Identifiers of custom user shelves containing this book.
  final List<String> customShelfIds;

  /// Computes completion percentage in the range `0.0..100.0`.
  double calculatePercentage() {
    if (totalPages <= 0) {
      return 0.0;
    }
    return ((currentPage / totalPages) * 100.0).clamp(0.0, 100.0);
  }

  /// Returns an updated [Book] with [newPage] applied and status transitioned.
  ///
  /// Throws a [RangeError] if [newPage] is outside `0..totalPages`.
  Book withUpdatedProgress(int newPage, {DateTime? at}) {
    if (newPage < 0 || newPage > totalPages) {
      throw RangeError.range(newPage, 0, totalPages, 'newPage');
    }
    final timestamp = (at ?? DateTime.now()).toUtc();
    final isComplete = newPage == totalPages;
    return copyWith(
      currentPage: newPage,
      shelfStatus: isComplete
          ? ShelfStatus.completed
          : ShelfStatus.currentlyReading,
      completedAt: isComplete ? (completedAt ?? timestamp) : null,
      clearCompletedAt: !isComplete,
      lastReadAt: timestamp,
    );
  }

  /// Returns an updated [Book] assigned to [status].
  Book withShelfStatus(ShelfStatus status) {
    final now = DateTime.now().toUtc();
    return copyWith(
      shelfStatus: status,
      currentPage: status == ShelfStatus.completed ? totalPages : currentPage,
      completedAt: status == ShelfStatus.completed
          ? (completedAt ?? now)
          : null,
      clearCompletedAt: status != ShelfStatus.completed,
    );
  }

  /// Serializes this [Book] into a Supabase/Hive JSON map.
  Map<String, dynamic> toJson({bool includeCustomShelves = false}) {
    return {
      'id': bookId,
      'user_id': userId,
      'title': title,
      'author': author,
      'isbn': isbn,
      'total_pages': totalPages,
      'current_page': currentPage,
      'cover_url': coverUrl,
      'shelf_status': shelfStatus.dbValue,
      'genre': genre,
      'publication_year': publicationYear,
      'publisher': publisher,
      'description': description,
      'rating': rating,
      'completed_at': completedAt?.toUtc().toIso8601String(),
      'last_read_at': lastReadAt?.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      if (includeCustomShelves) 'custom_shelf_ids': customShelfIds,
    };
  }

  /// Returns a copy of this book with the provided fields updated.
  Book copyWith({
    String? bookId,
    String? userId,
    String? title,
    String? author,
    String? isbn,
    int? totalPages,
    int? currentPage,
    String? coverUrl,
    ShelfStatus? shelfStatus,
    String? genre,
    int? publicationYear,
    bool clearPublicationYear = false,
    String? publisher,
    String? description,
    double? rating,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? lastReadAt,
    DateTime? createdAt,
    List<String>? customShelfIds,
  }) {
    return Book(
      bookId: bookId ?? this.bookId,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      author: author ?? this.author,
      isbn: isbn ?? this.isbn,
      totalPages: totalPages ?? this.totalPages,
      currentPage: currentPage ?? this.currentPage,
      coverUrl: coverUrl ?? this.coverUrl,
      shelfStatus: shelfStatus ?? this.shelfStatus,
      genre: genre ?? this.genre,
      publicationYear: clearPublicationYear
          ? null
          : (publicationYear ?? this.publicationYear),
      publisher: publisher ?? this.publisher,
      description: description ?? this.description,
      rating: rating ?? this.rating,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      lastReadAt: lastReadAt ?? this.lastReadAt,
      createdAt: createdAt ?? this.createdAt,
      customShelfIds: customShelfIds ?? this.customShelfIds,
    );
  }

  @override
  List<Object?> get props => [
    bookId,
    userId,
    title,
    author,
    isbn,
    totalPages,
    currentPage,
    coverUrl,
    shelfStatus,
    genre,
    publicationYear,
    publisher,
    description,
    rating,
    completedAt,
    lastReadAt,
    customShelfIds,
  ];
}
