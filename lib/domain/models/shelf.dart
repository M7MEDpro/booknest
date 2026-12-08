import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:equatable/equatable.dart';

/// Organizational shelf entity supporting system defaults and custom taxonomies.
class Shelf extends Equatable {
  /// Creates an immutable [Shelf] entity.
  const Shelf({
    required this.shelfId,
    required this.userId,
    required this.shelfName,
    required this.isDefault,
    required this.bookCount,
    this.systemStatus,
    this.sortOrder = 0,
    this.bookIds = const [],
  });

  /// Deserializes a [Shelf] from a Supabase or Hive JSON [json] map.
  factory Shelf.fromJson(Map<String, dynamic> json) {
    final rawBookIds = json['book_ids'];
    final bookIds = rawBookIds is List
        ? rawBookIds.map((e) => e.toString()).toList()
        : const <String>[];
    final systemStatusRaw = json['system_status'] as String?;

    return Shelf(
      shelfId: (json['id'] ?? json['shelf_id'] ?? '') as String,
      userId: (json['user_id'] ?? '') as String,
      shelfName: (json['shelf_name'] ?? '') as String,
      isDefault: (json['is_default'] as bool?) ?? false,
      systemStatus: systemStatusRaw != null
          ? ShelfStatus.fromDbValue(systemStatusRaw)
          : null,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      bookCount: (json['book_count'] as num?)?.toInt() ?? bookIds.length,
      bookIds: bookIds,
    );
  }

  /// Unique identifier of the shelf.
  final String shelfId;

  /// Identifier of the reader who owns the shelf.
  final String userId;

  /// Display name of the shelf (for example, `Software Engineering`).
  final String shelfName;

  /// Whether this shelf is one of the three protected system shelves.
  final bool isDefault;

  /// Corresponding [ShelfStatus] when [isDefault] is `true`.
  final ShelfStatus? systemStatus;

  /// Display ordering index.
  final int sortOrder;

  /// Cached count of books currently assigned to this shelf.
  final int bookCount;

  /// Identifiers of books assigned to this shelf (primarily custom shelves).
  final List<String> bookIds;

  /// Returns a copy of this shelf with [bookId] included.
  Shelf withAddedBook(String bookId) {
    if (bookIds.contains(bookId)) {
      return this;
    }
    final nextIds = [...bookIds, bookId];
    return copyWith(bookIds: nextIds, bookCount: nextIds.length);
  }

  /// Returns a copy of this shelf with [bookId] removed.
  Shelf withRemovedBook(String bookId) {
    if (!bookIds.contains(bookId)) {
      return this;
    }
    final nextIds = bookIds.where((id) => id != bookId).toList();
    return copyWith(bookIds: nextIds, bookCount: nextIds.length);
  }

  /// Recalculates [bookCount] and [bookIds] across [shelves] using [books].
  static List<Shelf> recalculateCounts(
    List<Shelf> shelves,
    List<Book> books,
  ) {
    return shelves.map((shelf) {
      if (shelf.isDefault && shelf.systemStatus != null) {
        final count = books
            .where((b) => b.shelfStatus == shelf.systemStatus)
            .length;
        return shelf.copyWith(bookCount: count);
      }
      final ids = books
          .where((b) => b.customShelfIds.contains(shelf.shelfId))
          .map((b) => b.bookId)
          .toList();
      return shelf.copyWith(bookIds: ids, bookCount: ids.length);
    }).toList();
  }

  /// Serializes this [Shelf] into a JSON map.
  Map<String, dynamic> toJson({bool includeBookIds = false}) {
    return {
      'id': shelfId,
      'user_id': userId,
      'shelf_name': shelfName,
      'is_default': isDefault,
      'system_status': systemStatus?.dbValue,
      'sort_order': sortOrder,
      if (includeBookIds) 'book_count': bookCount,
      if (includeBookIds) 'book_ids': bookIds,
    };
  }

  /// Returns a copy of this shelf with the provided fields updated.
  Shelf copyWith({
    String? shelfId,
    String? userId,
    String? shelfName,
    bool? isDefault,
    ShelfStatus? systemStatus,
    int? sortOrder,
    int? bookCount,
    List<String>? bookIds,
  }) {
    return Shelf(
      shelfId: shelfId ?? this.shelfId,
      userId: userId ?? this.userId,
      shelfName: shelfName ?? this.shelfName,
      isDefault: isDefault ?? this.isDefault,
      systemStatus: systemStatus ?? this.systemStatus,
      sortOrder: sortOrder ?? this.sortOrder,
      bookCount: bookCount ?? this.bookCount,
      bookIds: bookIds ?? this.bookIds,
    );
  }

  @override
  List<Object?> get props => [
    shelfId,
    userId,
    shelfName,
    isDefault,
    systemStatus,
    sortOrder,
    bookCount,
    bookIds,
  ];
}
