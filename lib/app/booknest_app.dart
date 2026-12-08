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

class _BookNestAppState extends ConsumerState<BookNestApp> {
  @override
  void initState() {
    super.initState();
    if (widget.autoInitializeSession) {
      Future.microtask(
        () => ref.read(authViewModelProvider.notifier).initialize(),
      );
    }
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
