import 'dart:async';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/app/router/app_router.dart';
import 'package:booknest/ui/core/theme/booknest_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Root BookNest application widget configured with Riverpod, ScreenUtil, and GoRouter.
class BookNestApp extends ConsumerStatefulWidget {
  /// Creates the root [BookNestApp].
  const BookNestApp({super.key, this.autoInitializeSession = true});

  /// Whether startup should automatically validate and hydrate the auth session.
  final bool autoInitializeSession;

  @override
  ConsumerState<BookNestApp> createState() => _BookNestAppState();
}

class _BookNestAppState extends ConsumerState<BookNestApp>
    with WidgetsBindingObserver {
  Timer? _autoSyncTimer;
  bool _syncInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.autoInitializeSession) {
      Future.microtask(() async {
        await ref.read(authViewModelProvider.notifier).initialize();
        await _flushPendingSyncIfNeeded();
      });
      _autoSyncTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => unawaited(_flushPendingSyncIfNeeded()),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_flushPendingSyncIfNeeded());
    }
  }

  Future<void> _flushPendingSyncIfNeeded() async {
    if (_syncInFlight || !mounted) {
      return;
    }
    final userId = ref.read(authViewModelProvider).currentUser?.userId;
    if (userId == null || userId.isEmpty) {
      return;
    }
    final bookRepo = ref.read(bookRepositoryProvider);
    if (bookRepo.pendingSyncCount == 0 && !bookRepo.isOffline) {
      return;
    }
    _syncInFlight = true;
    try {
      final synced = await bookRepo.syncPendingChanges(userId);
      if (synced > 0 && mounted) {
        await ref.read(dashboardViewModelProvider.notifier).load();
        await ref.read(libraryViewModelProvider.notifier).loadLibrary();
        await ref.read(analyticsViewModelProvider.notifier).load();
        await ref.read(profileViewModelProvider.notifier).load();
      }
    } catch (_) {
      // Remain silently offline in local Hive cache until connectivity returns.
    } finally {
      _syncInFlight = false;
    }
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(
      authViewModelProvider.select((state) => state.themeMode),
    );

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      fontSizeResolver: (fontSize, instance) {
        final factor = instance.scaleText.clamp(0.92, 1.15);
        return fontSize.toDouble() * factor;
      },
      builder: (_, _) {
        return MaterialApp.router(
          title: 'BookNest',
          debugShowCheckedModeBanner: false,
          theme: BookNestTheme.light(),
          darkTheme: BookNestTheme.dark(),
          themeMode: themeMode,
          routerConfig: router,
        );
      },
    );
  }
}
