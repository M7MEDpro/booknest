import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Literary empty-state panel with optional primary call-to-action button.
class EditorialEmptyState extends StatelessWidget {
  /// Creates an [EditorialEmptyState].
  const EditorialEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  /// Decorative editorial icon.
  final IconData icon;

  /// Headline message.
  final String title;

  /// Supporting explanation text.
  final String message;

  /// Optional action button label.
  final String? actionLabel;

  /// Callback triggered when the action button is tapped.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: palette.surfaceTinted,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: palette.teal, size: 24),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: BookNestTypography.serif(
              fontSize: 20,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: BookNestTypography.sans(
              fontSize: 13.5,
              color: palette.inkSecondary,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(LucideIcons.plus, size: 17),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact pill badge communicating live cloud/offline synchronization state.
class SyncStatusPill extends StatelessWidget {
  /// Creates a [SyncStatusPill].
  const SyncStatusPill({
    super.key,
    required this.isOffline,
    required this.pendingCount,
    this.onTap,
  });

  /// Whether the app is currently running against offline cache.
  final bool isOffline;

  /// Number of local mutations queued for cloud replay.
  final int pendingCount;

  /// Optional tap callback to trigger an immediate cloud sync.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final hasPending = pendingCount > 0;
    final badgeColor = isOffline || hasPending ? palette.gold : palette.sage;
    final label = hasPending
        ? 'Offline · $pendingCount pending'
        : (isOffline ? 'Offline mode' : 'Cloud synced');

    return Semantics(
      button: onTap != null,
      label: onTap != null ? '$label. Tap to sync.' : label,
      child: InkWell(
        key: const ValueKey('sync_status_pill'),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: BookNestTypography.sans(
                      fontSize: 12,
                      color: palette.inkSecondary,
                      fontWeight: FontWeight.w500,
                      tabularFigures: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
