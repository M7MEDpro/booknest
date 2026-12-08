import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

/// Persists and lists BookNest JSON backup files inside local device storage.
class LocalBackupFileService {
  /// Creates a [LocalBackupFileService].
  const LocalBackupFileService();

  /// Resolves the backup storage directory on mobile and desktop platforms.
  Future<Directory?> _backupDirectory() async {
    if (kIsWeb) {
      return null;
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(
        '${docs.path}${Platform.pathSeparator}booknest_backups',
      );
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  /// Writes [backup] JSON to a timestamped local file and returns its file path.
  Future<String?> saveBackupFile(Map<String, dynamic> backup) async {
    final dir = await _backupDirectory();
    if (dir == null) {
      return null;
    }
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File(
      '${dir.path}${Platform.pathSeparator}booknest_backup_$stamp.json',
    );
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(backup));
    return file.path;
  }

  /// Lists previously saved backup files ordered newest first.
  Future<List<File>> listBackupFiles() async {
    final dir = await _backupDirectory();
    if (dir == null) {
      return const [];
    }
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.toLowerCase().endsWith('.json'))
            .toList()
          ..sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
          );
    return files;
  }

  /// Reads and decodes a JSON backup map from [filePath].
  Future<Map<String, dynamic>> readBackupFile(String filePath) async {
    final raw = await File(filePath).readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup file must contain a JSON object.');
    }
    return decoded;
  }
}
