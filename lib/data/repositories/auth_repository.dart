import 'dart:typed_data';

import 'package:booknest/domain/models/user_profile.dart';

/// Contract for user authentication, session inspection, and profile management.
abstract interface class AuthRepository {
  /// Stream emitting the current [UserProfile] when authentication state changes.
  Stream<UserProfile?> get authStateChanges;

  /// Currently authenticated [UserProfile], or `null` when signed out.
  UserProfile? get currentUser;

  /// Whether an active, non-expired JWT session is currently available.
  Future<bool> hasValidSession();

  /// Registers a new reader account and returns the provisioned [UserProfile].
  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String displayName,
    int annualReadingGoal = 24,
  });

  /// Signs an existing reader in with [email] and [password].
  Future<UserProfile> signIn({
    required String email,
    required String password,
  });

  /// Resends the signup confirmation email to [email].
  Future<void> resendConfirmationEmail(String email) async {}

  /// Signs out the current reader and clears local session state.
  Future<void> signOut();

  /// Fetches the latest [UserProfile] from remote storage or local cache.
  Future<UserProfile?> fetchProfile();

  /// Updates the reader's [annualGoal] target.
  Future<UserProfile> updateGoal(int annualGoal);

  /// Restores or creates a local-only offline reader session stored in Hive.
  Future<UserProfile> startOfflineSession({
    String displayName = 'Offline Reader',
  });

  /// Updates profile display preferences and public handle settings.
  Future<UserProfile> updateProfile({
    String? displayName,
    int? annualReadingGoal,
    String? avatarUrl,
    String? themeMode,
    String? username,
    String? bio,
    bool? isPublic,
  });

  /// Uploads raw avatar [bytes] and returns the updated [UserProfile].
  Future<UserProfile> uploadAvatar({
    required Uint8List bytes,
    required String fileExtension,
  });
}
