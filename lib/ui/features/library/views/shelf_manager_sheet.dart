import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/shelf.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Modal bottom sheet for creating, renaming, and deleting custom shelves.
class ShelfManagerSheet extends ConsumerStatefulWidget {
  /// Creates a [ShelfManagerSheet].
  const ShelfManagerSheet({super.key});

  @override
  ConsumerState<ShelfManagerSheet> createState() => _ShelfManagerSheetState();
}

class _ShelfManagerSheetState extends ConsumerState<ShelfManagerSheet> {
  final _newShelfController = TextEditingController();

  @override
  void dispose() {
    _newShelfController.dispose();
    super.dispose();
  }

  Future<void> _createShelf() async {
    final name = _newShelfController.text.trim();
    if (name.isEmpty) {
      return;
    }
    await ref.read(libraryViewModelProvider.notifier).createCustomShelf(name);
    _newShelfController.clear();
  }

  Future<void> _renameShelf(Shelf shelf) async {
    final nextName = await showDialog<String>(
      context: context,
      builder: (context) => _RenameShelfDialog(initialName: shelf.shelfName),
    );
    if (nextName != null && nextName.isNotEmpty) {
      await ref
          .read(libraryViewModelProvider.notifier)
          .renameCustomShelf(shelf.shelfId, nextName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final shelves = ref.watch(libraryViewModelProvider).shelves;
    final customShelves = shelves.where((s) => !s.isDefault).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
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
          Text(
            'Manage Custom Shelves',
            style: BookNestTypography.serif(
              fontSize: 22,
              color: palette.inkPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Organize your library by topic, mood, or study syllabus.',
            style: BookNestTypography.sans(
              fontSize: 13,
              color: palette.inkSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('new_shelf_name_input'),
                  controller: _newShelfController,
                  onSubmitted: (_) => _createShelf(),
                  decoration: const InputDecoration(
                    labelText: 'New shelf name',
                    hintText: 'e.g. Software Engineering',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                key: const ValueKey('create_shelf_btn'),
                onPressed: _createShelf,
                icon: const Icon(LucideIcons.plus, size: 17),
                label: const Text('Create'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (customShelves.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No custom shelves yet. Create one above to tag books beyond your three reading statuses.',
                style: BookNestTypography.sans(
                  fontSize: 13,
                  color: palette.inkSecondary,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: customShelves.length,
                separatorBuilder: (_, _) => const Divider(height: 8),
                itemBuilder: (context, index) {
                  final shelf = customShelves[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      shelf.shelfName,
                      style: BookNestTypography.sans(
                        fontSize: 14.5,
                        color: palette.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${shelf.bookCount} ${shelf.bookCount == 1 ? 'book' : 'books'}',
                      style: BookNestTypography.sans(
                        fontSize: 12,
                        color: palette.inkSecondary,
                        tabularFigures: true,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: ValueKey('rename_shelf_${shelf.shelfId}'),
                          tooltip: 'Rename shelf',
                          onPressed: () => _renameShelf(shelf),
                          icon: Icon(
                            LucideIcons.pencil,
                            size: 17,
                            color: palette.inkSecondary,
                          ),
                        ),
                        IconButton(
                          key: ValueKey('delete_shelf_${shelf.shelfId}'),
                          tooltip: 'Delete shelf',
                          onPressed: () => ref
                              .read(libraryViewModelProvider.notifier)
                              .deleteCustomShelf(shelf.shelfId),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 17,
                            color: palette.crimson,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _RenameShelfDialog extends StatefulWidget {
  const _RenameShelfDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameShelfDialog> createState() => _RenameShelfDialogState();
}

class _RenameShelfDialogState extends State<_RenameShelfDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename Shelf'),
      content: TextField(
        key: const ValueKey('rename_shelf_input'),
        controller: _controller,
        decoration: const InputDecoration(labelText: 'Shelf name'),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('rename_shelf_confirm_btn'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
