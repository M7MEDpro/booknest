import 'dart:async';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable UI state exposed by [AuthViewModel].
class AuthState extends Equatable {
  /// Creates an [AuthState].
  const AuthState({
    this.currentUser,
    this.isLoading = false,
    this.isInitializing = false,
    this.errorMessage,
    this.infoMessage,
    this.pendingConfirmationEmail,
    this.themeMode = ThemeMode.system,
  });

  /// Currently authenticated [UserProfile], or `null` when signed out.
  final UserProfile? currentUser;

  /// Whether an authentication request is currently executing.
  final bool isLoading;

  /// Whether startup session resolution is still checking local/cloud auth state.
  final bool isInitializing;

  /// Latest user-facing authentication error, or `null` when clean.
  final String? errorMessage;

  /// Informational confirmation message (such as verification email sent).
  final String? infoMessage;

  /// Email awaiting signup confirmation, enabling a resend action.
  final String? pendingConfirmationEmail;

  /// Active theme preference synchronized with [currentUser].
  final ThemeMode themeMode;

  /// Whether a reader is currently signed in.
  bool get isAuthenticated => currentUser != null;

  /// Returns an updated copy of this [AuthState].
  AuthState copyWith({
    UserProfile? currentUser,
    bool clearUser = false,
    bool? isLoading,
    bool? isInitializing,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
    String? pendingConfirmationEmail,
    bool clearPendingEmail = false,
    ThemeMode? themeMode,
  }) {
    return AuthState(
      currentUser: clearUser ? null : (currentUser ?? this.currentUser),
      isLoading: isLoading ?? this.isLoading,
      isInitializing: isInitializing ?? this.isInitializing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      pendingConfirmationEmail: clearPendingEmail
          ? null
          : (pendingConfirmationEmail ?? this.pendingConfirmationEmail),
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  List<Object?> get props => [
    currentUser,
    isLoading,
    isInitializing,
    errorMessage,
    infoMessage,
    pendingConfirmationEmail,
    themeMode,
  ];
}

/// Riverpod ViewModel managing reader authentication state and theme mode.
class AuthViewModel extends Notifier<AuthState> {
  StreamSubscription<UserProfile?>? _subscription;

  @override
  AuthState build() {
    final repo = ref.watch(authRepositoryProvider);
    final realtime = ref.watch(realtimeSyncServiceProvider);
    final initialUser = repo.currentUser;

    _subscription?.cancel();
    _subscription = repo.authStateChanges.listen((profile) {
      if (profile != null && realtime != null) {
        unawaited(realtime.subscribeForUser(profile.userId));
      } else if (profile == null && realtime != null) {
        unawaited(realtime.unsubscribe());
      }
      state = state.copyWith(
        currentUser: profile,
        clearUser: profile == null,
        themeMode: profile != null
            ? _parseThemeMode(profile.themeMode)
            : state.themeMode,
      );
    });
    ref.onDispose(() => _subscription?.cancel());

    if (initialUser != null && realtime != null) {
      unawaited(realtime.subscribeForUser(initialUser.userId));
    }

    return AuthState(
      currentUser: initialUser,
      themeMode: _parseThemeMode(initialUser?.themeMode),
    );
  }

  /// Refreshes the active session profile on startup without flashing `/login`.
  Future<void> initialize() async {
    final repo = ref.read(authRepositoryProvider);
    final hadPrehydratedUser = state.currentUser != null;
    state = state.copyWith(
      isLoading: !hadPrehydratedUser,
      isInitializing: !hadPrehydratedUser,
      clearError: true,
    );
    try {
      await ref.read(fullyOfflineModeProvider.notifier).load();
      final hasSession = await repo.hasValidSession();
      if (hasSession) {
        final profile = await repo.fetchProfile();
        state = state.copyWith(
          currentUser: profile,
          clearUser: profile == null,
          themeMode: _parseThemeMode(profile?.themeMode),
        );
      } else {
        state = state.copyWith(clearUser: true);
      }
    } finally {
      state = state.copyWith(isLoading: false, isInitializing: false);
    }
  }

  /// Starts or resumes a 100% local Hive offline session without cloud auth.
  Future<bool> continueOffline({String displayName = 'Offline Reader'}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(fullyOfflineModeProvider.notifier).setEnabled(true);
      final realtime = ref.read(realtimeSyncServiceProvider);
      if (realtime != null) {
        await realtime.unsubscribe();
      }
      final profile = await ref
          .read(authRepositoryProvider)
          .startOfflineSession(displayName: displayName);
      state = state.copyWith(
        currentUser: profile,
        themeMode: _parseThemeMode(profile.themeMode),
        isLoading: false,
      );
      return true;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to open offline session: $error',
      );
      return false;
    }
  }

  /// Signs in an existing reader with [email] and [password].
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || !email.contains('@')) {
      state = state.copyWith(
        errorMessage: 'Please enter a valid email address.',
      );
      return false;
    }
    if (password.length < 6) {
      state = state.copyWith(
        errorMessage: 'Password must be at least 6 characters.',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearInfo: true,
      clearPendingEmail: true,
    );
    try {
      final profile = await ref
          .read(authRepositoryProvider)
          .signIn(email: email, password: password);
      state = state.copyWith(
        currentUser: profile,
        themeMode: _parseThemeMode(profile.themeMode),
        isLoading: false,
      );
      return true;
    } on AppAuthException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Sign in failed: $error',
      );
      return false;
    }
  }

  /// Registers a new reader account with [displayName] and [annualGoal].
  Future<bool> signUp({
    required String email,
    required String password,
    required String displayName,
    required int annualGoal,
  }) async {
    if (displayName.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Please enter your display name.');
      return false;
    }
    if (email.trim().isEmpty || !email.contains('@')) {
      state = state.copyWith(
        errorMessage: 'Please enter a valid email address.',
      );
      return false;
    }
    if (password.length < 6) {
      state = state.copyWith(
        errorMessage: 'Password must be at least 6 characters.',
      );
      return false;
    }
    if (annualGoal <= 0 || annualGoal > 1000) {
      state = state.copyWith(
        errorMessage: 'Annual reading goal must be between 1 and 1000.',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearInfo: true,
      clearPendingEmail: true,
    );
    try {
      final profile = await ref
          .read(authRepositoryProvider)
          .signUp(
            email: email,
            password: password,
            displayName: displayName,
            annualReadingGoal: annualGoal,
          );
      state = state.copyWith(
        currentUser: profile,
        themeMode: _parseThemeMode(profile.themeMode),
        isLoading: false,
      );
      return true;
    } on EmailConfirmationRequiredException catch (error) {
      state = state.copyWith(
        isLoading: false,
        infoMessage: error.message,
        pendingConfirmationEmail: error.email,
        clearError: true,
      );
      return false;
    } on AppAuthException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Registration failed: $error',
      );
      return false;
    }
  }

  /// Resends the email confirmation link for [AuthState.pendingConfirmationEmail].
  Future<bool> resendConfirmationEmail() async {
    final email = state.pendingConfirmationEmail;
    if (email == null || email.trim().isEmpty) {
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).resendConfirmationEmail(email);
      state = state.copyWith(
        isLoading: false,
        infoMessage:
            'Confirmation email re-sent to $email. Check your inbox and spam folder.',
      );
      return true;
    } on AppAuthException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
      return false;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to resend confirmation email: $error',
      );
      return false;
    }
  }

  /// Applies an updated [UserProfile] and syncs active theme mode.
  void applyProfileUpdate(UserProfile profile) {
    state = state.copyWith(
      currentUser: profile,
      themeMode: _parseThemeMode(profile.themeMode),
    );
  }

  /// Clears any active authentication error or info banner.
  void clearError() {
    if (state.errorMessage != null ||
        state.infoMessage != null ||
        state.pendingConfirmationEmail != null) {
      state = state.copyWith(
        clearError: true,
        clearInfo: true,
        clearPendingEmail: true,
      );
    }
  }

  /// Signs out the current reader and clears local session state.
  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    try {
      await ref.read(authRepositoryProvider).signOut();
      state = state.copyWith(
        clearUser: true,
        clearError: true,
        clearInfo: true,
        clearPendingEmail: true,
      );
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  ThemeMode _parseThemeMode(String? mode) {
    return switch (mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }
}
