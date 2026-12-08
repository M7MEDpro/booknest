import 'dart:async';
import 'dart:typed_data';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable UI state exposed by [ProfileViewModel].
class ProfileState extends Equatable {
  /// Creates a [ProfileState].
  const ProfileState({
    this.isSaving = false,
    this.statusMessage,
    this.isError = false,
    this.profile,
    this.completedBooksCount = 0,
    this.isOffline = false,
    this.pendingSyncCount = 0,
  });

  /// Whether a profile mutation or upload is currently in progress.
  final bool isSaving;

  /// Latest confirmation or error message from profile operations.
  final String? statusMessage;

  /// Whether [statusMessage] describes an error condition.
  final bool isError;

  /// Active [UserProfile] being edited.
  final UserProfile? profile;

  /// Total completed books determining the reader's [ReadingTierBadge].
  final int completedBooksCount;

  /// Whether the app is currently operating against local cache.
  final bool isOffline;

  /// Count of pending mutations awaiting background replay.
  final int pendingSyncCount;

  /// Highest reading tier unlocked by the reader.
  ReadingTierBadge get earnedTier =>
      ReadingTierBadge.fromCompletedCount(completedBooksCount);

  /// Returns an updated copy of this [ProfileState].
  ProfileState copyWith({
    bool? isSaving,
    String? statusMessage,
    bool clearStatus = false,
    bool? isError,
    UserProfile? profile,
    int? completedBooksCount,
    bool? isOffline,
    int? pendingSyncCount,
  }) {
    return ProfileState(
      isSaving: isSaving ?? this.isSaving,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      isError: isError ?? this.isError,
      profile: profile ?? this.profile,
      completedBooksCount: completedBooksCount ?? this.completedBooksCount,
      isOffline: isOffline ?? this.isOffline,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
    );
  }

  @override
  List<Object?> get props => [
    isSaving,
    statusMessage,
    isError,
    profile,
    completedBooksCount,
    isOffline,
    pendingSyncCount,
  ];
}

/// Riverpod ViewModel managing reader Settings, profile handle, goal, theme, and backups.
class ProfileViewModel extends Notifier<ProfileState> {
  static final RegExp _handlePattern = RegExp(r'^[a-z0-9][a-z0-9_-]{2,31}$');

  @override
  ProfileState build() {
    final userId = ref.watch(
      authViewModelProvider.select((s) => s.currentUser?.userId),
    );
    ref.listen(authViewModelProvider, (_, next) {
      if (next.currentUser != null && next.currentUser!.userId == userId) {
        state = state.copyWith(profile: next.currentUser);
      }
    });
    return ProfileState(profile: ref.read(authViewModelProvider).currentUser);
  }

  /// Normalizes a typed handle by trimming spaces, stripping leading `@`, and lowercasing.
  static String normalizeHandle(String raw) {
    return raw.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
  }

  /// Validates [handle]; returns `true` for valid slugs or empty handle.
  static bool isValidHandle(String handle) {
    final clean = normalizeHandle(handle);
    return clean.isEmpty || _handlePattern.hasMatch(clean);
  }

  /// Loads the latest reader profile and completed book count.
  Future<void> load() async {
    final authRepo = ref.read(authRepositoryProvider);
    final user =
        ref.read(authViewModelProvider).currentUser ?? authRepo.currentUser;
    if (user == null) {
      return;
    }

    final bookRepo = ref.read(bookRepositoryProvider);
    final profile = await authRepo.fetchProfile() ?? user;
    final books = await bookRepo.fetchUserBooks(user.userId);
    final completed = books
        .where((b) => b.shelfStatus == ShelfStatus.completed)
        .length;

    state = state.copyWith(
      profile: profile,
      completedBooksCount: completed,
      isOffline: bookRepo.isOffline,
      pendingSyncCount: bookRepo.pendingSyncCount,
    );
  }

  /// Updates display preferences, goal, theme, and MAL-style public profile settings.
  Future<bool> savePreferences({
    required String displayName,
    required int annualGoal,
    required String themeMode,
    String? username,
    String? bio,
    bool? isPublic,
  }) async {
    final cleanedHandle = username == null ? null : normalizeHandle(username);
    if (cleanedHandle != null &&
        cleanedHandle.isNotEmpty &&
        !_handlePattern.hasMatch(cleanedHandle)) {
      state = state.copyWith(
        isSaving: false,
        isError: true,
        statusMessage:
            'Username must be 3–32 lowercase letters, numbers, hyphens, or underscores.',
      );
      return false;
    }
    if (annualGoal < 1 || annualGoal > 1000) {
      state = state.copyWith(
        isSaving: false,
        isError: true,
        statusMessage: 'Annual goal must be between 1 and 1000 books.',
      );
      return false;
    }

    state = state.copyWith(isSaving: true, clearStatus: true, isError: false);
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .updateProfile(
            displayName: displayName.trim().isEmpty
                ? 'Reader'
                : displayName.trim(),
            annualReadingGoal: annualGoal.clamp(1, 1000),
            themeMode: themeMode,
            username: cleanedHandle,
            bio: bio?.trim(),
            isPublic: isPublic,
          );
      ref.read(authViewModelProvider.notifier).applyProfileUpdate(updated);
      state = state.copyWith(
        isSaving: false,
        isError: false,
        profile: updated,
        statusMessage: 'Profile & reading goal updated.',
      );
      await ref.read(dashboardViewModelProvider.notifier).load();
      await ref.read(analyticsViewModelProvider.notifier).load();
      return true;
    } catch (error) {
      final cleanMsg = error
          .toString()
          .replaceFirst('AppAuthException: ', '')
          .replaceFirst('Exception: ', '');
      state = state.copyWith(
        isSaving: false,
        isError: true,
        statusMessage: cleanMsg,
      );
      return false;
    }
  }

  /// Applies and persists the theme selection immediately when toggled in Settings.
  Future<void> updateThemeImmediately(String themeMode) async {
    final current =
        state.profile ?? ref.read(authViewModelProvider).currentUser;
    if (current == null) {
      return;
    }
    final optimistic = current.copyWith(themeMode: themeMode);
    ref.read(authViewModelProvider.notifier).applyProfileUpdate(optimistic);
    state = state.copyWith(
      profile: optimistic,
      clearStatus: true,
      isError: false,
    );
    unawaited(
      ref.read(authRepositoryProvider).updateProfile(themeMode: themeMode),
    );
  }

  /// Exports all cached Hive data for the active reader as a JSON backup map + optional file path.
  Future<({Map<String, dynamic> payload, String? filePath})>
  exportBackup() async {
    final uid =
        state.profile?.userId ??
        ref.read(authViewModelProvider).currentUser?.userId ??
        'offline-local-reader';
    final payload = await ref
        .read(localCacheServiceProvider)
        .exportUserBackup(uid);
    final filePath = await ref
        .read(localBackupFileServiceProvider)
        .saveBackupFile(payload);
    state = state.copyWith(
      isError: false,
      statusMessage: filePath != null
          ? 'Backup exported to $filePath'
          : 'Backup JSON prepared for export.',
    );
    return (payload: payload, filePath: filePath);
  }

  /// Imports a parsed JSON [backup] map into local Hive storage and refreshes state.
  Future<int> importBackup(Map<String, dynamic> backup) async {
    final uid =
        state.profile?.userId ??
        ref.read(authViewModelProvider).currentUser?.userId ??
        'offline-local-reader';
    state = state.copyWith(isSaving: true, clearStatus: true, isError: false);
    try {
      final count = await ref
          .read(localCacheServiceProvider)
          .importUserBackup(uid, backup);
      final restoredProfile = await ref
          .read(localCacheServiceProvider)
          .getProfile(uid);
      if (restoredProfile != null) {
        ref
            .read(authViewModelProvider.notifier)
            .applyProfileUpdate(restoredProfile);
      }
      await load();
      await ref.read(dashboardViewModelProvider.notifier).load();
      await ref.read(libraryViewModelProvider.notifier).loadLibrary();
      await ref.read(analyticsViewModelProvider.notifier).load();
      state = state.copyWith(
        isSaving: false,
        isError: false,
        statusMessage: 'Imported $count books into your library.',
      );
      return count;
    } catch (error) {
      state = state.copyWith(
        isSaving: false,
        isError: true,
        statusMessage: 'Import failed: $error',
      );
      rethrow;
    }
  }

  /// Uploads raw avatar image [bytes] to Supabase Storage and updates profile.
  Future<void> uploadAvatar({
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    state = state.copyWith(isSaving: true, clearStatus: true, isError: false);
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .uploadAvatar(bytes: bytes, fileExtension: fileExtension);
      ref.read(authViewModelProvider.notifier).applyProfileUpdate(updated);
      state = state.copyWith(
        isSaving: false,
        isError: false,
        profile: updated,
        statusMessage: 'Profile avatar updated.',
      );
    } catch (error) {
      state = state.copyWith(
        isSaving: false,
        isError: true,
        statusMessage: 'Avatar upload failed: $error',
      );
    }
  }

  /// Flushes queued changes in the background cleanly.
  Future<void> syncPendingChanges() async {
    final uid = state.profile?.userId;
    if (uid == null) {
      return;
    }
    try {
      final bookRepo = ref.read(bookRepositoryProvider);
      final synced = await bookRepo.syncPendingChanges(uid);
      state = state.copyWith(
        isOffline: bookRepo.isOffline,
        pendingSyncCount: bookRepo.pendingSyncCount,
      );
      if (synced > 0) {
        await ref.read(dashboardViewModelProvider.notifier).load();
        await ref.read(libraryViewModelProvider.notifier).loadLibrary();
        await ref.read(analyticsViewModelProvider.notifier).load();
      }
    } catch (_) {
      // Remain silently offline until connectivity returns.
    }
  }

  /// Signs out the current reader.
  Future<void> signOut() => ref.read(authViewModelProvider.notifier).signOut();
}
