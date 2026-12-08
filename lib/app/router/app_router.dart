import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/floating_glass_nav_bar.dart';
import 'package:booknest/ui/features/analytics/views/analytics_view.dart';
import 'package:booknest/ui/features/auth/view_models/auth_view_model.dart';
import 'package:booknest/ui/features/auth/views/login_view.dart';
import 'package:booknest/ui/features/auth/views/register_view.dart';
import 'package:booknest/ui/features/book_details/views/book_details_view.dart';
import 'package:booknest/ui/features/dashboard/views/dashboard_view.dart';
import 'package:booknest/ui/features/library/views/add_edit_book_view.dart';
import 'package:booknest/ui/features/library/views/library_view.dart';
import 'package:booknest/ui/features/profile/views/profile_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Provides the application's [GoRouter] wired to Riverpod authentication state.
final appRouterProvider = Provider<GoRouter>((ref) {
  final dashboardOnly = ref.watch(dashboardOnlyModeProvider);
  final refreshListenable = _RouterRefreshNotifier();
  ref.listen(authViewModelProvider, (_, _) {
    refreshListenable.notify();
  });
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final isLoggedIn = ref.read(authViewModelProvider).isAuthenticated;
      final location = state.matchedLocation;
      final isAuthRoute = location == '/login' || location == '/register';

      if (!isLoggedIn && !isAuthRoute) {
        return '/login';
      }
      if (isLoggedIn && isAuthRoute) {
        return '/dashboard';
      }
      if (isLoggedIn &&
          dashboardOnly &&
          (location == '/' ||
              location == '/library' ||
              location == '/analytics' ||
              location == '/profile')) {
        return '/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginView(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterView(),
      ),
      if (dashboardOnly)
        ShellRoute(
          builder: (context, state, child) => _DashboardOnlyWebShell(
            onAddBook: () => context.push('/library/add'),
            body: child,
          ),
          routes: [
            GoRoute(
              path: '/dashboard',
              builder: (context, state) => DashboardView(
                dashboardOnly: true,
                onOpenBook: (bookId) => context.push('/book/$bookId'),
                onAddBook: () => context.push('/library/add'),
                onOpenLibraryWithStatus: (_) {},
                onOpenLibraryWithCustomShelf: (_) {},
                onOpenAnalytics: () {},
                onOpenProfile: () {},
              ),
            ),
          ],
        )
      else
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return AdaptiveBookNestShell(
              currentIndex: navigationShell.currentIndex,
              onSelectIndex: (index) => navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              ),
              onQuickAddBook: () => context.push('/library/add'),
              body: navigationShell,
            );
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dashboard',
                  builder: (context, state) => DashboardView(
                    onOpenBook: (bookId) => context.push('/book/$bookId'),
                    onAddBook: () => context.push('/library/add'),
                    onOpenLibraryWithStatus: (status) {
                      ref
                          .read(libraryViewModelProvider.notifier)
                          .selectStatusFilter(status);
                      context.go('/library');
                    },
                    onOpenLibraryWithCustomShelf: (shelfId) {
                      ref
                          .read(libraryViewModelProvider.notifier)
                          .selectCustomShelfFilter(shelfId);
                      context.go('/library');
                    },
                    onOpenAnalytics: () => context.go('/analytics'),
                    onOpenProfile: () => context.go('/profile'),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/library',
                  builder: (context, state) => LibraryView(
                    onOpenBook: (bookId) => context.push('/book/$bookId'),
                    onAddBook: () => context.push('/library/add'),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/analytics',
                  builder: (context, state) => const AnalyticsView(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (context, state) => const ProfileView(),
                ),
              ],
            ),
          ],
        ),
      GoRoute(
        path: '/library/add',
        builder: (context, state) => const AddEditBookView(),
      ),
      GoRoute(
        path: '/library/edit/:id',
        builder: (context, state) =>
            AddEditBookView(bookId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/book/:id',
        builder: (context, state) => BookDetailsView(
          bookId: state.pathParameters['id']!,
          onEditBook: (id) => context.push<void>('/library/edit/$id'),
        ),
      ),
    ],
  );
});

class _DashboardOnlyWebShell extends ConsumerWidget {
  const _DashboardOnlyWebShell({required this.onAddBook, required this.body});

  final VoidCallback onAddBook;
  final Widget body;

  void _toggleTheme(WidgetRef ref, AuthState authState, bool isDark) {
    final user = authState.currentUser;
    if (user == null) {
      return;
    }
    ref
        .read(authViewModelProvider.notifier)
        .applyProfileUpdate(
          user.copyWith(themeMode: isDark ? 'light' : 'dark'),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BookNestPalette.of(context);
    final authState = ref.watch(authViewModelProvider);
    final dashboardState = ref.watch(dashboardViewModelProvider);
    final isDark =
        authState.themeMode == ThemeMode.dark ||
        (authState.themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      backgroundColor: palette.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 960) {
            final readingCount = dashboardState.currentlyReadingBooks.length;
            final wantToReadCount = dashboardState.wantToReadBooks.length;
            final completedCount = dashboardState.allBooks
                .where((b) => b.shelfStatus == ShelfStatus.completed)
                .length;
            final annualFinished =
                dashboardState.analytics?.booksFinishedThisYear ?? 0;
            final annualGoal =
                dashboardState.analytics?.annualGoal ??
                authState.currentUser?.annualReadingGoal ??
                24;
            final goalProgress = annualGoal > 0
                ? (annualFinished / annualGoal).clamp(0.0, 1.0)
                : 0.0;
            final user = authState.currentUser;

            return Row(
              children: [
                Container(
                  key: const ValueKey('dashboard_desktop_sidebar'),
                  width: 256,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    border: Border(right: BorderSide(color: palette.border)),
                  ),
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: palette.teal,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        LucideIcons.bookOpen,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'BookNest',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: BookNestTypography.sans(
                                              fontSize: 16,
                                              color: palette.inkPrimary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            'Reading Dashboard',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: BookNestTypography.sans(
                                              fontSize: 12,
                                              color: palette.inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                FilledButton.icon(
                                  key: const ValueKey('quick_add_book_fab'),
                                  onPressed: onAddBook,
                                  icon: const Icon(LucideIcons.plus, size: 16),
                                  label: const Text('Add book'),
                                ),
                                const SizedBox(height: 24),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: palette.canvas,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Library snapshot',
                                        style: BookNestTypography.sans(
                                          fontSize: 12,
                                          color: palette.inkSecondary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      _SidebarStatRow(
                                        label: 'Currently reading',
                                        value: '$readingCount',
                                      ),
                                      const SizedBox(height: 8),
                                      _SidebarStatRow(
                                        label: 'Want to read',
                                        value: '$wantToReadCount',
                                      ),
                                      const SizedBox(height: 8),
                                      _SidebarStatRow(
                                        label: 'Completed',
                                        value: '$completedCount',
                                      ),
                                      const SizedBox(height: 12),
                                      Divider(height: 1, color: palette.border),
                                      const SizedBox(height: 12),
                                      _SidebarStatRow(
                                        label: 'Annual goal',
                                        value: '$annualFinished / $annualGoal',
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: goalProgress,
                                          minHeight: 4,
                                          backgroundColor: palette.border,
                                          color: palette.teal,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: palette.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      user?.displayName ?? 'Reader',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: BookNestTypography.sans(
                                        fontSize: 13,
                                        color: palette.inkPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    if ((user?.email ?? '').isNotEmpty)
                                      Text(
                                        user!.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: BookNestTypography.sans(
                                          fontSize: 12,
                                          color: palette.inkMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: const ValueKey(
                                  'dashboard_theme_toggle_btn',
                                ),
                                tooltip: isDark
                                    ? 'Switch to light theme'
                                    : 'Switch to dark theme',
                                onPressed: () =>
                                    _toggleTheme(ref, authState, isDark),
                                icon: Icon(
                                  isDark ? LucideIcons.sun : LucideIcons.moon,
                                  size: 18,
                                  color: palette.inkSecondary,
                                ),
                              ),
                              IconButton(
                                key: const ValueKey('sign_out_btn'),
                                tooltip: 'Sign out',
                                onPressed: () => ref
                                    .read(authViewModelProvider.notifier)
                                    .signOut(),
                                icon: Icon(
                                  LucideIcons.logOut,
                                  size: 18,
                                  color: palette.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: body),
              ],
            );
          }

          final compact = constraints.maxWidth < 520;
          return Column(
            children: [
              Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(bottom: BorderSide(color: palette.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: palette.teal,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.bookOpen,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'BookNest',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BookNestTypography.sans(
                          fontSize: 16,
                          color: palette.inkPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 8),
                      Text(
                        'Dashboard',
                        style: BookNestTypography.sans(
                          fontSize: 13,
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                    const Spacer(),
                    FilledButton.icon(
                      key: const ValueKey('quick_add_book_fab'),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 12 : 16,
                          vertical: 10,
                        ),
                      ),
                      onPressed: onAddBook,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: Text(compact ? 'Add' : 'Add book'),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey('dashboard_theme_toggle_btn'),
                      tooltip: isDark
                          ? 'Switch to light theme'
                          : 'Switch to dark theme',
                      onPressed: () => _toggleTheme(ref, authState, isDark),
                      icon: Icon(
                        isDark ? LucideIcons.sun : LucideIcons.moon,
                        size: 18,
                        color: palette.inkSecondary,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('sign_out_btn'),
                      tooltip: 'Sign out',
                      onPressed: () =>
                          ref.read(authViewModelProvider.notifier).signOut(),
                      icon: Icon(
                        LucideIcons.logOut,
                        size: 18,
                        color: palette.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }
}

class _SidebarStatRow extends StatelessWidget {
  const _SidebarStatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 13,
              color: palette.inkSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: BookNestTypography.sans(
            fontSize: 13,
            color: palette.inkPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
