import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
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
