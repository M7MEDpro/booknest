import 'package:booknest/domain/models/public_reader_profile.dart';

/// Contract for loading publicly shared MyAnimeList-style reader profiles.
abstract interface class PublicProfileRepository {
  /// Fetches a public [PublicReaderProfile] by case-insensitive [username].
  ///
  /// Returns `null` when no matching public profile exists or visibility is off.
  Future<PublicReaderProfile?> fetchByUsername(String username);
}
