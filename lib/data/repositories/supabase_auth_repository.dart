import 'dart:async';

import 'package:booknest/data/repositories/auth_repository.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/data/services/storage_service.dart';
import 'package:booknest/data/services/supabase_config.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Supabase GoTrue and PostgreSQL implementation of [AuthRepository].
class SupabaseAuthRepository implements AuthRepository {
  /// Creates a [SupabaseAuthRepository].
  SupabaseAuthRepository({
    required this._client,
    required this._cacheService,
    required this._storageService,
    bool Function()? isFullyOfflineMode,
    UserProfile? initialUser,
    Uuid? uuid,
  }) : _isFullyOfflineMode = isFullyOfflineMode ?? (() => false),
       _currentUser = initialUser,
       _uuid = uuid ?? const Uuid() {
    _authSubscription = _client.auth.onAuthStateChange.listen((state) async {
      if (_isFullyOfflineMode()) {
        return;
      }
      final session = state.session;
      if (session == null) {
        _currentUser = null;
        if (!_authController.isClosed) {
          _authController.add(null);
        }
        return;
      }
      final profile = await fetchProfile();
      if (!_authController.isClosed) {
        _authController.add(profile);
      }
    });
  }

  final SupabaseClient _client;
  final LocalCacheService _cacheService;
  final StorageService _storageService;
  final bool Function() _isFullyOfflineMode;
  final Uuid _uuid;
  static const String _offlineDefaultUserId = 'offline-local-reader';
  final StreamController<UserProfile?> _authController =
      StreamController<UserProfile?>.broadcast();
  StreamSubscription<AuthState>? _authSubscription;

  UserProfile? _currentUser;

  @override
  Stream<UserProfile?> get authStateChanges => _authController.stream;

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  Future<bool> hasValidSession() async {
    if (_isFullyOfflineMode()) {
      final savedId = await _cacheService.getActiveUserId();
      if (savedId != null &&
          (await _cacheService.getProfile(savedId)) != null) {
        return true;
      }
      return _currentUser != null;
    }

    final session = _client.auth.currentSession;
    if (session == null) {
      final savedId = await _cacheService.getActiveUserId();
      if (savedId != null &&
          (await _cacheService.getProfile(savedId)) != null) {
        return true;
      }
      return false;
    }
    if (session.isExpired) {
      try {
        final refreshed = await _client.auth.refreshSession();
        return refreshed.session != null && !refreshed.session!.isExpired;
      } catch (_) {
        final savedProfile = await _cacheService.getProfile(session.user.id);
        return savedProfile != null;
      }
    }
    return true;
  }

  @override
  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String displayName,
    int annualReadingGoal = 24,
  }) async {
    try {
      final redirectTo = kIsWeb
          ? '${Uri.base.origin}/login'
          : SupabaseConfig.authRedirectUrl;
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: redirectTo,
        data: {
          'display_name': displayName.trim(),
          'annual_reading_goal': annualReadingGoal,
        },
      );
      final user = response.user;
      if (user == null) {
        throw const AppAuthException(
          'Unable to create account. Please verify your details.',
        );
      }
      if (user.identities != null && user.identities!.isEmpty) {
        throw const AppAuthException(
          'An account with this email already exists. Please sign in instead.',
        );
      }
      if (response.session == null) {
        throw EmailConfirmationRequiredException(
          email: email.trim(),
          message:
              'Account created! Check ${email.trim()} for your confirmation link, then sign in.',
        );
      }

      final profile = UserProfile(
        userId: user.id,
        email: user.email ?? email.trim(),
        displayName: displayName.trim(),
        annualReadingGoal: annualReadingGoal,
        avatarUrl: '',
        themeMode: 'system',
        createdAt: DateTime.now().toUtc(),
      );
      await _cacheService.saveProfile(profile);
      await _cacheService.setActiveUserId(profile.userId);
      _currentUser = profile;
      _authController.add(profile);
      return profile;
    } on AuthException catch (error) {
      throw AppAuthException(error.message);
    }
  }

  @override
  Future<void> resendConfirmationEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      throw const AppAuthException('Please enter a valid email address.');
    }
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: trimmed,
        emailRedirectTo: kIsWeb
            ? '${Uri.base.origin}/login'
            : SupabaseConfig.authRedirectUrl,
      );
    } on AuthException catch (error) {
      throw AppAuthException(error.message);
    }
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null || response.session == null) {
        throw const AppAuthException('Invalid email or password.');
      }
      final profile =
          await fetchProfile() ??
          UserProfile(
            userId: user.id,
            email: user.email ?? email.trim(),
            displayName:
                (user.userMetadata?['display_name'] as String?) ?? 'Reader',
            annualReadingGoal: 24,
            avatarUrl: '',
            themeMode: 'system',
            createdAt: DateTime.now().toUtc(),
          );
      await _cacheService.saveProfile(profile);
      await _cacheService.setActiveUserId(profile.userId);
      _currentUser = profile;
      _authController.add(profile);
      return profile;
    } on AuthException catch (error) {
      throw AppAuthException(error.message);
    }
  }

  @override
  Future<UserProfile> startOfflineSession({
    String displayName = 'Offline Reader',
  }) async {
    await _cacheService.setFullyOfflineMode(true);
    final savedId = await _cacheService.getActiveUserId();
    final targetId = (savedId != null && savedId.isNotEmpty)
        ? savedId
        : _offlineDefaultUserId;

    var profile = await _cacheService.getProfile(targetId);
    if (profile == null) {
      profile = UserProfile(
        userId: targetId,
        email: 'offline@local.device',
        displayName: displayName.trim().isEmpty
            ? 'Offline Reader'
            : displayName.trim(),
        annualReadingGoal: 24,
        avatarUrl: '',
        themeMode: 'system',
        username: 'local-reader',
        bio: '',
        isPublic: false,
        createdAt: DateTime.now().toUtc(),
      );
      await _cacheService.saveProfile(profile);
    }

    final existingShelves = await _cacheService.getShelves(targetId);
    if (existingShelves.isEmpty) {
      await _cacheService.replaceShelves(targetId, [
        Shelf(
          shelfId: '$targetId-reading',
          userId: targetId,
          shelfName: ShelfStatus.currentlyReading.displayLabel,
          isDefault: true,
          systemStatus: ShelfStatus.currentlyReading,
          sortOrder: 1,
          bookCount: 0,
        ),
        Shelf(
          shelfId: '$targetId-want',
          userId: targetId,
          shelfName: ShelfStatus.wantToRead.displayLabel,
          isDefault: true,
          systemStatus: ShelfStatus.wantToRead,
          sortOrder: 2,
          bookCount: 0,
        ),
        Shelf(
          shelfId: '$targetId-completed',
          userId: targetId,
          shelfName: ShelfStatus.completed.displayLabel,
          isDefault: true,
          systemStatus: ShelfStatus.completed,
          sortOrder: 3,
          bookCount: 0,
        ),
      ]);
    }

    await _cacheService.setActiveUserId(profile.userId);
    _currentUser = profile;
    if (!_authController.isClosed) {
      _authController.add(profile);
    }
    return profile;
  }

  @override
  Future<void> signOut() async {
    final uid = _client.auth.currentUser?.id ?? _currentUser?.userId;
    final offlineOnly = _isFullyOfflineMode();
    try {
      if (!offlineOnly) {
        await _client.auth.signOut();
      }
    } finally {
      _currentUser = null;
      await _cacheService.setActiveUserId(null);
      if (!offlineOnly && uid != null) {
        await _cacheService.clearUserCache(uid);
      }
      if (!_authController.isClosed) {
        _authController.add(null);
      }
    }
  }

  @override
  Future<UserProfile?> fetchProfile() async {
    if (_isFullyOfflineMode()) {
      final savedId =
          _currentUser?.userId ?? await _cacheService.getActiveUserId();
      if (savedId == null) {
        return _currentUser;
      }
      final cached = await _cacheService.getProfile(savedId);
      if (cached != null) {
        _currentUser = cached;
        return cached;
      }
      return startOfflineSession();
    }

    final authUser = _client.auth.currentUser;
    if (authUser == null) {
      final savedId = await _cacheService.getActiveUserId();
      if (savedId != null) {
        final cached = await _cacheService.getProfile(savedId);
        if (cached != null) {
          _currentUser = cached;
          return cached;
        }
      }
      _currentUser = null;
      return null;
    }
    try {
      final row = await _client
          .from('profiles')
          .select()
          .eq('id', authUser.id)
          .maybeSingle();
      if (row == null) {
        final fallback = UserProfile(
          userId: authUser.id,
          email: authUser.email ?? '',
          displayName:
              (authUser.userMetadata?['display_name'] as String?) ?? 'Reader',
          annualReadingGoal: 24,
          avatarUrl: '',
          themeMode: 'system',
          createdAt: DateTime.now().toUtc(),
        );
        await _client.from('profiles').upsert(fallback.toJson());
        await _cacheService.saveProfile(fallback);
        await _cacheService.setActiveUserId(fallback.userId);
        _currentUser = fallback;
        return fallback;
      }
      final profile = UserProfile.fromJson(row);
      await _cacheService.saveProfile(profile);
      await _cacheService.setActiveUserId(profile.userId);
      _currentUser = profile;
      return profile;
    } catch (_) {
      final cached = await _cacheService.getProfile(authUser.id);
      _currentUser = cached;
      return cached;
    }
  }

  @override
  Future<UserProfile> updateGoal(int annualGoal) {
    return updateProfile(annualReadingGoal: annualGoal);
  }

  @override
  Future<UserProfile> updateProfile({
    String? displayName,
    int? annualReadingGoal,
    String? avatarUrl,
    String? themeMode,
    String? username,
    String? bio,
    bool? isPublic,
  }) async {
    final offlineOnly = _isFullyOfflineMode();
    final activeId = offlineOnly
        ? (_currentUser?.userId ?? await _cacheService.getActiveUserId())
        : (_client.auth.currentUser?.id ??
              _currentUser?.userId ??
              await _cacheService.getActiveUserId());
    if (activeId == null) {
      throw const AppAuthException('No active user session.');
    }
    final existing = _currentUser ?? await fetchProfile();
    final cleanedUsername = username
        ?.trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .toLowerCase();
    if (cleanedUsername != null &&
        cleanedUsername.isNotEmpty &&
        !RegExp(r'^[a-z0-9][a-z0-9_-]{2,31}$').hasMatch(cleanedUsername)) {
      throw const AppAuthException(
        'Username must be 3–32 lowercase letters, numbers, hyphens, or underscores.',
      );
    }
    final updated =
        (existing ??
                UserProfile(
                  userId: activeId,
                  email: _client.auth.currentUser?.email ?? '',
                  displayName: 'Reader',
                  annualReadingGoal: 24,
                  avatarUrl: '',
                  themeMode: 'system',
                  createdAt: DateTime.now().toUtc(),
                ))
            .copyWith(
              displayName: displayName,
              annualReadingGoal: annualReadingGoal,
              avatarUrl: avatarUrl,
              themeMode: themeMode,
              username: cleanedUsername != null && cleanedUsername.isEmpty
                  ? null
                  : cleanedUsername,
              bio: bio,
              isPublic: isPublic,
            );

    await _cacheService.saveProfile(updated);
    await _cacheService.setActiveUserId(updated.userId);
    _currentUser = updated;
    if (!_authController.isClosed) {
      _authController.add(updated);
    }

    if (offlineOnly || _client.auth.currentUser == null) {
      return updated;
    }

    try {
      final payload = <String, dynamic>{
        'display_name': updated.displayName,
        'annual_reading_goal': updated.annualReadingGoal,
        'avatar_url': updated.avatarUrl,
        'theme_mode': updated.themeMode,
        'bio': updated.bio,
        'is_public': updated.isPublic,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (updated.username.isNotEmpty) {
        payload['username'] = updated.username;
      }
      await _client.from('profiles').update(payload).eq('id', activeId);
    } on PostgrestException catch (error) {
      if (error.message.toLowerCase().contains('username')) {
        throw const AppAuthException(
          'Username must be 3–32 lowercase letters, numbers, hyphens, or underscores and not taken.',
        );
      }
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: _uuid.v4(),
          userId: activeId,
          entityType: SyncEntityType.profile,
          operation: 'update',
          payload: updated.toJson(),
          createdAt: DateTime.now().toUtc(),
        ),
      );
    } catch (_) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: _uuid.v4(),
          userId: activeId,
          entityType: SyncEntityType.profile,
          operation: 'update',
          payload: updated.toJson(),
          createdAt: DateTime.now().toUtc(),
        ),
      );
    }

    return updated;
  }

  @override
  Future<UserProfile> uploadAvatar({
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) {
      throw const AppAuthException('No active user session.');
    }
    final publicUrl = await _storageService.uploadAvatar(
      userId: authUser.id,
      bytes: bytes,
      fileExtension: fileExtension,
    );
    return updateProfile(avatarUrl: publicUrl);
  }

  /// Releases auth state stream resources.
  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _authController.close();
  }
}
