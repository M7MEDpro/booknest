import 'dart:convert';

import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/domain/models/book_metadata.dart';
import 'package:http/http.dart' as http;

/// Queries OpenLibrary and Google Books REST APIs for ISBN metadata.
class ExternalMetadataService {
  /// Creates an [ExternalMetadataService] with an optional [http.Client].
  ExternalMetadataService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  /// Normalizes [rawIsbn] by stripping hyphens and whitespace.
  String normalizeIsbn(String rawIsbn) {
    return rawIsbn.replaceAll(RegExp(r'[^0-9Xx]'), '').toUpperCase();
  }

  /// Looks up bibliographic metadata by [rawIsbn].
  ///
  /// Queries OpenLibrary first and falls back to Google Books if OpenLibrary
  /// has no entry or fails. Throws a [MetadataLookupException] if the ISBN is
  /// invalid or neither service returns a matching volume.
  Future<BookMetadata> searchByISBN(String rawIsbn) async {
    final isbn = normalizeIsbn(rawIsbn);
    if (isbn.length != 10 && isbn.length != 13) {
      throw const MetadataLookupException(
        'Please enter a valid 10- or 13-digit ISBN.',
      );
    }

    BookMetadata? primary;
    try {
      primary = await _queryOpenLibrary(isbn);
    } catch (_) {
      primary = null;
    }

    if (primary != null &&
        primary.title.isNotEmpty &&
        primary.totalPages > 0 &&
        primary.coverUrl.isNotEmpty) {
      return primary;
    }

    BookMetadata? fallback;
    try {
      fallback = await _queryGoogleBooks(isbn);
    } catch (_) {
      fallback = null;
    }

    if (primary != null && fallback != null) {
      return BookMetadata(
        isbn: isbn,
        title: primary.title.isNotEmpty ? primary.title : fallback.title,
        author: primary.author != 'Unknown Author'
            ? primary.author
            : fallback.author,
        totalPages: primary.totalPages > 0
            ? primary.totalPages
            : fallback.totalPages,
        genre: primary.genre != 'General' ? primary.genre : fallback.genre,
        coverUrl: primary.coverUrl.isNotEmpty
            ? primary.coverUrl
            : fallback.coverUrl,
        publisher: primary.publisher.isNotEmpty
            ? primary.publisher
            : fallback.publisher,
        publicationYear: primary.publicationYear ?? fallback.publicationYear,
        description: primary.description.isNotEmpty
            ? primary.description
            : fallback.description,
      );
    }

    final resolved = primary ?? fallback;
    if (resolved == null) {
      throw MetadataLookupException(
        'No book metadata found for ISBN $isbn.',
      );
    }
    return resolved;
  }

  /// Returns the canonical OpenLibrary large cover thumbnail URL for [rawIsbn].
  String fetchCoverThumbnail(String rawIsbn) {
    final isbn = normalizeIsbn(rawIsbn);
    if (isbn.isEmpty) {
      return '';
    }
    return 'https://covers.openlibrary.org/b/isbn/$isbn-L.jpg?default=false';
  }

  Future<BookMetadata?> _queryOpenLibrary(String isbn) async {
    final uri = Uri.https('openlibrary.org', '/api/books', {
      'bibkeys': 'ISBN:$isbn',
      'format': 'json',
      'jscmd': 'data',
    });

    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) {
      throw MetadataLookupException(
        'OpenLibrary returned HTTP ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    final entry = decoded['ISBN:$isbn'];
    if (entry is! Map<String, dynamic>) {
      return null;
    }

    final title = (entry['title'] ?? '') as String;
    if (title.trim().isEmpty) {
      return null;
    }

    final authorsRaw = entry['authors'];
    final authors = authorsRaw is List
        ? authorsRaw
              .whereType<Map<String, dynamic>>()
              .map((a) => (a['name'] ?? '').toString())
              .where((name) => name.isNotEmpty)
              .join(', ')
        : '';

    final subjectsRaw = entry['subjects'];
    var genre = 'General';
    if (subjectsRaw is List && subjectsRaw.isNotEmpty) {
      final first = subjectsRaw.first;
      if (first is Map<String, dynamic> && first['name'] != null) {
        genre = first['name'].toString();
      } else if (first is String && first.isNotEmpty) {
        genre = first;
      }
    }

    final publishersRaw = entry['publishers'];
    var publisher = '';
    if (publishersRaw is List && publishersRaw.isNotEmpty) {
      final first = publishersRaw.first;
      if (first is Map<String, dynamic> && first['name'] != null) {
        publisher = first['name'].toString();
      }
    }

    final coverRaw = entry['cover'];
    var coverUrl = '';
    if (coverRaw is Map<String, dynamic>) {
      coverUrl = (coverRaw['large'] ?? coverRaw['medium'] ?? '') as String;
    }
    if (coverUrl.isEmpty) {
      coverUrl = 'https://covers.openlibrary.org/b/isbn/$isbn-L.jpg';
    }

    final totalPages = (entry['number_of_pages'] as num?)?.toInt() ?? 280;
    final publishDateRaw = (entry['publish_date'] ?? '') as String;
    final yearMatch = RegExp(r'(\d{4})').firstMatch(publishDateRaw);
    final pubYear = yearMatch != null
        ? int.tryParse(yearMatch.group(1)!)
        : null;

    return BookMetadata(
      isbn: isbn,
      title: title.trim(),
      author: authors.isNotEmpty ? authors : 'Unknown Author',
      totalPages: totalPages > 0 ? totalPages : 280,
      genre: genre,
      coverUrl: coverUrl,
      publisher: publisher,
      publicationYear: pubYear,
    );
  }

  Future<BookMetadata?> _queryGoogleBooks(String isbn) async {
    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': 'isbn:$isbn',
    });

    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) {
      throw MetadataLookupException(
        'Google Books returned HTTP ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    final items = decoded['items'];
    if (items is! List || items.isEmpty) {
      return null;
    }
    final volume = items.first;
    if (volume is! Map<String, dynamic>) {
      return null;
    }
    final info = volume['volumeInfo'];
    if (info is! Map<String, dynamic>) {
      return null;
    }

    final title = (info['title'] ?? '') as String;
    if (title.trim().isEmpty) {
      return null;
    }

    final authorsRaw = info['authors'];
    final authors = authorsRaw is List
        ? authorsRaw.map((e) => e.toString()).join(', ')
        : '';

    final categoriesRaw = info['categories'];
    final genre = categoriesRaw is List && categoriesRaw.isNotEmpty
        ? categoriesRaw.first.toString()
        : 'General';

    final imageLinks = info['imageLinks'];
    var coverUrl = '';
    if (imageLinks is Map<String, dynamic>) {
      coverUrl =
          (imageLinks['thumbnail'] ?? imageLinks['smallThumbnail'] ?? '')
              as String;
      if (coverUrl.startsWith('http://')) {
        coverUrl = coverUrl.replaceFirst('http://', 'https://');
      }
    }

    final pubDate = (info['publishedDate'] ?? '') as String;
    final yearMatch = RegExp(r'(\d{4})').firstMatch(pubDate);
    final pubYear = yearMatch != null
        ? int.tryParse(yearMatch.group(1)!)
        : null;
    final pageCount = (info['pageCount'] as num?)?.toInt() ?? 280;

    return BookMetadata(
      isbn: isbn,
      title: title.trim(),
      author: authors.isNotEmpty ? authors : 'Unknown Author',
      totalPages: pageCount > 0 ? pageCount : 280,
      genre: genre,
      coverUrl: coverUrl,
      publisher: (info['publisher'] ?? '') as String,
      publicationYear: pubYear,
      description: (info['description'] ?? '') as String,
    );
  }
}
