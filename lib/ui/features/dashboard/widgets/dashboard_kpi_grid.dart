import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Four-tile responsive Bento KPI summary grid following numeric hierarchy.
class DashboardKpiGrid extends StatelessWidget {
  /// Creates a [DashboardKpiGrid].
  const DashboardKpiGrid({
    super.key,
    required this.analytics,
    required this.columns,
    this.onEditAnnualGoal,
    this.onLogReadingSession,
  });

  /// Aggregated reading statistics backing the four KPI tiles.
  final ReadingAnalytics analytics;

  /// Grid column count (`4` on tablet/desktop, `2` on compact phones).
  final int columns;

  /// Callback invoked when the reader taps the Annual Goal tile to adjust it.
  final VoidCallback? onEditAnnualGoal;

  /// Callback invoked when the reader taps reading stats to log progress.
  final VoidCallback? onLogReadingSession;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _KpiTile(
        key: const ValueKey('kpi_annual_goal'),
        label: 'Annual goal',
        value: '${analytics.booksFinishedThisYear} / ${analytics.annualGoal}',
        caption: '${analytics.annualGoalPercent.round()}% of yearly target',
        highlightValue: true,
        actionIcon: onEditAnnualGoal != null ? LucideIcons.pencil : null,
        onTap: onEditAnnualGoal,
      ),
      _KpiTile(
        key: const ValueKey('kpi_daily_streak'),
        label: 'Daily streak',
        value: '${analytics.currentStreakDays}d',
        caption: 'Best ${analytics.longestStreakDays}d streak',
        onTap: onLogReadingSession,
      ),
      _KpiTile(
        key: const ValueKey('kpi_pages_read'),
        label: 'Pages read',
        value: '${analytics.totalPagesThisYear}',
        caption: '${analytics.totalPagesThisMonth} pages this month',
        actionIcon: onLogReadingSession != null ? LucideIcons.plus : null,
        onTap: onLogReadingSession,
      ),
      _KpiTile(
        key: const ValueKey('kpi_reading_pace'),
        label: 'Reading pace',
        value: '${analytics.averagePagesPerDay.toStringAsFixed(1)} p/d',
        caption: '${analytics.totalBooksFinished} finished total',
        onTap: onLogReadingSession,
      ),
    ];

    if (columns == 4) {
      return Row(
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

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    this.highlightValue = false,
    this.actionIcon,
    this.onTap,
  });

  final String label;
  final String value;
  final String caption;
  final bool highlightValue;
  final IconData? actionIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final content = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BookNestTypography.sans(
                    fontSize: 12,
                    color: palette.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (actionIcon != null)
                Icon(actionIcon, size: 13, color: palette.inkMuted),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 24,
              color: highlightValue ? palette.terracotta : palette.inkPrimary,
              fontWeight: FontWeight.w500,
              height: 1.1,
              tabularFigures: true,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 12,
              color: palette.inkSecondary,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) {
      return content;
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: content,
      ),
    );
  }
}
