import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// Interactive donut chart powered by `fl_chart` showing genre distribution.
class GenreDonutChart extends StatefulWidget {
  /// Creates a [GenreDonutChart] for [stats].
  const GenreDonutChart({
    super.key,
    required this.stats,
    required this.totalBooks,
  });

  /// Genre breakdown slices ordered by count.
  final List<GenreStat> stats;

  /// Total book count rendered in the center of the donut ring.
  final int totalBooks;

  @override
  State<GenreDonutChart> createState() => _GenreDonutChartState();
}

class _GenreDonutChartState extends State<GenreDonutChart> {
  int? _touchedIndex;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    if (widget.stats.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(
            'Add books to view genre distribution.',
            style: BookNestTypography.sans(
              fontSize: 13,
              color: palette.inkSecondary,
            ),
          ),
        ),
      );
    }

    final displayStats = _collapseTail(widget.stats, maxSlices: 5);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 380;
        final chart = SizedBox(
          width: 156,
          height: 156,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      setState(() {
                        if (!event.isInterestedForInteractions ||
                            response == null ||
                            response.touchedSection == null) {
                          _touchedIndex = null;
                        } else {
                          _touchedIndex =
                              response.touchedSection!.touchedSectionIndex;
                        }
                      });
                    },
                  ),
                  sectionsSpace: 3,
                  centerSpaceRadius: 44,
                  startDegreeOffset: -90,
                  sections: [
                    for (var i = 0; i < displayStats.length; i++)
                      PieChartSectionData(
                        color:
                            palette.genreColors[i % palette.genreColors.length],
                        value: displayStats[i].bookCount.toDouble(),
                        radius: _touchedIndex == i ? 24 : 18,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${widget.totalBooks}',
                    style: BookNestTypography.sans(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: palette.inkPrimary,
                      tabularFigures: true,
                    ),
                  ),
                  Text(
                    widget.totalBooks == 1 ? 'Book' : 'Books',
                    style: BookNestTypography.sans(
                      fontSize: 11,
                      color: palette.inkSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        final legend = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < displayStats.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color:
                            palette.genreColors[i % palette.genreColors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        displayStats[i].genre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BookNestTypography.sans(
                          fontSize: 13,
                          color: palette.inkPrimary,
                          fontWeight: _touchedIndex == i
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${displayStats[i].bookCount} (${displayStats[i].percentage.round()}%)',
                      style: BookNestTypography.sans(
                        fontSize: 12,
                        color: palette.inkSecondary,
                        tabularFigures: true,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );

        if (wide) {
          return Row(
            children: [
              chart,
              const SizedBox(width: 24),
              Expanded(child: legend),
            ],
          );
        }

        return Column(
          children: [
            chart,
            const SizedBox(height: 16),
            legend,
          ],
        );
      },
    );
  }

  List<GenreStat> _collapseTail(
    List<GenreStat> raw, {
    required int maxSlices,
  }) {
    if (raw.length <= maxSlices) {
      return raw;
    }
    final head = raw.take(maxSlices - 1).toList();
    final tail = raw.skip(maxSlices - 1);
    final otherCount = tail.fold<int>(0, (sum, s) => sum + s.bookCount);
    final otherPct = tail.fold<double>(0.0, (sum, s) => sum + s.percentage);
    return [
      ...head,
      GenreStat(
        genre: 'Other',
        bookCount: otherCount,
        percentage: otherPct,
      ),
    ];
  }
}
