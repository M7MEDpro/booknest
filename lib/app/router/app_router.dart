import 'dart:async';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/booknest_logo_mark.dart';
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
import 'package:booknest/ui/features/profile/views/public_profile_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      final isPublicRoute = location.startsWith('/u/');

      if (isPublicRoute) {
        return null;
      }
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
        path: '/u/:username',
        builder: (context, state) =>
            PublicProfileView(username: state.pathParameters['username']!),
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
    final nextMode = isDark ? 'light' : 'dark';
    ref
        .read(authViewModelProvider.notifier)
        .applyProfileUpdate(user.copyWith(themeMode: nextMode));
    unawaited(
      ref.read(authRepositoryProvider).updateProfile(themeMode: nextMode),
    );
  }

  Future<void> _openProfileDialog(BuildContext context, WidgetRef ref) async {
    final user = ref.read(authViewModelProvider).currentUser;
    if (user == null) {
      return;
    }
    final saved = await showDialog<_DesktopProfileResult>(
      context: context,
      builder: (_) => _EditDesktopProfileDialog(
        initialDisplayName: user.displayName,
        initialUsername: user.username,
        initialBio: user.bio,
        initialGoal: user.annualReadingGoal,
        initialIsPublic: user.isPublic,
      ),
    );
    if (saved == null) {
      return;
    }
    await ref
        .read(dashboardViewModelProvider.notifier)
        .updateReaderProfile(
          displayName: saved.displayName,
          username: saved.username,
          bio: saved.bio,
          annualReadingGoal: saved.annualGoal,
          isPublic: saved.isPublic,
        );
  }

  Future<void> _copyPublicUrl(BuildContext context, String username) async {
    final url = 'https://booknest-dashboard-opal.vercel.app/u/$username';
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied public profile link: $url')),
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
                                    const BookNestLogoMark(
                                      size: 38,
                                      borderRadius: 10,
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
                                if ((user?.username ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          key: const ValueKey(
                                            'open_public_profile_btn',
                                          ),
                                          onPressed: () => context.go(
                                            '/u/${user!.username}',
                                          ),
                                          icon: const Icon(
                                            LucideIcons.globe,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'Public profile',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        key: const ValueKey(
                                          'copy_public_profile_btn',
                                        ),
                                        tooltip: 'Copy public link',
                                        onPressed: () => _copyPublicUrl(
                                          context,
                                          user!.username,
                                        ),
                                        icon: Icon(
                                          LucideIcons.share2,
                                          size: 16,
                                          color: palette.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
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
                                child: InkWell(
                                  key: const ValueKey(
                                    'edit_desktop_profile_btn',
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _openProfileDialog(context, ref),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                      horizontal: 4,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                user?.displayName ?? 'Reader',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: BookNestTypography.sans(
                                                  fontSize: 13,
                                                  color: palette.inkPrimary,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Icon(
                                              LucideIcons.pencil,
                                              size: 11,
                                              color: palette.inkMuted,
                                            ),
                                          ],
                                        ),
                                        if ((user?.username ?? '').isNotEmpty)
                                          Text(
                                            '@${user!.username}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: BookNestTypography.sans(
                                              fontSize: 12,
                                              color: palette.inkMuted,
                                            ),
                                          )
                                        else if ((user?.email ?? '').isNotEmpty)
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
                    const BookNestLogoMark(size: 34, borderRadius: 8),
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

class _DesktopProfileResult {
  const _DesktopProfileResult({
    required this.displayName,
    required this.username,
    required this.bio,
    required this.annualGoal,
    required this.isPublic,
  });

  final String displayName;
  final String username;
  final String bio;
  final int annualGoal;
  final bool isPublic;
}

class _EditDesktopProfileDialog extends StatefulWidget {
  const _EditDesktopProfileDialog({
    required this.initialDisplayName,
    required this.initialUsername,
    required this.initialBio,
    required this.initialGoal,
    required this.initialIsPublic,
  });

  final String initialDisplayName;
  final String initialUsername;
  final String initialBio;
  final int initialGoal;
  final bool initialIsPublic;

  @override
  State<_EditDesktopProfileDialog> createState() =>
      _EditDesktopProfileDialogState();
}

class _EditDesktopProfileDialogState extends State<_EditDesktopProfileDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initialDisplayName,
  );
  late final TextEditingController _usernameController = TextEditingController(
    text: widget.initialUsername,
  );
  late final TextEditingController _bioController = TextEditingController(
    text: widget.initialBio,
  );
  late final TextEditingController _goalController = TextEditingController(
    text: '${widget.initialGoal}',
  );
  late bool _isPublic = widget.initialIsPublic;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _goalController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    final handle = _usernameController.text.trim().toLowerCase();
    final goal = int.tryParse(_goalController.text.trim());

    if (name.isEmpty) {
      setState(() => _error = 'Display name cannot be empty.');
      return;
    }
    if (handle.isNotEmpty &&
        !RegExp(r'^[a-z0-9][a-z0-9_-]{2,31}$').hasMatch(handle)) {
      setState(
        () => _error =
            'Username must be 3–32 lowercase letters, numbers, - or _.',
      );
      return;
    }
    if (goal == null || goal < 1 || goal > 1000) {
      setState(() => _error = 'Annual goal must be between 1 and 1000.');
      return;
    }

    Navigator.of(context).pop(
      _DesktopProfileResult(
        displayName: name,
        username: handle,
        bio: _bioController.text.trim(),
        annualGoal: goal,
        isPublic: _isPublic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return AlertDialog(
      title: const Text('Profile & Public Page'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('desktop_profile_name_input'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Display name'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('desktop_profile_username_input'),
                controller: _usernameController,
                decoration: const InputDecoration(
                  labelText: 'Public handle (@username)',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('desktop_profile_bio_input'),
                controller: _bioController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Reader bio'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('desktop_profile_goal_input'),
                controller: _goalController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Annual reading goal (books)',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Public MyAnimeList-style profile',
                          style: BookNestTypography.sans(
                            fontSize: 13.5,
                            color: palette.inkPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Share catalog and reviews at /u/${_usernameController.text.trim().isEmpty ? 'username' : _usernameController.text.trim().toLowerCase()}',
                          style: BookNestTypography.sans(
                            fontSize: 12,
                            color: palette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Switch.adaptive(
                    key: const ValueKey('desktop_profile_public_switch'),
                    value: _isPublic,
                    onChanged: (v) => setState(() => _isPublic = v),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: BookNestTypography.sans(
                    fontSize: 12,
                    color: palette.crimson,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('desktop_profile_save_btn'),
          onPressed: _save,
          child: const Text('Save changes'),
        ),
      ],
    );
  }
}
