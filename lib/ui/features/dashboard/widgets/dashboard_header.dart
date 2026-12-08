import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/editorial_empty_state.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Top contextual period banner and cloud/offline sync indicator for the Reading Dashboard.
class DashboardHeader extends StatelessWidget {
  /// Creates a [DashboardHeader].
  const DashboardHeader({
    super.key,
    required this.displayName,
    required this.avatarUrl,
    required this.isOffline,
    required this.pendingSyncCount,
    required this.isSyncing,
    required this.onSyncTap,
    required this.onProfileTap,
    this.extraActions = const [],
  });

  /// Reader name displayed beside the dashboard context line.
  final String displayName;

  /// Optional avatar CDN URL.
  final String avatarUrl;

  /// Whether the app is currently operating in offline cache mode.
  final bool isOffline;

  /// Count of local mutations waiting to synchronize.
  final int pendingSyncCount;

  /// Whether a manual sync operation is currently executing.
  final bool isSyncing;

  /// Callback invoked when the reader taps the sync status badge.
  final VoidCallback onSyncTap;

  /// Callback invoked when the reader taps their avatar, or `null` when static.
  final VoidCallback? onProfileTap;

  /// Optional trailing actions shown on desktop/dashboard-only shells.
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final now = DateTime.now();

    return SafeArea(
      bottom: false,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onProfileTap != null)
            Semantics(
              label: 'Open profile',
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: onProfileTap,
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: palette.surfaceTinted,
                  backgroundImage: avatarUrl.isNotEmpty
                      ? CachedNetworkImageProvider(avatarUrl)
                      : null,
                  child: avatarUrl.isEmpty
                      ? Text(
                          displayName.trim().isNotEmpty
                              ? displayName.trim()[0].toUpperCase()
                              : 'R',
                          style: BookNestTypography.serif(
                            fontSize: 18,
                            color: palette.inkPrimary,
                          ),
                        )
                      : null,
                ),
              ),
            )
          else
            CircleAvatar(
              radius: 22,
              backgroundColor: palette.surfaceTinted,
              backgroundImage: avatarUrl.isNotEmpty
                  ? CachedNetworkImageProvider(avatarUrl)
                  : null,
              child: avatarUrl.isEmpty
                  ? Text(
                      displayName.trim().isNotEmpty
                          ? displayName.trim()[0].toUpperCase()
                          : 'R',
                      style: BookNestTypography.serif(
                        fontSize: 18,
                        color: palette.inkPrimary,
                      ),
                    )
                  : null,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMMM yyyy').format(now),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BookNestTypography.serif(
                    fontSize: 28,
                    color: palette.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$displayName · Reading Dashboard',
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
          if (isOffline || pendingSyncCount > 0) ...[
            const SizedBox(width: 8),
            SyncStatusPill(
              isOffline: isOffline,
              pendingCount: pendingSyncCount,
              onTap: isSyncing ? null : onSyncTap,
            ),
          ],
          ...extraActions,
        ],
      ),
    );
  }
}
