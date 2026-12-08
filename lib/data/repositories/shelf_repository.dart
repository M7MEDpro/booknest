import 'package:booknest/domain/models/shelf.dart';

/// Contract for managing system and custom user bookshelves.
abstract interface class ShelfRepository {
  /// Fetches all shelves belonging to [userId] with live book counts.
  Future<List<Shelf>> fetchUserShelves(String userId);

  /// Creates a new custom shelf named [shelfName] for [userId].
  Future<Shelf> createShelf({
    required String userId,
    required String shelfName,
  });

  /// Renames an existing custom shelf identified by [shelfId].
  Future<Shelf> renameShelf({
    required String shelfId,
    required String newName,
  });

  /// Deletes a custom shelf identified by [shelfId].
  Future<void> deleteShelf(String shelfId);

  /// Associates [bookId] with the custom shelf [shelfId].
  Future<void> addBookToShelf({
    required String userId,
    required String bookId,
    required String shelfId,
  });

  /// Removes [bookId] from the custom shelf [shelfId].
  Future<void> removeBookFromShelf({
    required String bookId,
    required String shelfId,
  });
}
