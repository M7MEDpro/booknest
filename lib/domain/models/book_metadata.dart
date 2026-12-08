import 'package:equatable/equatable.dart';

/// Bibliographic metadata retrieved from OpenLibrary or Google Books APIs.
class BookMetadata extends Equatable {
  /// Creates an immutable [BookMetadata] payload.
  const BookMetadata({
    required this.isbn,
    required this.title,
    required this.author,
    required this.totalPages,
    required this.genre,
    required this.coverUrl,
    this.publisher = '',
    this.publicationYear,
    this.description = '',
  });

  /// Normalized ISBN-10 or ISBN-13 query value.
  final String isbn;

  /// Official title returned by the bibliographic provider.
  final String title;

  /// Primary author name or comma-separated author string.
  final String author;

  /// Estimated or official page count (defaults to `250` when omitted).
  final int totalPages;

  /// Primary genre or subject tag.
  final String genre;

  /// Official cover thumbnail URL when available.
  final String coverUrl;

  /// Publisher imprint name.
  final String publisher;

  /// Four-digit year of publication when available.
  final int? publicationYear;

  /// Synopsis or description text when provided.
  final String description;

  @override
  List<Object?> get props => [
    isbn,
    title,
    author,
    totalPages,
    genre,
    coverUrl,
    publisher,
    publicationYear,
    description,
  ];
}
