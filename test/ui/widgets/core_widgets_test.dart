import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/domain/models/reading_analytics.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_theme.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/circular_reading_gauge.dart';
import 'package:booknest/ui/core/widgets/floating_glass_nav_bar.dart';
import 'package:booknest/ui/core/widgets/genre_donut_chart.dart';
import 'package:booknest/ui/core/widgets/monthly_velocity_chart.dart';
import 'package:booknest/ui/core/widgets/star_rating_bar.dart';
import 'package:booknest/ui/features/book_details/views/log_progress_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    BookNestTypography.useGoogleFonts = false;
    BookNestMotion.reduceMotion = true;
  });

  Widget wrap(Widget child) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      builder: (_, _) => MaterialApp(
        theme: BookNestTheme.light(),
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('Core UI Widgets', () {
    testWidgets(
      'CircularReadingGauge, GenreDonutChart, MonthlyVelocityChart, and StarRatingBar render cleanly',
      (tester) async {
        int selectedRating = 0;
        await tester.pumpWidget(
          wrap(
            SingleChildScrollView(
              child: Column(
                children: [
                  const CircularReadingGauge(percentage: 68),
                  const GenreDonutChart(
                    totalBooks: 5,
                    stats: [
                      GenreStat(
                        genre: 'Software',
                        bookCount: 3,
                        percentage: 60,
                      ),
                      GenreStat(genre: 'History', bookCount: 2, percentage: 40),
                    ],
                  ),
                  MonthlyVelocityChart(
                    monthlyStats: List.generate(
                      12,
                      (i) => MonthlyReadingStat(
                        month: i + 1,
                        pagesRead: (i + 1) * 30,
                        booksCompleted: i.isEven ? 1 : 0,
                        minutesRead: 60,
                      ),
                    ),
                  ),
                  StarRatingBar(
                    rating: 3,
                    onChanged: (value) => selectedRating = value,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('68%'), findsOneWidget);
        expect(find.text('Software'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('star_rating_5')));
        await tester.pump();
        expect(selectedRating, equals(5));
      },
    );

    testWidgets(
      'LogProgressSheet validates out-of-range page and submits valid step',
      (tester) async {
        int? submittedPage;
        final book = Book(
          bookId: 'b1',
          userId: 'u1',
          title: 'Clean Code',
          author: 'Robert Martin',
          isbn: '',
          totalPages: 300,
          currentPage: 100,
          coverUrl: '',
          shelfStatus: ShelfStatus.currentlyReading,
          genre: 'Software',
          createdAt: DateTime.utc(2026, 1, 1),
        );

        await tester.pumpWidget(
          wrap(
            LogProgressSheet(
              book: book,
              onSubmit:
                  ({
                    required int inputPage,
                    required int durationMinutes,
                    required String notes,
                  }) async {
                    submittedPage = inputPage;
                    return const ProgressValidationError('unexpected');
                  },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Test CFG n3 -> n4 validation error
        await tester.enterText(
          find.byKey(const ValueKey('progress_page_input')),
          '450',
        );
        await tester.tap(
          find.byKey(const ValueKey('update_progress_submit_btn')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('progress_validation_error')),
          findsOneWidget,
        );
        expect(submittedPage, isNull);

        // Step back to valid range and submit
        await tester.enterText(
          find.byKey(const ValueKey('progress_page_input')),
          '150',
        );
        await tester.tap(find.byKey(const ValueKey('progress_step_plus_10')));
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('update_progress_submit_btn')),
        );
        await tester.pump();
        expect(submittedPage, equals(160));
      },
    );

    testWidgets(
      'AdaptiveBookNestShell switches between glass dock and NavigationRail',
      (tester) async {
        tester.view.physicalSize = const Size(400, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              theme: BookNestTheme.light(),
              home: AdaptiveBookNestShell(
                currentIndex: 0,
                onSelectIndex: (_) {},
                onQuickAddBook: () {},
                body: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NavigationRail), findsNothing);

        tester.view.physicalSize = const Size(920, 800);
        await tester.pumpAndSettle();
        expect(find.byType(NavigationRail), findsOneWidget);
      },
    );

    testWidgets(
      'passes Flutter tap-target and labeled-target accessibility guidelines',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          wrap(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StarRatingBar(rating: 4, onChanged: (_) {}),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {},
                  child: const Text('Update Progress'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      },
    );
  });
}
