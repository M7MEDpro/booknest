import 'dart:io';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/shelf_status.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/book_cover_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:uuid/uuid.dart';

/// Screen for adding a new book (via ISBN scan, lookup, or manual entry) or editing one.
class AddEditBookView extends ConsumerStatefulWidget {
  /// Creates an [AddEditBookView].
  const AddEditBookView({super.key, this.bookId});

  /// Identifier of the book being edited, or `null` when creating a new book.
  final String? bookId;

  @override
  ConsumerState<AddEditBookView> createState() => _AddEditBookViewState();
}

class _AddEditBookViewState extends ConsumerState<AddEditBookView> {
  final _formKey = GlobalKey<FormState>();
  final _isbnController = TextEditingController();
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _pagesController = TextEditingController(text: '280');
  final _currentPageController = TextEditingController(text: '0');
  final _genreController = TextEditingController(text: 'Fiction');
  final _yearController = TextEditingController();
  final _publisherController = TextEditingController();
  final _coverUrlController = TextEditingController();
  final _descriptionController = TextEditingController();

  ShelfStatus _shelfStatus = ShelfStatus.wantToRead;
  final Set<String> _selectedCustomShelves = {};
  bool _saving = false;
  bool _initializedFromExisting = false;
  late final String _draftBookId;

  bool get _supportsBarcodeCamera =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    _draftBookId = widget.bookId ?? const Uuid().v4();
    Future.microtask(_loadExistingIfNeeded);
  }

  Future<void> _loadExistingIfNeeded() async {
    final notifier = ref.read(libraryViewModelProvider.notifier);
    if (ref.read(libraryViewModelProvider).shelves.isEmpty) {
      await notifier.loadLibrary();
    }
    if (!mounted || widget.bookId == null || _initializedFromExisting) {
      return;
    }
    final existing = ref
        .read(libraryViewModelProvider)
        .findBookById(widget.bookId!);
    if (existing != null) {
      _initializedFromExisting = true;
      setState(() {
        _isbnController.text = existing.isbn;
        _titleController.text = existing.title;
        _authorController.text = existing.author;
        _pagesController.text = existing.totalPages.toString();
        _currentPageController.text = existing.currentPage.toString();
        _genreController.text = existing.genre;
        _yearController.text = existing.publicationYear?.toString() ?? '';
        _publisherController.text = existing.publisher;
        _coverUrlController.text = existing.coverUrl;
        _descriptionController.text = existing.description;
        _shelfStatus = existing.shelfStatus;
        _selectedCustomShelves
          ..clear()
          ..addAll(existing.customShelfIds);
      });
    }
  }

  @override
  void dispose() {
    _isbnController.dispose();
    _titleController.dispose();
    _authorController.dispose();
    _pagesController.dispose();
    _currentPageController.dispose();
    _genreController.dispose();
    _yearController.dispose();
    _publisherController.dispose();
    _coverUrlController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _lookupIsbn() async {
    final isbn = _isbnController.text.trim();
    if (isbn.isEmpty) {
      return;
    }
    final metadata = await ref
        .read(libraryViewModelProvider.notifier)
        .lookupByIsbn(isbn);
    if (!mounted) {
      return;
    }
    if (metadata == null) {
      final err = ref.read(libraryViewModelProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'ISBN metadata not found.')),
      );
      return;
    }

    setState(() {
      _isbnController.text = metadata.isbn;
      _titleController.text = metadata.title;
      _authorController.text = metadata.author;
      _pagesController.text = metadata.totalPages.toString();
      _genreController.text = metadata.genre;
      _publisherController.text = metadata.publisher;
      _yearController.text = metadata.publicationYear?.toString() ?? '';
      _coverUrlController.text = metadata.coverUrl;
      if (metadata.description.isNotEmpty) {
        _descriptionController.text = metadata.description;
      }
    });
  }

  Future<void> _scanIsbnBarcode() async {
    var handled = false;
    final scanned = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SizedBox(
          height: 380,
          child: Column(
            children: [
              AppBar(
                title: const Text('Scan Book ISBN Barcode'),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                    tooltip: 'Close barcode scanner',
                    icon: const Icon(LucideIcons.x),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Expanded(
                child: MobileScanner(
                  onDetect: (capture) {
                    if (handled) {
                      return;
                    }
                    final code = capture.barcodes.firstOrNull?.rawValue;
                    if (code != null && code.trim().isNotEmpty) {
                      handled = true;
                      Navigator.of(context).pop(code.trim());
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (scanned != null && scanned.isNotEmpty) {
      _isbnController.text = scanned;
      await _lookupIsbn();
    }
  }

  Future<void> _pickAndUploadCover() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      imageQuality: 85,
    );
    if (file == null) {
      return;
    }
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
    final url = await ref
        .read(libraryViewModelProvider.notifier)
        .uploadCoverImage(
          bookId: _draftBookId,
          bytes: bytes,
          fileExtension: ext,
        );
    if (url != null && mounted) {
      setState(() => _coverUrlController.text = url);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final totalPages = int.tryParse(_pagesController.text.trim()) ?? 280;
    final currentPage = int.tryParse(_currentPageController.text.trim()) ?? 0;

    setState(() => _saving = true);
    final saved = await ref
        .read(libraryViewModelProvider.notifier)
        .saveBook(
          existingBookId: widget.bookId,
          draftBookId: _draftBookId,
          title: _titleController.text,
          author: _authorController.text,
          isbn: _isbnController.text,
          totalPages: totalPages,
          currentPage: currentPage,
          coverUrl: _coverUrlController.text,
          shelfStatus: _shelfStatus,
          genre: _genreController.text,
          publicationYear: int.tryParse(_yearController.text.trim()),
          publisher: _publisherController.text,
          description: _descriptionController.text,
          customShelfIds: _selectedCustomShelves.toList(),
        );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    if (saved != null) {
      context.pop(saved.bookId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final libState = ref.watch(libraryViewModelProvider);
    final customShelves = libState.shelves.where((s) => !s.isDefault).toList();
    final isEditing = widget.bookId != null;

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Book' : 'Add Book to Library'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.surfaceTinted,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick ISBN Lookup',
                          style: BookNestTypography.serif(
                            fontSize: 18,
                            color: palette.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Auto-fill title, author, page count, genre, and cover art via OpenLibrary & Google Books.',
                          style: BookNestTypography.sans(
                            fontSize: 12.5,
                            color: palette.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey('book_isbn_input'),
                                controller: _isbnController,
                                decoration: const InputDecoration(
                                  labelText: 'ISBN-10 or ISBN-13',
                                  hintText: '9780132350884',
                                ),
                              ),
                            ),
                            if (_supportsBarcodeCamera) ...[
                              const SizedBox(width: 8),
                              IconButton.outlined(
                                tooltip: 'Scan ISBN barcode',
                                onPressed: _scanIsbnBarcode,
                                icon: const Icon(LucideIcons.scanBarcode),
                              ),
                            ],
                            const SizedBox(width: 8),
                            FilledButton(
                              key: const ValueKey('isbn_lookup_btn'),
                              onPressed: libState.isLookingUpIsbn
                                  ? null
                                  : _lookupIsbn,
                              child: Text(
                                libState.isLookingUpIsbn
                                    ? 'Looking…'
                                    : 'Lookup',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BookCoverWidget(
                        title: _titleController.text.isEmpty
                            ? 'Book Cover'
                            : _titleController.text,
                        author: _authorController.text,
                        coverUrl: _coverUrlController.text,
                        genre: _genreController.text,
                        width: 84,
                        height: 126,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              key: const ValueKey('book_cover_url_input'),
                              controller: _coverUrlController,
                              decoration: const InputDecoration(
                                labelText: 'Cover image URL (optional)',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _pickAndUploadCover,
                              icon: const Icon(LucideIcons.upload, size: 16),
                              label: const Text('Upload Cover Photo'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('book_title_input'),
                    controller: _titleController,
                    decoration: const InputDecoration(labelText: 'Title *'),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                        ? 'Title is required'
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('book_author_input'),
                    controller: _authorController,
                    decoration: const InputDecoration(labelText: 'Author *'),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                        ? 'Author is required'
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('book_pages_input'),
                          controller: _pagesController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Total pages *',
                          ),
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Enter > 0';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('book_current_page_input'),
                          controller: _currentPageController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Current page',
                          ),
                          validator: (value) {
                            final total =
                                int.tryParse(_pagesController.text.trim()) ?? 1;
                            final cur = int.tryParse(value?.trim() ?? '') ?? 0;
                            if (cur < 0 || cur > total) {
                              return '0..$total';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('book_genre_input'),
                          controller: _genreController,
                          decoration: const InputDecoration(labelText: 'Genre'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('book_year_input'),
                          controller: _yearController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Publication year',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('book_publisher_input'),
                    controller: _publisherController,
                    decoration: const InputDecoration(
                      labelText: 'Publisher (optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Reading Shelf',
                    style: BookNestTypography.sans(
                      fontSize: 13,
                      color: palette.inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final status in ShelfStatus.values)
                        ChoiceChip(
                          key: ValueKey('add_status_${status.dbValue}'),
                          label: Text(status.displayLabel),
                          selected: _shelfStatus == status,
                          onSelected: (_) =>
                              setState(() => _shelfStatus = status),
                        ),
                    ],
                  ),
                  if (customShelves.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Custom Shelves',
                      style: BookNestTypography.sans(
                        fontSize: 13,
                        color: palette.inkSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final shelf in customShelves)
                          FilterChip(
                            label: Text(shelf.shelfName),
                            selected: _selectedCustomShelves.contains(
                              shelf.shelfId,
                            ),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedCustomShelves.add(shelf.shelfId);
                                } else {
                                  _selectedCustomShelves.remove(shelf.shelfId);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('book_description_input'),
                    controller: _descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Synopsis / notes (optional)',
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const ValueKey('save_book_btn'),
                      onPressed: _saving ? null : _save,
                      child: Text(
                        _saving
                            ? 'Saving…'
                            : (isEditing ? 'Save Changes' : 'Add to Library'),
                      ),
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
