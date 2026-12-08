import 'dart:async';

import 'package:booknest/data/repositories/auth_repository.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/data/services/local_cache_service.dart';
import 'package:booknest/data/services/storage_service.dart';
import 'package:booknest/data/services/supabase_config.dart';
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
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid() {
    _authSubscription = _client.auth.onAuthStateChange.listen((state) async {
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
  final Uuid _uuid;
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
    final session = _client.auth.currentSession;
    if (session == null) {
      return false;
    }
    if (session.isExpired) {
      try {
        final refreshed = await _client.auth.refreshSession();
        return refreshed.session != null && !refreshed.session!.isExpired;
      } catch (_) {
        return false;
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
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: kIsWeb ? null : SupabaseConfig.authRedirectUrl,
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
      if (response.session == null) {
        throw const AppAuthException(
          'Account created. Please confirm your email address, then sign in.',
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
      _currentUser = profile;
      _authController.add(profile);
      return profile;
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
      _currentUser = profile;
      _authController.add(profile);
      return profile;
    } on AuthException catch (error) {
      throw AppAuthException(error.message);
    }
  }

  @override
  Future<void> signOut() async {
    final uid = _client.auth.currentUser?.id;
    try {
      await _client.auth.signOut();
    } finally {
      _currentUser = null;
      if (uid != null) {
        await _cacheService.clearUserCache(uid);
      }
      if (!_authController.isClosed) {
        _authController.add(null);
      }
    }
  }

  @override
  Future<UserProfile?> fetchProfile() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) {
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
        _currentUser = fallback;
        return fallback;
      }
      final profile = UserProfile.fromJson(row);
      await _cacheService.saveProfile(profile);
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
  }) async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) {
      throw const AppAuthException('No active user session.');
    }
    final existing = _currentUser ?? await fetchProfile();
    final updated =
        (existing ??
                UserProfile(
                  userId: authUser.id,
                  email: authUser.email ?? '',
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
            );

    await _cacheService.saveProfile(updated);
    _currentUser = updated;
    if (!_authController.isClosed) {
      _authController.add(updated);
    }

    try {
      await _client
          .from('profiles')
          .update({
            'display_name': updated.displayName,
            'annual_reading_goal': updated.annualReadingGoal,
            'avatar_url': updated.avatarUrl,
            'theme_mode': updated.themeMode,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', authUser.id);
    } catch (_) {
      await _cacheService.enqueueSyncOperation(
        PendingSyncOperation(
          id: _uuid.v4(),
          userId: authUser.id,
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
