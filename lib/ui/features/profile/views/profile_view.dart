import 'dart:convert';
import 'dart:io';

import 'package:booknest/app/providers/app_providers.dart';
import 'package:booknest/domain/models/user_profile.dart';
import 'package:booknest/ui/core/theme/booknest_colors.dart';
import 'package:booknest/ui/core/theme/booknest_typography.dart';
import 'package:booknest/ui/core/widgets/booknest_skeleton.dart';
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

/// Reader Settings, public MAL-style handle, annual reading goal, theme, and JSON backup.
class ProfileView extends ConsumerStatefulWidget {
  /// Creates a [ProfileView].
  const ProfileView({super.key, this.isSettingsPage = false});

  /// Uses `"Settings"` page header wording when displayed in desktop Settings route.
  final bool isSettingsPage;

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _goalController = TextEditingController(
    text: '24',
  );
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
        _goalController.text = '${profile.annualReadingGoal}';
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
    _goalController.dispose();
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

  InputDecoration _settingsInputDecoration(
    BookNestPalette palette, {
    required String labelText,
    String? hintText,
    String? helperText,
    String? prefixText,
    IconData? prefixIcon,
  }) {
    final enabledBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: palette.inkMuted.withValues(alpha: 0.35),
      ),
    );
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      helperText: helperText,
      prefixText: prefixText,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 17) : null,
      filled: true,
      fillColor: palette.canvas,
      enabledBorder: enabledBorder,
      border: enabledBorder,
    );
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
      _goalController.text = '${profile.annualReadingGoal}';
      _themeDraft = profile.themeMode;
      _isPublicDraft = profile.isPublic;
      _hydrated = true;
    }

    final liveHandle = ProfileViewModel.normalizeHandle(
      _usernameController.text,
    );
    final shareSlug = liveHandle.isNotEmpty
        ? liveHandle
        : (profile?.username ?? '');

    return LayoutBuilder(
      builder: (context, constraints) {
        final bottomPadding =
            widget.isSettingsPage || constraints.maxWidth > 600 ? 40.0 : 108.0;
        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20.w.clamp(16, 28),
              20,
              20.w.clamp(16, 28),
              bottomPadding,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isSettingsPage ? 'Settings' : 'Profile & Settings',
                      key: const ValueKey('settings_page_title'),
                      style: BookNestTypography.serif(
                        fontSize: 28,
                        color: palette.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage your reader identity, public @handle, annual reading goal, and appearance.',
                      style: BookNestTypography.sans(
                        fontSize: 13.5,
                        color: palette.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (profile == null)
                      const SettingsSkeleton()
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 80,
                              height: 80,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CircleAvatar(
                                    radius: 36,
                                    backgroundColor: palette.teal.withValues(
                                      alpha: 0.14,
                                    ),
                                    backgroundImage:
                                        profile.avatarUrl.isNotEmpty
                                        ? CachedNetworkImageProvider(
                                            profile.avatarUrl,
                                          )
                                        : null,
                                    child: profile.avatarUrl.isEmpty
                                        ? Text(
                                            profile.displayName
                                                    .trim()
                                                    .isNotEmpty
                                                ? profile.displayName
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
                                    profile.displayName,
                                    style: BookNestTypography.serif(
                                      fontSize: 22,
                                      color: palette.inkPrimary,
                                    ),
                                  ),
                                  if (profile.username.isNotEmpty)
                                    Text(
                                      '@${profile.username}',
                                      style: BookNestTypography.sans(
                                        fontSize: 13,
                                        color: palette.teal,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  Text(
                                    profile.email,
                                    style: BookNestTypography.sans(
                                      fontSize: 12.5,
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
                      const SizedBox(height: 16),
                      if (state.statusMessage != null)
                        Semantics(
                          liveRegion: true,
                          container: true,
                          child: Container(
                            key: const ValueKey('settings_status_banner'),
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color:
                                  (state.isError
                                          ? palette.crimson
                                          : palette.sage)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    (state.isError
                                            ? palette.crimson
                                            : palette.sage)
                                        .withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  state.isError
                                      ? LucideIcons.circleAlert
                                      : LucideIcons.circleCheck,
                                  size: 16,
                                  color: state.isError
                                      ? palette.crimson
                                      : palette.sage,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    state.statusMessage!,
                                    style: BookNestTypography.sans(
                                      fontSize: 12.5,
                                      color: state.isError
                                          ? palette.crimson
                                          : palette.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Account & Public Profile',
                              style: BookNestTypography.serif(
                                fontSize: 19,
                                color: palette.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const ValueKey('profile_name_input'),
                              controller: _nameController,
                              decoration: _settingsInputDecoration(
                                palette,
                                labelText: 'Display name',
                                prefixIcon: LucideIcons.user,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const ValueKey('profile_username_input'),
                              controller: _usernameController,
                              autocorrect: false,
                              enableSuggestions: false,
                              onChanged: (_) => setState(() {}),
                              decoration: _settingsInputDecoration(
                                palette,
                                labelText: 'Public handle (@username)',
                                hintText: 'e.g. mohamed-reads',
                                helperText:
                                    '3–32 lowercase letters, numbers, - or _',
                                prefixText: '@',
                                prefixIcon: LucideIcons.atSign,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const ValueKey('profile_bio_input'),
                              controller: _bioController,
                              maxLines: 3,
                              decoration: _settingsInputDecoration(
                                palette,
                                labelText: 'Public reader bio',
                                hintText:
                                    'Share your favorite genres, authors, or reading philosophy.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                        shareSlug.isEmpty
                                            ? 'Set a handle above to unlock your shareable /u/username page'
                                            : 'booknest-dashboard-opal.vercel.app/u/$shareSlug',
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
                            if (profile.username.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                      'profile_view_public_btn',
                                    ),
                                    onPressed: () =>
                                        context.push('/u/${profile.username}'),
                                    icon: const Icon(
                                      LucideIcons.globe,
                                      size: 15,
                                    ),
                                    label: const Text('View public profile'),
                                  ),
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                      'profile_copy_public_link_btn',
                                    ),
                                    onPressed: () async {
                                      final link =
                                          'https://booknest-dashboard-opal.vercel.app/u/${profile.username}';
                                      await Clipboard.setData(
                                        ClipboardData(text: link),
                                      );
                                      if (!context.mounted) {
                                        return;
                                      }
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reading Goal & Appearance',
                              style: BookNestTypography.serif(
                                fontSize: 19,
                                color: palette.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const ValueKey('profile_goal_input'),
                                    controller: _goalController,
                                    keyboardType: TextInputType.number,
                                    onChanged: (value) {
                                      final parsed = int.tryParse(value.trim());
                                      if (parsed != null &&
                                          parsed >= 1 &&
                                          parsed <= 1000) {
                                        setState(() => _goalDraft = parsed);
                                      }
                                    },
                                    decoration: _settingsInputDecoration(
                                      palette,
                                      labelText: 'Annual Reading Goal (books)',
                                      prefixIcon: LucideIcons.target,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    '$_goalDraft / yr',
                                    key: const ValueKey('profile_goal_value'),
                                    style: BookNestTypography.sans(
                                      fontSize: 14,
                                      color: palette.terracotta,
                                      fontWeight: FontWeight.w700,
                                      tabularFigures: true,
                                    ),
                                  ),
                                ),
                              ],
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
                              onChanged: (v) {
                                final rounded = v.round();
                                setState(() {
                                  _goalDraft = rounded;
                                  _goalController.text = '$rounded';
                                });
                              },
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
                              onSelectionChanged: (values) {
                                final chosen = values.first;
                                setState(() => _themeDraft = chosen);
                                notifier.updateThemeImmediately(chosen);
                              },
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                key: const ValueKey('save_profile_btn'),
                                onPressed: state.isSaving
                                    ? null
                                    : () async {
                                        final parsedGoal = int.tryParse(
                                          _goalController.text.trim(),
                                        );
                                        final ok = await notifier
                                            .savePreferences(
                                              displayName: _nameController.text,
                                              annualGoal:
                                                  parsedGoal ?? _goalDraft,
                                              themeMode: _themeDraft,
                                              username:
                                                  _usernameController.text,
                                              bio: _bioController.text,
                                              isPublic: _isPublicDraft,
                                            );
                                        if (ok) {
                                          _syncDrafts();
                                        }
                                      },
                                icon: const Icon(LucideIcons.check, size: 16),
                                label: Text(
                                  state.isSaving
                                      ? 'Saving…'
                                      : 'Save Preferences',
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
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Library Data & Backup',
                              style: BookNestTypography.serif(
                                fontSize: 19,
                                color: palette.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Export your personal catalog, reading sessions, and quotes as JSON, or restore from a backup file.',
                              style: BookNestTypography.sans(
                                fontSize: 12.5,
                                color: palette.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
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
                                    label: const Text('Export Backup'),
                                  ),
                                ),
                                const SizedBox(width: 12),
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
                                    label: const Text('Import Backup'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('sign_out_btn'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.crimson,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          onPressed: notifier.signOut,
                          icon: const Icon(LucideIcons.logOut, size: 16),
                          label: const Text('Sign Out'),
                        ),
                      ),
                    ],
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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Export BookNest Backup'),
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
                      color: BookNestPalette.of(dialogContext).inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    result.filePath!,
                    style: BookNestTypography.sans(
                      fontSize: 11.5,
                      color: BookNestPalette.of(dialogContext).inkSecondary,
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
              if (!dialogContext.mounted) {
                return;
              }
              Navigator.of(dialogContext).pop();
              if (!context.mounted) {
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Backup JSON copied to clipboard'),
                ),
              );
            },
            child: const Text('Copy JSON'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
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
    final files = kIsWeb ? const <File>[] : await fileService.listBackupFiles();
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
      title: const Text('Import BookNest Backup'),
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
