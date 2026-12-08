import 'dart:math' as math;

import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Celebratory overlay powered by `confetti` when a book reaches `100%`.
class ConfettiCelebrationOverlay extends StatefulWidget {
  /// Creates a [ConfettiCelebrationOverlay].
  const ConfettiCelebrationOverlay({
    super.key,
    required this.bookTitle,
    required this.onDismiss,
  });

  /// Title of the completed book highlighted in the celebration banner.
  final String bookTitle;

  /// Callback invoked when the reader dismisses the celebration card.
  final VoidCallback onDismiss;

  @override
  State<ConfettiCelebrationOverlay> createState() =>
      _ConfettiCelebrationOverlayState();
}

class _ConfettiCelebrationOverlayState
    extends State<ConfettiCelebrationOverlay> {
  late final ConfettiController _confettiController;

  bool _played = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_played) {
      _played = true;
      if (!BookNestMotion.shouldDisableAnimations(context)) {
        _confettiController.play();
      }
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Positioned.fill(
      child: FocusScope(
        autofocus: true,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          liveRegion: true,
          label: 'Book completed: ${widget.bookTitle}',
          child: Material(
            color: Colors.black.withValues(alpha: 0.35),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConfettiWidget(
                    confettiController: _confettiController,
                    blastDirection: math.pi / 2,
                    emissionFrequency: 0.08,
                    numberOfParticles: 24,
                    maxBlastForce: 22,
                    minBlastForce: 10,
                    gravity: 0.25,
                    shouldLoop: false,
                    colors: [
                      palette.terracotta,
                      palette.gold,
                      palette.sage,
                      palette.teal,
                    ],
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Card(
                      color: palette.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: palette.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: palette.sage.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                LucideIcons.award,
                                color: palette.sage,
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Book completed',
                              style: BookNestTypography.serif(
                                fontSize: 24,
                                color: palette.inkPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '“${widget.bookTitle}” moved to your Completed shelf and counted toward your annual reading goal',
                              style: BookNestTypography.sans(
                                fontSize: 13.5,
                                color: palette.inkSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              key: const ValueKey('celebration_done_btn'),
                              onPressed: widget.onDismiss,
                              child: const Text('Keep reading'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
