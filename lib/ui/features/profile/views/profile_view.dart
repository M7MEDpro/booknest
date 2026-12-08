import 'dart:convert';
import 'dart:io';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/editorial_empty_state.dart';
import 'package:booknest/ui/features/profile/view_models/profile_view_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Reader profile, annual reading goal, tier badges, theme, and sync settings.
class ProfileView extends ConsumerStatefulWidget {
  /// Creates a [ProfileView].
  const ProfileView({super.key});

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  int _goalDraft = 24;
  String _themeDraft = 'system';
  bool _isPublicDraft = true;
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(profileViewModelProvider.notifier).load();
      _syncDrafts();
    });
  }

  void _syncDrafts() {
    final profile = ref.read(profileViewModelProvider).profile;
    if (profile != null && mounted) {
      setState(() {
        _nameController.text = profile.displayName;
        _usernameController.text = profile.username;
        _bioController.text = profile.bio;
        _goalDraft = profile.annualReadingGoal;
        _themeDraft = profile.themeMode;
        _isPublicDraft = profile.isPublic;
        _hydrated = true;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 400,
      imageQuality: 85,
    );
    if (file == null) {
      return;
    }
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
    await ref
        .read(profileViewModelProvider.notifier)
        .uploadAvatar(bytes: bytes, fileExtension: ext);
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    final state = ref.watch(profileViewModelProvider);
    final notifier = ref.read(profileViewModelProvider.notifier);
    final profile = state.profile;

    if (!_hydrated && profile != null) {
      _nameController.text = profile.displayName;
      _usernameController.text = profile.username;
      _bioController.text = profile.bio;
      _goalDraft = profile.annualReadingGoal;
      _themeDraft = profile.themeMode;
      _isPublicDraft = profile.isPublic;
      _hydrated = true;
    }
    final isFullyOffline = ref.watch(fullyOfflineModeProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final bottomPadding = constraints.maxWidth > 600 ? 32.0 : 108.0;
        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20.w.clamp(16, 28),
              16,
              20.w.clamp(16, 28),
              bottomPadding,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Profile & Goals',
                            style: BookNestTypography.serif(
                              fontSize: 28,
                              color: palette.inkPrimary,
                            ),
                          ),
                        ),
                        SyncStatusPill(
                          isOffline: state.isOffline,
                          pendingCount: state.pendingSyncCount,
                          onTap: notifier.syncPendingChanges,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 84,
                            height: 84,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CircleAvatar(
                                  radius: 36,
                                  backgroundColor: palette.teal.withValues(
                                    alpha: 0.14,
                                  ),
                                  backgroundImage:
                                      (profile?.avatarUrl ?? '').isNotEmpty
                                      ? CachedNetworkImageProvider(
                                          profile!.avatarUrl,
                                        )
                                      : null,
                                  child: (profile?.avatarUrl ?? '').isEmpty
                                      ? Text(
                                          (profile?.displayName
                                                      .trim()
                                                      .isNotEmpty ??
                                                  false)
                                              ? profile!.displayName
                                                    .trim()[0]
                                                    .toUpperCase()
                                              : 'R',
                                          style: BookNestTypography.serif(
                                            fontSize: 26,
                                            color: palette.teal,
                                          ),
                                        )
                                      : null,
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: IconButton(
                                    tooltip: 'Change profile photo',
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    style: IconButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      padding: EdgeInsets.zero,
                                    ),
                                    onPressed: _pickAvatar,
                                    icon: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: palette.surface,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        LucideIcons.camera,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.displayName ?? 'Reader',
                                  style: BookNestTypography.serif(
                                    fontSize: 22,
                                    color: palette.inkPrimary,
                                  ),
                                ),
                                Text(
                                  profile?.email ?? '',
                                  style: BookNestTypography.sans(
                                    fontSize: 13,
                                    color: palette.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${state.earnedTier.title} · ${state.completedBooksCount} books finished',
                                  style: BookNestTypography.sans(
                                    fontSize: 12,
                                    color: palette.terracotta,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (state.statusMessage != null)
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.sage.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: palette.sage.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            state.statusMessage!,
                            style: BookNestTypography.sans(
                              fontSize: 12.5,
                              color: palette.inkPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reader Preferences',
                            style: BookNestTypography.serif(
                              fontSize: 19,
                              color: palette.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const ValueKey('profile_name_input'),
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Display name',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const ValueKey('profile_username_input'),
                            controller: _usernameController,
                            decoration: const InputDecoration(
                              labelText: 'Public handle (@username)',
                              prefixText: '@',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const ValueKey('profile_bio_input'),
                            controller: _bioController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Public reader bio',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Public MyAnimeList-style profile',
                                      style: BookNestTypography.sans(
                                        fontSize: 13.5,
                                        color: palette.inkPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Allow others to view your catalog and reviews at /u/${_usernameController.text.trim().isEmpty ? 'username' : _usernameController.text.trim().toLowerCase()}',
                                      style: BookNestTypography.sans(
                                        fontSize: 12,
                                        color: palette.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Switch.adaptive(
                                key: const ValueKey('profile_public_switch'),
                                value: _isPublicDraft,
                                onChanged: (v) =>
                                    setState(() => _isPublicDraft = v),
                              ),
                            ],
                          ),
                          if ((profile?.username ?? '').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  key: const ValueKey(
                                    'profile_view_public_btn',
                                  ),
                                  onPressed: () =>
                                      context.push('/u/${profile!.username}'),
                                  icon: const Icon(LucideIcons.globe, size: 15),
                                  label: const Text('View public profile'),
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey(
                                    'profile_copy_public_link_btn',
                                  ),
                                  onPressed: () async {
                                    final link =
                                        'https://booknest-dashboard-opal.vercel.app/u/${profile!.username}';
                                    await Clipboard.setData(
                                      ClipboardData(text: link),
                                    );
                                    if (!context.mounted) {
                                      return;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Copied link: $link'),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    LucideIcons.share2,
                                    size: 15,
                                  ),
                                  label: const Text('Copy share link'),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'Annual Reading Goal',
                                  style: BookNestTypography.sans(
                                    fontSize: 13.5,
                                    color: palette.inkPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$_goalDraft books / year',
                                  key: const ValueKey('profile_goal_value'),
                                  style: BookNestTypography.sans(
                                    fontSize: 14,
                                    color: palette.terracotta,
                                    fontWeight: FontWeight.w700,
                                    tabularFigures: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Slider(
                            key: const ValueKey('profile_goal_slider'),
                            value: _goalDraft.clamp(1, 150).toDouble(),
                            min: 1,
                            max: 150,
                            divisions: 149,
                            semanticFormatterCallback: (v) =>
                                '${v.round()} books per year',
                            activeColor: palette.terracotta,
                            onChanged: (v) =>
                                setState(() => _goalDraft = v.round()),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Appearance Theme',
                            style: BookNestTypography.sans(
                              fontSize: 13.5,
                              color: palette.inkPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<String>(
                            key: const ValueKey('profile_theme_selector'),
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: 'system',
                                label: Text('System'),
                                icon: Icon(LucideIcons.monitor, size: 15),
                              ),
                              ButtonSegment(
                                value: 'light',
                                label: Text('Light'),
                                icon: Icon(LucideIcons.sun, size: 15),
                              ),
                              ButtonSegment(
                                value: 'dark',
                                label: Text('Dark'),
                                icon: Icon(LucideIcons.moon, size: 15),
                              ),
                            ],
                            selected: {_themeDraft},
                            onSelectionChanged: (values) =>
                                setState(() => _themeDraft = values.first),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              key: const ValueKey('save_profile_btn'),
                              onPressed: state.isSaving
                                  ? null
                                  : () => notifier.savePreferences(
                                      displayName: _nameController.text,
                                      annualGoal: _goalDraft,
                                      themeMode: _themeDraft,
                                      username: _usernameController.text,
                                      bio: _bioController.text,
                                      isPublic: _isPublicDraft,
                                    ),
                              child: Text(
                                state.isSaving ? 'Saving…' : 'Save Preferences',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Reading Tier Badges',
                      style: BookNestTypography.serif(
                        fontSize: 20,
                        color: palette.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: constraints.maxWidth >= 600 ? 4 : 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.35,
                      children: [
                        for (final tier in ReadingTierBadge.values)
                          _TierBadgeCard(
                            tier: tier,
                            unlocked:
                                state.completedBooksCount >= tier.minBooks,
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (!kIsWeb) ...[
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Local Database & Offline Mode',
                              style: BookNestTypography.serif(
                                fontSize: 19,
                                color: palette.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Fully Offline Mode',
                                        style: BookNestTypography.sans(
                                          fontSize: 13.5,
                                          color: palette.inkPrimary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Use local Hive storage exclusively without Supabase requests',
                                        style: BookNestTypography.sans(
                                          fontSize: 12,
                                          color: palette.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Switch.adaptive(
                                  key: const ValueKey(
                                    'fully_offline_mode_switch',
                                  ),
                                  value: isFullyOffline,
                                  onChanged: state.isSaving
                                      ? null
                                      : (value) =>
                                            notifier.setFullyOfflineMode(value),
                                ),
                              ],
                            ),
                            if (isFullyOffline) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      key: const ValueKey('export_backup_btn'),
                                      onPressed: state.isSaving
                                          ? null
                                          : () => _openExportBackupDialog(
                                              context,
                                              notifier,
                                            ),
                                      icon: const Icon(
                                        LucideIcons.download,
                                        size: 16,
                                      ),
                                      label: const Text('Export'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const ValueKey('import_backup_btn'),
                                      onPressed: state.isSaving
                                          ? null
                                          : () => _openImportBackupDialog(
                                              context,
                                              notifier,
                                            ),
                                      icon: const Icon(
                                        LucideIcons.upload,
                                        size: 16,
                                      ),
                                      label: const Text('Import'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('profile_sync_now_btn'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            onPressed: state.isSaving
                                ? null
                                : notifier.syncPendingChanges,
                            icon: const Icon(LucideIcons.refreshCw, size: 16),
                            label: const Text(
                              'Sync Now',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('sign_out_btn'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.crimson,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            onPressed: notifier.signOut,
                            icon: const Icon(LucideIcons.logOut, size: 16),
                            label: const Text(
                              'Sign Out',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openExportBackupDialog(
    BuildContext context,
    ProfileViewModel notifier,
  ) async {
    final result = await notifier.exportBackup();
    const encoder = JsonEncoder.withIndent('  ');
    final prettyJson = encoder.convert(result.payload);
    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export local Hive backup'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (result.filePath != null) ...[
                  Text(
                    'Saved to device:',
                    style: BookNestTypography.sans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: BookNestPalette.of(context).inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    result.filePath!,
                    style: BookNestTypography.sans(
                      fontSize: 11.5,
                      color: BookNestPalette.of(context).inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SelectableText(
                  prettyJson.length > 600
                      ? '${prettyJson.substring(0, 600)}...'
                      : prettyJson,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: prettyJson));
              if (!context.mounted) {
                return;
              }
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Backup JSON copied to clipboard'),
                ),
              );
            },
            child: const Text('Copy JSON'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _openImportBackupDialog(
    BuildContext context,
    ProfileViewModel notifier,
  ) async {
    final fileService = ref.read(localBackupFileServiceProvider);
    final files = await fileService.listBackupFiles();
    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _ImportBackupDialog(
        backupFiles: files,
        onReadFile: fileService.readBackupFile,
        onImport: (payload) async {
          await notifier.importBackup(payload);
          _syncDrafts();
        },
      ),
    );
  }
}

class _ImportBackupDialog extends StatefulWidget {
  const _ImportBackupDialog({
    required this.backupFiles,
    required this.onReadFile,
    required this.onImport,
  });

  final List<File> backupFiles;
  final Future<Map<String, dynamic>> Function(String path) onReadFile;
  final Future<void> Function(Map<String, dynamic> payload) onImport;

  @override
  State<_ImportBackupDialog> createState() => _ImportBackupDialogState();
}

class _ImportBackupDialogState extends State<_ImportBackupDialog> {
  final TextEditingController _jsonController = TextEditingController();
  String? _error;
  bool _importing = false;

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  Future<void> _runImport(Map<String, dynamic> payload) async {
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      await widget.onImport(payload);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _importing = false;
          _error = 'Invalid backup payload: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return AlertDialog(
      title: const Text('Import local Hive backup'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.backupFiles.isNotEmpty) ...[
                Text(
                  'Saved backup files on device:',
                  style: BookNestTypography.sans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.inkPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                for (final file in widget.backupFiles.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: OutlinedButton(
                      onPressed: _importing
                          ? null
                          : () async {
                              final map = await widget.onReadFile(file.path);
                              await _runImport(map);
                            },
                      child: Text(
                        file.path.split(Platform.pathSeparator).last,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              TextField(
                key: const ValueKey('import_backup_json_input'),
                controller: _jsonController,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'Or paste BookNest JSON backup',
                  errorText: _error,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _importing ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('confirm_import_backup_btn'),
          onPressed: _importing
              ? null
              : () async {
                  try {
                    final decoded = jsonDecode(_jsonController.text.trim());
                    if (decoded is! Map<String, dynamic>) {
                      throw const FormatException(
                        'Root JSON must be an object',
                      );
                    }
                    await _runImport(decoded);
                  } catch (error) {
                    setState(() => _error = 'Invalid JSON: $error');
                  }
                },
          child: Text(_importing ? 'Importing…' : 'Restore Backup'),
        ),
      ],
    );
  }
}

class _TierBadgeCard extends StatelessWidget {
  const _TierBadgeCard({required this.tier, required this.unlocked});

  final ReadingTierBadge tier;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final palette = BookNestPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: unlocked ? palette.surface : palette.surfaceTinted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unlocked ? palette.gold : palette.border,
          width: unlocked ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(
                unlocked ? LucideIcons.award : LucideIcons.lock,
                size: 17,
                color: unlocked ? palette.gold : palette.inkMuted,
              ),
              const SizedBox(width: 6),
              Text(
                unlocked ? 'Unlocked' : 'Locked',
                style: BookNestTypography.sans(
                  fontSize: 10.5,
                  color: unlocked ? palette.sage : palette.inkMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tier.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 12.5,
              color: unlocked ? palette.inkPrimary : palette.inkMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            tier.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookNestTypography.sans(
              fontSize: 11,
              color: palette.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
