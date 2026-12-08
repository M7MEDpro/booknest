import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/confetti_celebration_overlay.dart';
import 'package:booknest/ui/features/book_details/views/log_progress_sheet.dart';
import 'package:booknest/ui/features/dashboard/widgets/currently_reading_section.dart';
import 'package:booknest/ui/features/dashboard/widgets/dashboard_feed_sections.dart';
import 'package:booknest/ui/features/dashboard/widgets/dashboard_header.dart';
import 'package:booknest/ui/features/dashboard/widgets/dashboard_kpi_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Executive Reading Dashboard serving as BookNest's primary home experience.
class DashboardView extends ConsumerStatefulWidget {
  /// Creates a [DashboardView].
  const DashboardView({
    super.key,
    required this.onOpenBook,
    required this.onAddBook,
    required this.onOpenLibraryWithStatus,
    required this.onOpenLibraryWithCustomShelf,
    required this.onOpenAnalytics,
    required this.onOpenProfile,
    this.dashboardOnly = false,
  });

  /// Navigates to the Book Details screen for a selected `bookId`.
  final ValueChanged<String> onOpenBook;

  /// Navigates to the Add Book workflow.
  final VoidCallback onAddBook;

  /// Navigates to Library pre-filtered by a [ShelfStatus].
  final ValueChanged<ShelfStatus?> onOpenLibraryWithStatus;

  /// Navigates to Library pre-filtered by a custom `shelfId`.
  final ValueChanged<String> onOpenLibraryWithCustomShelf;

  /// Navigates to the full Analytics tab.
  final VoidCallback onOpenAnalytics;

  /// Navigates to the Profile & Settings tab.
  final VoidCallback onOpenProfile;

  /// Hides cross-tab links when running in dashboard-only web mode.
  final bool dashboardOnly;

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  final PageController _heroPageController = PageController(
    viewportFraction: 0.96,
  );
  int _activeHeroIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(dashboardViewModelProvider.notifier).load(),
    );
  }

  @override
  void dispose() {
    _heroPageController.dispose();
    super.dispose();
  }

  Future<void> _openQuickProgress(Book book) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: BookNestPalette.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LogProgressSheet(
        book: book,
        onSubmit:
            ({
              required int inputPage,
              required int durationMinutes,
              required String notes,
            }) {
              return ref
                  .read(dashboardViewModelProvider.notifier)
                  .logQuickProgress(
                    book: book,
                    newPage: inputPage,
                    durationMinutes: durationMinutes,
                    notes: notes,
                  );
            },
      ),
    );
  }

  Future<void> _openEditGoalDialog(int currentGoal) async {
    final saved = await showDialog<int>(
      context: context,
      builder: (_) => _EditAnnualGoalDialog(initialGoal: currentGoal),
    );
    if (saved == null || !mounted) {
      return;
    }
    await ref.read(dashboardViewModelProvider.notifier).updateAnnualGoal(saved);
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final state = ref.watch(dashboardViewModelProvider);
    final notifier = ref.read(dashboardViewModelProvider.notifier);
    final analytics = state.analytics;
    final profile = state.profile;
    final activeBooks = state.currentlyReadingBooks;

    return Stack(
      children: [
        RefreshIndicator(
          color: palette.terracotta,
          onRefresh: () => notifier.load(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 760;
              final isDesktop =
                  widget.dashboardOnly && constraints.maxWidth >= 960;
              final bottomPadding =
                  widget.dashboardOnly || constraints.maxWidth > 600
                  ? 32.0
                  : 108.0;

              final readingSection = CurrentlyReadingSection(
                books: activeBooks,
                controller: _heroPageController,
                activeIndex: _activeHeroIndex,
                onPageChanged: (idx) => setState(() => _activeHeroIndex = idx),
                onOpenBook: widget.onOpenBook,
                onLogProgress: _openQuickProgress,
                onAddBook: widget.onAddBook,
              );

              final shelfSection = ShelfOverviewSection(
                shelves: state.shelves,
                totalBooks: state.allBooks.length,
                onSelectStatus: widget.dashboardOnly
                    ? null
                    : widget.onOpenLibraryWithStatus,
                onSelectCustomShelf: widget.dashboardOnly
                    ? null
                    : widget.onOpenLibraryWithCustomShelf,
              );

              final upNextSection = UpNextSection(
                books: state.wantToReadBooks,
                onOpenBook: widget.onOpenBook,
                onStartReading: notifier.startReadingBook,
              );

              final activitySection = RecentActivitySection(
                items: state.recentActivity,
                onOpenBook: widget.onOpenBook,
              );

              final quotesSection = QuotesStripSection(
                quotes: state.featuredQuotes,
                onOpenBook: widget.onOpenBook,
              );

              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 28.0 : 20.w.clamp(16, 28),
                  isDesktop ? 24.0 : 16.h.clamp(12, 24),
                  isDesktop ? 28.0 : 20.w.clamp(16, 28),
                  bottomPadding,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: widget.dashboardOnly ? 1440 : 1120,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DashboardHeader(
                          displayName: profile?.displayName ?? 'Reader',
                          avatarUrl: profile?.avatarUrl ?? '',
                          isOffline: state.isOffline,
                          pendingSyncCount: state.pendingSyncCount,
                          isSyncing: state.isSyncing,
                          onSyncTap: notifier.syncNow,
                          onProfileTap: widget.dashboardOnly
                              ? null
                              : widget.onOpenProfile,
                        ),
                        const SizedBox(height: 20),
                        if (state.isLoading && analytics == null)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else ...[
                          if (analytics != null)
                            DashboardKpiGrid(
                              analytics: analytics,
                              columns: isWide ? 4 : 2,
                              onEditAnnualGoal: () =>
                                  _openEditGoalDialog(analytics.annualGoal),
                              onLogReadingSession: activeBooks.isNotEmpty
                                  ? () => _openQuickProgress(activeBooks.first)
                                  : widget.onAddBook,
                            ),
                          const SizedBox(height: 22),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: isDesktop ? 7 : 6,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      readingSection,
                                      const SizedBox(height: 22),
                                      shelfSection,
                                      const SizedBox(height: 22),
                                      upNextSection,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (analytics != null) ...[
                                        VelocityPreviewCard(
                                          analytics: analytics,
                                          onOpenAnalytics:
                                              widget.onOpenAnalytics,
                                          showDetailsAction:
                                              !widget.dashboardOnly,
                                        ),
                                        const SizedBox(height: 20),
                                      ],
                                      activitySection,
                                      const SizedBox(height: 20),
                                      quotesSection,
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                readingSection,
                                const SizedBox(height: 22),
                                shelfSection,
                                const SizedBox(height: 22),
                                if (analytics != null) ...[
                                  VelocityPreviewCard(
                                    analytics: analytics,
                                    onOpenAnalytics: widget.onOpenAnalytics,
                                    showDetailsAction: !widget.dashboardOnly,
                                  ),
                                  const SizedBox(height: 22),
                                ],
                                activitySection,
                                const SizedBox(height: 22),
                                quotesSection,
                                const SizedBox(height: 22),
                                upNextSection,
                              ],
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (state.celebratedBookTitle != null)
          ConfettiCelebrationOverlay(
            bookTitle: state.celebratedBookTitle!,
            onDismiss: notifier.dismissCelebration,
          ),
      ],
    );
  }
}

class _EditAnnualGoalDialog extends StatefulWidget {
  const _EditAnnualGoalDialog({required this.initialGoal});

  final int initialGoal;

  @override
  State<_EditAnnualGoalDialog> createState() => _EditAnnualGoalDialogState();
}

class _EditAnnualGoalDialogState extends State<_EditAnnualGoalDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.initialGoal}',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1 || parsed > 1000) {
      setState(() => _error = 'Enter a goal between 1 and 1000 books.');
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return AlertDialog(
      title: const Text('Edit annual reading goal'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('edit_goal_input'),
            controller: _controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Books per year',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in const [12, 24, 36, 52])
                ActionChip(
                  label: Text('$preset'),
                  onPressed: () {
                    setState(() {
                      _controller.text = '$preset';
                      _error = null;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Updates live across Web Dashboard and Mobile.',
            style: BookNestTypography.sans(
              fontSize: 12,
              color: palette.inkMuted,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('save_goal_dialog_btn'),
          onPressed: _submit,
          child: const Text('Save goal'),
        ),
      ],
    );
  }
}
