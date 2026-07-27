import 'dart:io';

import 'package:path/path.dart' as p;

import 'x_log_directory.dart';
import 'x_log_file.dart';
import 'x_logger_config.dart';

class XLogExportService {
  XLogExportService(this.config) : _directory = XLogDirectory(config);

  final XLoggerConfig config;
  final XLogDirectory _directory;

  Future<String> logFolderPath() async =>
      (await _directory.resolveDirectory()).path;

  Future<List<XLogFileGroup>> loadGroups() async {
    final root = await _directory.resolveDirectory();
    final appId = await _directory.resolveAppIdentifier();
    final files = await _collectFiles(root);
    final grouped = <String, List<File>>{};

    for (final file in files) {
      final name = p.basename(file.path);
      if (!name.endsWith('.txt')) continue;
      final typeKey = _typeKeyForFileName(name);
      if (typeKey == null) continue;
      grouped.putIfAbsent(typeKey, () => []).add(file);
    }

    final result =
        grouped.entries.map((entry) {
          final logFiles = entry.value.map(XLogFileGroup.fromFile).toList()
            ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
          final suffix = entry.key.startsWith('${appId}_')
              ? entry.key.substring(appId.length + 1)
              : entry.key;
          return XLogFileGroup(
            appIdentifier: appId,
            suffix: suffix,
            typeKey: entry.key,
            displayName: _displayName(suffix),
            files: logFiles,
          );
        }).toList()..sort((a, b) {
          final aTime =
              a.latestFile?.modifiedAt ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final bTime =
              b.latestFile?.modifiedAt ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });

    return result;
  }

  Future<List<File>> _collectFiles(Directory directory) async {
    if (!await directory.exists()) return [];
    final result = <File>[];
    await for (final entity in directory.list(recursive: true)) {
      if (entity is File) {
        result.add(entity);
      }
    }
    return result;
  }

  String? _typeKeyForFileName(String fileName) {
    final match = RegExp(r'^(.*)_\d{14}(\d{6})?\.txt$').firstMatch(fileName);
    return match?.group(1);
  }

  String _displayName(String suffix) {
    return suffix
        .split('_')
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}
