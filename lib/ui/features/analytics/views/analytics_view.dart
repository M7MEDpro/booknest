import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/circular_reading_gauge.dart';
import 'package:booknest/ui/core/widgets/genre_donut_chart.dart';
import 'package:booknest/ui/core/widgets/monthly_velocity_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:table_calendar/table_calendar.dart';

/// Quantitative reading velocity, streaks, genre splits, and calendar view.
class AnalyticsView extends ConsumerStatefulWidget {
  /// Creates an [AnalyticsView].
  const AnalyticsView({super.key});

  @override
  ConsumerState<AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends ConsumerState<AnalyticsView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(analyticsViewModelProvider.notifier).load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final state = ref.watch(analyticsViewModelProvider);
    final notifier = ref.read(analyticsViewModelProvider.notifier);
    final analytics = state.analytics;
    final currentYear = DateTime.now().year;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final bottomPadding = constraints.maxWidth > 600 ? 32.0 : 108.0;

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: palette.terracotta,
            onRefresh: () => notifier.load(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                20.w.clamp(16, 28),
                16,
                20.w.clamp(16, 28),
                bottomPadding,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Reading Analytics',
                                  style: BookNestTypography.serif(
                                    fontSize: 28,
                                    color: palette.inkPrimary,
                                  ),
                                ),
                                Text(
                                  'Velocity, daily streaks, and genre balance',
                                  style: BookNestTypography.sans(
                                    fontSize: 12.5,
                                    color: palette.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Semantics(
                            label: 'Select analytics year',
                            child: DropdownButton<int>(
                              key: const ValueKey('analytics_year_dropdown'),
                              value: state.selectedYear,
                              underline: const SizedBox.shrink(),
                              items: [
                                for (
                                  var y = currentYear;
                                  y >= currentYear - 3;
                                  y--
                                )
                                  DropdownMenuItem(value: y, child: Text('$y')),
                              ],
                              onChanged: (y) {
                                if (y != null) {
                                  notifier.selectYear(y);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (state.isLoading && analytics == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (analytics != null) ...[
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.border),
                          ),
                          child: Row(
                            children: [
                              CircularReadingGauge(
                                percentage: analytics.annualGoalPercent,
                                size: 92,
                                strokeWidth: 9,
                                centerLabel:
                                    '${analytics.booksFinishedThisYear}/${analytics.annualGoal}',
                                subtitle: 'books',
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.gold.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.award,
                                            size: 14,
                                            color: palette.gold,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              analytics.tierBadge.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: BookNestTypography.sans(
                                                fontSize: 11.5,
                                                color: palette.inkPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${analytics.selectedYear} Annual Goal',
                                      style: BookNestTypography.serif(
                                        fontSize: 20,
                                        color: palette.inkPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${analytics.annualGoalPercent.round()}% of your ${analytics.annualGoal}-book target · ${analytics.totalPagesThisYear} pages logged',
                                      style: BookNestTypography.sans(
                                        fontSize: 12.5,
                                        color: palette.inkSecondary,
                                        tabularFigures: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _AnalyticsStatGrid(
                          isWide: isWide,
                          cards: [
                            _StatBadgeCard(
                              icon: LucideIcons.flame,
                              color: palette.terracotta,
                              label: 'Current Streak',
                              value: '${analytics.currentStreakDays} days',
                              sub: 'Longest: ${analytics.longestStreakDays}d',
                            ),
                            _StatBadgeCard(
                              icon: LucideIcons.bookOpen,
                              color: palette.teal,
                              label: 'Pages This Month',
                              value: '${analytics.totalPagesThisMonth}',
                              sub: '${analytics.totalPagesThisYear} this year',
                            ),
                            _StatBadgeCard(
                              icon: LucideIcons.chartColumn,
                              color: palette.sage,
                              label: 'Average Pace',
                              value:
                                  '${analytics.averagePagesPerDay.toStringAsFixed(1)} p/d',
                              sub: 'Active 30-day average',
                            ),
                            _StatBadgeCard(
                              icon: LucideIcons.award,
                              color: palette.gold,
                              label: 'Total Finished',
                              value: '${analytics.totalBooksFinished}',
                              sub: ReadingTierBadge.fromCompletedCount(
                                analytics.totalBooksFinished,
                              ).subtitle,
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Monthly Reading Velocity',
                                style: BookNestTypography.serif(
                                  fontSize: 20,
                                  color: palette.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Monthly pages and completed volumes',
                                style: BookNestTypography.sans(
                                  fontSize: 12.5,
                                  color: palette.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              MonthlyVelocityChart(
                                monthlyStats: analytics.monthlyPages,
                                height: 210,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _GenreBreakdownCard(
                                  stats: analytics.genreDistribution,
                                  totalBooks: state.books.length,
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: _SessionsCalendarCard(
                                  focusedMonth: state.calendarMonth,
                                  activeDays: analytics.activeReadingDays,
                                  onPageChanged: notifier.setCalendarMonth,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _GenreBreakdownCard(
                            stats: analytics.genreDistribution,
                            totalBooks: state.books.length,
                          ),
                          const SizedBox(height: 18),
                          _SessionsCalendarCard(
                            focusedMonth: state.calendarMonth,
                            activeDays: analytics.activeReadingDays,
                            onPageChanged: notifier.setCalendarMonth,
                          ),
                        ],
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Session History',
                                style: BookNestTypography.serif(
                                  fontSize: 19,
                                  color: palette.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (state.sessions.isEmpty)
                                Text(
                                  'No sessions recorded yet',
                                  style: BookNestTypography.sans(
                                    fontSize: 13,
                                    color: palette.inkSecondary,
                                  ),
                                )
                              else
                                for (final s in state.sessions.take(10))
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                state.titleForBook(s.bookId),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: BookNestTypography.sans(
                                                  fontSize: 13.5,
                                                  color: palette.inkPrimary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                DateFormat(
                                                  'MMM d, yyyy · h:mm a',
                                                ).format(
                                                  s.sessionDate.toLocal(),
                                                ),
                                                style: BookNestTypography.sans(
                                                  fontSize: 11.5,
                                                  color: palette.inkSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '+${s.getPagesRead()} pages',
                                          style: BookNestTypography.sans(
                                            fontSize: 12.5,
                                            color: palette.terracotta,
                                            fontWeight: FontWeight.w700,
                                            tabularFigures: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AnalyticsStatGrid extends StatelessWidget {
  const _AnalyticsStatGrid({required this.isWide, required this.cards});

  final bool isWide;
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 12),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 12),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }
}

class _StatBadgeCard extends StatelessWidget {
  const _StatBadgeCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.sub,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: palette.inkSecondary),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 22,
              color: palette.inkPrimary,
              fontWeight: FontWeight.w500,
              tabularFigures: true,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 12.5,
              color: palette.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 11,
              color: palette.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GenreBreakdownCard extends StatelessWidget {
  const _GenreBreakdownCard({
    required this.stats,
    required this.totalBooks,
  });

  final List<GenreStat> stats;
  final int totalBooks;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Genre Distribution',
            style: BookNestTypography.serif(
              fontSize: 19,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 16),
          GenreDonutChart(stats: stats, totalBooks: totalBooks),
        ],
      ),
    );
  }
}

class _SessionsCalendarCard extends StatelessWidget {
  const _SessionsCalendarCard({
    required this.focusedMonth,
    required this.activeDays,
    required this.onPageChanged,
  });

  final DateTime focusedMonth;
  final Set<DateTime> activeDays;
  final ValueChanged<DateTime> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reading Sessions Calendar',
            style: BookNestTypography.serif(
              fontSize: 19,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TableCalendar<void>(
            firstDay: DateTime(2020, 1, 1),
            lastDay: DateTime(2035, 12, 31),
            focusedDay: focusedMonth,
            availableGestures: AvailableGestures.horizontalSwipe,
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: BookNestTypography.sans(
                fontSize: 14,
                color: palette.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
              leftChevronIcon: Icon(
                LucideIcons.chevronLeft,
                size: 18,
                color: palette.inkPrimary,
              ),
              rightChevronIcon: Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: palette.inkPrimary,
              ),
            ),
            onPageChanged: onPageChanged,
            selectedDayPredicate: (day) {
              final normalized = DateTime(day.year, day.month, day.day);
              return activeDays.contains(normalized);
            },
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              todayDecoration: BoxDecoration(
                color: palette.teal.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(color: palette.teal),
              ),
              todayTextStyle: BookNestTypography.sans(
                fontSize: 12.5,
                color: palette.inkPrimary,
                fontWeight: FontWeight.w700,
              ),
              selectedDecoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: BookNestTypography.sans(
                fontSize: 12.5,
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              defaultTextStyle: BookNestTypography.sans(
                fontSize: 12.5,
                color: palette.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
