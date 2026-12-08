import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Uploads and resolves public CDN URLs in Supabase Storage buckets.
class StorageService {
  /// Creates a [StorageService] bound to a [SupabaseClient].
  const StorageService(this._client);

  final SupabaseClient _client;

  /// Bucket name storing user-uploaded book cover artwork.
  static const String bookCoversBucket = 'book-covers';

  /// Bucket name storing user profile avatars.
  static const String avatarsBucket = 'avatars';

  /// Uploads a book cover image for [userId] and [bookId] and returns its URL.
  Future<String> uploadBookCover({
    required String userId,
    required String bookId,
    required Uint8List bytes,
    required String fileExtension,
  }) {
    final safeExt = _sanitizeExtension(fileExtension);
    final path = '$userId/$bookId.$safeExt';
    return _uploadAndGetPublicUrl(
      bucket: bookCoversBucket,
      path: path,
      bytes: bytes,
      extension: safeExt,
    );
  }

  /// Uploads a profile avatar image for [userId] and returns its public URL.
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
  }) {
    final safeExt = _sanitizeExtension(fileExtension);
    final path = '$userId/avatar.$safeExt';
    return _uploadAndGetPublicUrl(
      bucket: avatarsBucket,
      path: path,
      bytes: bytes,
      extension: safeExt,
    );
  }

  Future<String> _uploadAndGetPublicUrl({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String extension,
  }) async {
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _mimeTypeForExtension(extension),
          ),
        );
    final publicUrl = _client.storage.from(bucket).getPublicUrl(path);
    final cacheBuster = DateTime.now().millisecondsSinceEpoch;
    return '$publicUrl?v=$cacheBuster';
  }

  String _sanitizeExtension(String raw) {
    final normalized = raw.toLowerCase().replaceAll('.', '');
    return switch (normalized) {
      'png' => 'png',
      'webp' => 'webp',
      _ => 'jpg',
    };
  }

  String _mimeTypeForExtension(String ext) {
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }
}
