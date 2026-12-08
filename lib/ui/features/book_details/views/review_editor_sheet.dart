import 'package:booknest/domain/models/review.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/star_rating_bar.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Payload returned when saving a qualitative review and favorite quotes.
class ReviewSavePayload {
  /// Creates a [ReviewSavePayload].
  const ReviewSavePayload({
    required this.starRating,
    required this.reviewText,
    required this.quotes,
  });

  /// Selected star rating (`1..5`).
  final int starRating;

  /// Written review commentary.
  final String reviewText;

  /// List of memorable book quotations.
  final List<String> quotes;
}

/// Modal bottom sheet for editing a book's 1–5 star rating, review, and quotes.
class ReviewEditorSheet extends StatefulWidget {
  /// Creates a [ReviewEditorSheet].
  const ReviewEditorSheet({
    super.key,
    this.existingReview,
    required this.onSave,
    this.onDelete,
  });

  /// Existing review when editing, or `null` when authoring a new critique.
  final Review? existingReview;

  /// Async callback invoked when saving the review payload.
  final Future<void> Function(ReviewSavePayload payload) onSave;

  /// Optional async callback invoked when deleting an existing review.
  final Future<void> Function()? onDelete;

  @override
  State<ReviewEditorSheet> createState() => _ReviewEditorSheetState();
}

class _ReviewEditorSheetState extends State<ReviewEditorSheet> {
  late int _starRating;
  late final TextEditingController _reviewController;
  late final TextEditingController _quoteInputController;
  late final List<String> _quotes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _starRating = widget.existingReview?.starRating ?? 5;
    _reviewController = TextEditingController(
      text: widget.existingReview?.reviewText ?? '',
    );
    _quoteInputController = TextEditingController();
    _quotes = [...(widget.existingReview?.quotes ?? const <String>[])];
  }

  @override
  void dispose() {
    _reviewController.dispose();
    _quoteInputController.dispose();
    super.dispose();
  }

  void _addQuote() {
    final text = _quoteInputController.text.trim();
    if (text.isEmpty) {
      return;
    }
    setState(() {
      _quotes.add(text);
      _quoteInputController.clear();
    });
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    await widget.onSave(
      ReviewSavePayload(
        starRating: _starRating,
        reviewText: _reviewController.text,
        quotes: _quotes,
      ),
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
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
                Expanded(
                  child: Text(
                    widget.existingReview == null
                        ? 'Rate & Review'
                        : 'Edit Review & Quotes',
                    style: BookNestTypography.serif(
                      fontSize: 22,
                      color: palette.inkPrimary,
                    ),
                  ),
                ),
                if (widget.existingReview != null && widget.onDelete != null)
                  IconButton(
                    key: const ValueKey('delete_review_btn'),
                    tooltip: 'Delete review',
                    onPressed: () async {
                      await widget.onDelete!();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    icon: Icon(LucideIcons.trash2, color: palette.crimson),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            StarRatingBar(
              rating: _starRating.toDouble(),
              iconSize: 28,
              onChanged: (value) => setState(() => _starRating = value),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('review_text_input'),
              controller: _reviewController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Critical review & key takeaways',
                hintText: 'What resonated most with you?',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Memorable Quotes',
              style: BookNestTypography.sans(
                fontSize: 13,
                color: palette.inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('quote_input'),
                    controller: _quoteInputController,
                    onSubmitted: (_) => _addQuote(),
                    decoration: const InputDecoration(
                      labelText: 'Add a favorite quotation',
                      hintText: 'Paste a sentence worth remembering…',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  key: const ValueKey('add_quote_btn'),
                  tooltip: 'Add quote',
                  onPressed: _addQuote,
                  icon: const Icon(LucideIcons.plus, size: 18),
                ),
              ],
            ),
            if (_quotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (var i = 0; i < _quotes.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceTinted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border(
                      left: BorderSide(color: palette.terracotta, width: 2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '“${_quotes[i]}”',
                          style: BookNestTypography.serif(
                            fontSize: 14,
                            color: palette.inkPrimary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove quote',
                        icon: Icon(
                          LucideIcons.x,
                          size: 16,
                          color: palette.inkSecondary,
                        ),
                        onPressed: () => setState(() => _quotes.removeAt(i)),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('save_review_btn'),
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving…' : 'Save Review'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
