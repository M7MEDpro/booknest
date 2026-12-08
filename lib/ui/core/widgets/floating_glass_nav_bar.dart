import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_motion.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Destination descriptor for BookNest's primary shell navigation.
class BookNestNavDestination {
  /// Creates a [BookNestNavDestination].
  const BookNestNavDestination({
    required this.label,
    required this.icon,
    required this.keyName,
  });

  /// Short navigation label.
  final String label;

  /// Lucide stroke icon representing the destination.
  final IconData icon;

  /// Widget test key suffix for deterministic E2E navigation.
  final String keyName;
}

/// Adaptive editorial shell navigation using a clean hairline bottom dock on
/// compact screens and a fixed navigation rail on screens wider than `600px`.
class AdaptiveBookNestShell extends StatelessWidget {
  /// Creates an [AdaptiveBookNestShell].
  const AdaptiveBookNestShell({
    super.key,
    required this.currentIndex,
    required this.onSelectIndex,
    required this.onQuickAddBook,
    required this.body,
  });

  /// Active branch index (`0..3`).
  final int currentIndex;

  /// Callback invoked when the reader selects a navigation tab.
  final ValueChanged<int> onSelectIndex;

  /// Callback invoked when tapping the quick-add book button.
  final VoidCallback onQuickAddBook;

  /// Nested route body widget rendered inside the shell.
  final Widget body;

  /// Primary four-tab navigation architecture.
  static const List<BookNestNavDestination> destinations = [
    BookNestNavDestination(
      label: 'Dashboard',
      icon: LucideIcons.layoutDashboard,
      keyName: 'nav_dashboard',
    ),
    BookNestNavDestination(
      label: 'Library',
      icon: LucideIcons.libraryBig,
      keyName: 'nav_library',
    ),
    BookNestNavDestination(
      label: 'Analytics',
      icon: LucideIcons.chartColumn,
      keyName: 'nav_analytics',
    ),
    BookNestNavDestination(
      label: 'Profile',
      icon: LucideIcons.user,
      keyName: 'nav_profile',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 600) {
          return Scaffold(
            backgroundColor: palette.canvas,
            body: Row(
              children: [
                NavigationRail(
                  backgroundColor: palette.surface,
                  selectedIndex: currentIndex,
                  onDestinationSelected: onSelectIndex,
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: palette.terracotta.withValues(alpha: 0.14),
                  leading: Padding(
                    padding: EdgeInsets.only(top: 16.h, bottom: 20.h),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: palette.teal,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            LucideIcons.bookOpen,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FloatingActionButton.small(
                          key: const ValueKey('quick_add_book_fab'),
                          heroTag: 'rail_add_book',
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primary,
                          foregroundColor: Colors.white,
                          onPressed: onQuickAddBook,
                          tooltip: 'Add Book',
                          child: const Icon(LucideIcons.plus, size: 18),
                        ),
                      ],
                    ),
                  ),
                  destinations: [
                    for (final dest in destinations)
                      NavigationRailDestination(
                        icon: Icon(
                          dest.icon,
                          key: ValueKey(dest.keyName),
                          size: 18,
                        ),
                        selectedIcon: Icon(
                          dest.icon,
                          color: palette.terracotta,
                          size: 18,
                        ),
                        label: Text(dest.label),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, color: palette.border),
                Expanded(child: body),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: palette.canvas,
          body: Stack(
            children: [
              Positioned.fill(child: body),
              Positioned(
                left: 16.w,
                right: 16.w,
                bottom: 12.h + MediaQuery.paddingOf(context).bottom,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 60),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                          boxShadow: isLight
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 24,
                                    offset: const Offset(0, 8),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            for (var i = 0; i < destinations.length; i++)
                              _DockNavItem(
                                destination: destinations[i],
                                selected: i == currentIndex,
                                onTap: () => onSelectIndex(i),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      label: 'Add Book',
                      button: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: isLight
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ]
                              : null,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            key: const ValueKey('quick_add_book_fab'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: onQuickAddBook,
                            child: const SizedBox(
                              width: 56,
                              height: 56,
                              child: Icon(
                                LucideIcons.plus,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DockNavItem extends StatelessWidget {
  const _DockNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final BookNestNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: destination.label,
        child: InkWell(
          key: ValueKey(destination.keyName),
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: AnimatedContainer(
            duration: BookNestMotion.feedbackDuration,
            curve: BookNestMotion.easeOut,
            constraints: const BoxConstraints(minHeight: 48),
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? palette.surfaceTinted : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  destination.icon,
                  size: 18,
                  color: selected ? palette.terracotta : palette.inkSecondary,
                ),
                const SizedBox(height: 2),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BookNestTypography.sans(
                    fontSize: 11,
                    color: selected ? palette.inkPrimary : palette.inkSecondary,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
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
