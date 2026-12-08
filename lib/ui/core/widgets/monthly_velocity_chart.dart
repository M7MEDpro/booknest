import 'dart:math' as math;

import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Interactive monthly reading velocity bar chart powered by `fl_chart`.
class MonthlyVelocityChart extends StatelessWidget {
  /// Creates a [MonthlyVelocityChart] from [monthlyStats].
  const MonthlyVelocityChart({
    super.key,
    required this.monthlyStats,
    this.height = 196,
    this.compactSixMonths = false,
    this.currentMonth,
  });

  /// Twelve calendar month buckets (`1..12`).
  final List<MonthlyReadingStat> monthlyStats;

  /// Total height of the bar chart container.
  final double height;

  /// When `true`, renders the trailing six-month window ending at [currentMonth].
  final bool compactSixMonths;

  /// Optional 1-based month override (`1..12`) used for deterministic previews.
  final int? currentMonth;

  static const List<String> _monthAbbr = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final activeMonth = (currentMonth ?? DateTime.now().month).clamp(1, 12);
    final windowEnd = math.max(6, activeMonth);
    final stats = compactSixMonths && monthlyStats.length == 12
        ? monthlyStats.sublist(windowEnd - 6, windowEnd)
        : monthlyStats;

    if (stats.isEmpty) {
      return const SizedBox.shrink();
    }

    final maxPages = stats.fold<int>(
      0,
      (prev, s) => s.pagesRead > prev ? s.pagesRead : prev,
    );
    final maxY = math.max(maxPages, 50).toDouble() * 1.15;
    final hasActiveMonthPages = stats.any(
      (s) => s.month == activeMonth && s.pagesRead > 0,
    );
    final highlightMonth = hasActiveMonthPages
        ? activeMonth
        : stats.reduce((a, b) => a.pagesRead >= b.pagesRead ? a : b).month;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          minY: 0,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / 3,
            getDrawingHorizontalLine: (_) => FlLine(
              color: palette.border.withValues(alpha: 0.75),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => palette.inkPrimary,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final stat = stats[group.x];
                final label = _monthAbbr[(stat.month - 1).clamp(0, 11)];
                return BarTooltipItem(
                  '$label: ${stat.pagesRead} p.\n${stat.booksCompleted} books',
                  BookNestTypography.sans(
                    fontSize: 11.5,
                    color: palette.canvas,
                    fontWeight: FontWeight.w600,
                    tabularFigures: true,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= stats.length) {
                    return const SizedBox.shrink();
                  }
                  final label = _monthAbbr[(stats[idx].month - 1).clamp(0, 11)];
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      label,
                      style: BookNestTypography.sans(
                        fontSize: 10.5,
                        color: palette.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < stats.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: stats[i].pagesRead <= 0
                        ? maxY * 0.03
                        : stats[i].pagesRead.toDouble(),
                    width: compactSixMonths ? 20 : 12,
                    color: stats[i].pagesRead <= 0
                        ? palette.border
                        : (stats[i].month == highlightMonth
                              ? palette.terracotta
                              : palette.inkPrimary.withValues(alpha: 0.24)),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                      bottom: Radius.circular(2),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
