import 'package:booknest/domain/models/book.dart';
import 'package:booknest/domain/models/progress_log_result.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Callback signature invoked by [LogProgressSheet] when submitting progress.
typedef ProgressSubmitCallback =
    Future<ProgressLogResult> Function({
      required int inputPage,
      required int durationMinutes,
      required String notes,
    });

/// Tactile modal bottom sheet for logging daily page progress with steppers.
class LogProgressSheet extends StatefulWidget {
  /// Creates a [LogProgressSheet] for [book].
  const LogProgressSheet({
    super.key,
    required this.book,
    required this.onSubmit,
    this.onSessionExpired,
  });

  /// Book whose progress is being updated.
  final Book book;

  /// Async callback delegating progress persistence to the owning ViewModel.
  final ProgressSubmitCallback onSubmit;

  /// Optional callback invoked when the active session has expired (`n11`).
  final VoidCallback? onSessionExpired;

  @override
  State<LogProgressSheet> createState() => _LogProgressSheetState();
}

class _LogProgressSheetState extends State<LogProgressSheet> {
  late final TextEditingController _pageController;
  late final TextEditingController _notesController;
  int _durationMinutes = 25;
  bool _submitting = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _pageController = TextEditingController(
      text: widget.book.currentPage.toString(),
    );
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  int get _parsedPage => int.tryParse(_pageController.text.trim()) ?? -1;

  void _stepBy(int delta) {
    final current =
        int.tryParse(_pageController.text.trim()) ?? widget.book.currentPage;
    final next = (current + delta).clamp(0, widget.book.totalPages);
    setState(() {
      _pageController.text = next.toString();
      _validationError = null;
    });
  }

  Future<void> _submit() async {
    final parsed = int.tryParse(_pageController.text.trim());
    if (parsed == null) {
      setState(() {
        _validationError =
            'Enter a valid whole page number between 0 and ${widget.book.totalPages}.';
      });
      return;
    }

    // Synchronous range check (CFG n3 -> n4) before dispatching async save.
    if (parsed < 0 || parsed > widget.book.totalPages) {
      setState(() {
        _validationError =
            'Page must be between 0 and ${widget.book.totalPages}.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _validationError = null;
    });

    final result = await widget.onSubmit(
      inputPage: parsed,
      durationMinutes: _durationMinutes,
      notes: _notesController.text.trim(),
    );

    if (!mounted) {
      return;
    }

    setState(() => _submitting = false);

    switch (result) {
      case ProgressValidationError(:final message):
        setState(() => _validationError = message);
      case ProgressSessionExpired(:final message):
        setState(() => _validationError = message);
        widget.onSessionExpired?.call();
      case ProgressSyncError(:final message, :final queuedOffline):
        Navigator.of(context).pop(result);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              queuedOffline
                  ? 'Offline: progress saved locally and queued for sync.'
                  : message,
            ),
          ),
        );
      case ProgressUpdatedInProgress():
      case ProgressCompletedCelebration():
        Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final validPage = _parsedPage >= 0 && _parsedPage <= widget.book.totalPages;
    final previewPercent = validPage && widget.book.totalPages > 0
        ? ((_parsedPage / widget.book.totalPages) * 100.0).clamp(0.0, 100.0)
        : widget.book.calculatePercentage();
    final willComplete = validPage && _parsedPage == widget.book.totalPages;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                BookCoverWidget(
                  title: widget.book.title,
                  author: widget.book.author,
                  coverUrl: widget.book.coverUrl,
                  genre: widget.book.genre,
                  width: 48,
                  height: 72,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Log Reading Progress',
                        style: BookNestTypography.serif(
                          fontSize: 20,
                          color: palette.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.book.title} · ${widget.book.totalPages} pages',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BookNestTypography.sans(
                          fontSize: 13,
                          color: palette.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _StepperButton(
                  key: const ValueKey('progress_step_minus_10'),
                  label: '-10',
                  onTap: () => _stepBy(-10),
                ),
                const SizedBox(width: 6),
                _StepperButton(
                  key: const ValueKey('progress_step_minus_1'),
                  label: '-1',
                  onTap: () => _stepBy(-1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const ValueKey('progress_page_input'),
                    controller: _pageController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: BookNestTypography.sans(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: palette.inkPrimary,
                      tabularFigures: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Current page',
                      suffixText: '/ ${widget.book.totalPages}',
                    ),
                    onChanged: (_) => setState(() => _validationError = null),
                  ),
                ),
                const SizedBox(width: 10),
                _StepperButton(
                  key: const ValueKey('progress_step_plus_1'),
                  label: '+1',
                  onTap: () => _stepBy(1),
                ),
                const SizedBox(width: 6),
                _StepperButton(
                  key: const ValueKey('progress_step_plus_10'),
                  label: '+10',
                  onTap: () => _stepBy(10),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: previewPercent / 100.0,
                minHeight: 8,
                backgroundColor: palette.border,
                color: willComplete ? palette.sage : palette.terracotta,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    '${previewPercent.toStringAsFixed(0)}% complete',
                    style: BookNestTypography.sans(
                      fontSize: 12.5,
                      color: willComplete ? palette.sage : palette.inkSecondary,
                      fontWeight: FontWeight.w600,
                      tabularFigures: true,
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('progress_finish_book_btn'),
                    onPressed: () {
                      setState(() {
                        _pageController.text = widget.book.totalPages
                            .toString();
                        _validationError = null;
                      });
                    },
                    child: Text('Mark Finished (${widget.book.totalPages})'),
                  ),
                ],
              ),
            ),
            if (willComplete)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.sage.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: palette.sage.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.circleCheck,
                      color: palette.sage,
                      size: 17,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Logging page ${widget.book.totalPages} will automatically mark this book Completed.',
                        style: BookNestTypography.sans(
                          fontSize: 12.5,
                          color: palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_validationError != null)
              Semantics(
                liveRegion: true,
                container: true,
                child: Container(
                  key: const ValueKey('progress_validation_error'),
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.crimson.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: palette.crimson.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _validationError!,
                    style: BookNestTypography.sans(
                      fontSize: 12.5,
                      color: palette.crimson,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            Text(
              'Session Duration',
              style: BookNestTypography.sans(
                fontSize: 12.5,
                color: palette.inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final minutes in const [15, 25, 45, 60])
                  ChoiceChip(
                    label: Text('${minutes}m'),
                    selected: _durationMinutes == minutes,
                    onSelected: (_) =>
                        setState(() => _durationMinutes = minutes),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('progress_notes_input'),
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Session note (optional)',
                hintText: 'Key takeaway or chapter checkpoint…',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('update_progress_submit_btn'),
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Saving…' : 'Update Progress'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Semantics(
      button: true,
      label: 'Adjust page by $label',
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.surfaceTinted,
            shape: BoxShape.circle,
            border: Border.all(color: palette.border),
          ),
          child: Text(
            label,
            style: BookNestTypography.sans(
              fontSize: 12.5,
              color: palette.inkPrimary,
              fontWeight: FontWeight.w700,
              tabularFigures: true,
            ),
          ),
        ),
      ),
    );
  }
}
