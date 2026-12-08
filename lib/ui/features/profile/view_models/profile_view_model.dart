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
    this.profile,
    this.completedBooksCount = 0,
    this.isOffline = false,
    this.pendingSyncCount = 0,
  });

  /// Whether a profile mutation or upload is currently in progress.
  final bool isSaving;

  /// Latest confirmation or error message from profile operations.
  final String? statusMessage;

  /// Active [UserProfile] being edited.
  final UserProfile? profile;

  /// Total completed books determining the reader's [ReadingTierBadge].
  final int completedBooksCount;

  /// Whether the app is currently operating in offline fallback mode.
  final bool isOffline;

  /// Count of pending offline mutations queued for cloud synchronization.
  final int pendingSyncCount;

  /// Highest reading tier unlocked by the reader.
  ReadingTierBadge get earnedTier =>
      ReadingTierBadge.fromCompletedCount(completedBooksCount);

  /// Returns an updated copy of this [ProfileState].
  ProfileState copyWith({
    bool? isSaving,
    String? statusMessage,
    bool clearStatus = false,
    UserProfile? profile,
    int? completedBooksCount,
    bool? isOffline,
    int? pendingSyncCount,
  }) {
    return ProfileState(
      isSaving: isSaving ?? this.isSaving,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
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
    profile,
    completedBooksCount,
    isOffline,
    pendingSyncCount,
  ];
}

/// Riverpod ViewModel managing profile settings, reading goal, avatars, and sync.
class ProfileViewModel extends Notifier<ProfileState> {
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

  /// Updates the reader's [displayName], [annualGoal], and [themeMode].
  Future<void> savePreferences({
    required String displayName,
    required int annualGoal,
    required String themeMode,
  }) async {
    state = state.copyWith(isSaving: true, clearStatus: true);
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .updateProfile(
            displayName: displayName.trim().isEmpty
                ? 'Reader'
                : displayName.trim(),
            annualReadingGoal: annualGoal.clamp(1, 1000),
            themeMode: themeMode,
          );
      ref.read(authViewModelProvider.notifier).applyProfileUpdate(updated);
      state = state.copyWith(
        isSaving: false,
        profile: updated,
        statusMessage: 'Profile & reading goal updated.',
      );
      await ref.read(dashboardViewModelProvider.notifier).load();
      await ref.read(analyticsViewModelProvider.notifier).load();
    } catch (error) {
      state = state.copyWith(
        isSaving: false,
        statusMessage: 'Unable to save profile: $error',
      );
    }
  }

  /// Uploads raw avatar image [bytes] to Supabase Storage and updates profile.
  Future<void> uploadAvatar({
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    state = state.copyWith(isSaving: true, clearStatus: true);
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .uploadAvatar(bytes: bytes, fileExtension: fileExtension);
      ref.read(authViewModelProvider.notifier).applyProfileUpdate(updated);
      state = state.copyWith(
        isSaving: false,
        profile: updated,
        statusMessage: 'Profile avatar updated.',
      );
    } catch (error) {
      state = state.copyWith(
        isSaving: false,
        statusMessage: 'Avatar upload failed: $error',
      );
    }
  }

  /// Flushes pending offline mutations to the cloud backend.
  Future<void> syncPendingChanges() async {
    final uid = state.profile?.userId;
    if (uid == null) {
      return;
    }
    state = state.copyWith(isSaving: true);
    try {
      final bookRepo = ref.read(bookRepositoryProvider);
      final synced = await bookRepo.syncPendingChanges(uid);
      state = state.copyWith(
        isSaving: false,
        isOffline: bookRepo.isOffline,
        pendingSyncCount: bookRepo.pendingSyncCount,
        statusMessage: synced > 0
            ? 'Synced $synced offline changes to cloud.'
            : 'All reading data is up to date.',
      );
      await ref.read(dashboardViewModelProvider.notifier).load();
      await ref.read(libraryViewModelProvider.notifier).loadLibrary();
      await ref.read(analyticsViewModelProvider.notifier).load();
    } finally {
      state = state.copyWith(isSaving: false);
    }
  }

  /// Signs out the current reader.
  Future<void> signOut() => ref.read(authViewModelProvider.notifier).signOut();
}
