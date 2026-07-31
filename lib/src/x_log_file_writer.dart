import 'dart:async';
import 'dart:io';

import 'x_log_directory.dart';
import 'x_log_path.dart';
import 'x_logger_config.dart';

typedef XLogDirectoryResolved = void Function(String path);

class XLogFileWriter {
  XLogFileWriter({
    required XLoggerConfig config,
    required this._onDirectoryResolved,
  }) : _config = config,
       _directory = XLogDirectory(config);

  final XLoggerConfig _config;
  final XLogDirectory _directory;
  final XLogDirectoryResolved _onDirectoryResolved;
  final Map<String, _ActiveFile> _activeFiles = {};
  Future<void> _queue = Future<void>.value();
  Directory? _rootDir;
  String? _appIdentifier;
  bool _directoryReported = false;

  Future<String> logFolderPath() async {
    return (await _ensureRootDir()).path;
  }

  void writeRendered({
    required String? suffix,
    required DateTime time,
    required Object? error,
    required List<String> lines,
    bool addDivider = false,
  }) {
    if (lines.isEmpty) return;
    final effectiveSuffix = _sanitizeSegment(
      (suffix == null || suffix.trim().isEmpty)
          ? _config.fileDefaultSuffix
          : suffix,
    );
    final raw = _buildFileEntry(
      time: time,
      error: error,
      lines: lines,
      addDivider: addDivider,
    );

    _queue = _queue
        .then((_) => _writeRaw(effectiveSuffix, time, raw))
        .catchError((_) {});
  }

  Future<void> _writeRaw(String suffix, DateTime now, String raw) async {
    final active = await _resolveActiveFile(suffix, now);
    await active.file.writeAsString(
      raw,
      mode: FileMode.append,
      flush: _config.fileFlush,
    );
  }

  Future<_ActiveFile> _resolveActiveFile(String suffix, DateTime now) async {
    final current = _activeFiles[suffix];
    if (current != null &&
        now.difference(current.startedAt) < _config.fileRollingInterval) {
      return current;
    }

    final root = await _ensureRootDir();
    _reportDirectoryOnce(root);
    final appId = await _ensureAppIdentifier();
    final prefix = '${appId}_$suffix';
    final reusable = await _findReusableFile(
      root: root,
      prefix: prefix,
      now: now,
    );
    if (reusable != null) {
      final next = _ActiveFile(
        file: reusable.file,
        startedAt: reusable.startedAt,
      );
      _activeFiles[suffix] = next;
      return next;
    }

    final file = File(
      XLogPath.join(root.path, '${appId}_${suffix}_${_fileTimestamp(now)}.txt'),
    );
    if (!await file.exists()) {
      await file.create(recursive: true);
    }
    final next = _ActiveFile(file: file, startedAt: now);
    _activeFiles[suffix] = next;
    await _trimOldFiles(root: root, prefix: prefix);
    return next;
  }

  Future<Directory> _ensureRootDir() async {
    return _rootDir ??= await _directory.resolveDirectory();
  }

  Future<String> _ensureAppIdentifier() async {
    return _appIdentifier ??= await _directory.resolveAppIdentifier();
  }

  void _reportDirectoryOnce(Directory root) {
    if (_directoryReported) return;
    _directoryReported = true;
    _onDirectoryResolved(root.path);
  }

  Future<void> _trimOldFiles({
    required Directory root,
    required String prefix,
  }) async {
    final files = await root
        .list()
        .where(
          (entity) =>
              entity is File &&
              XLogPath.basename(entity.path).startsWith('${prefix}_'),
        )
        .cast<File>()
        .toList();
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    for (final file in files.skip(_config.fileMaxFilesPerSuffix)) {
      try {
        await file.delete();
      } catch (_) {
        // Ignore cleanup failures.
      }
    }
  }

  Future<_ReusableFile?> _findReusableFile({
    required Directory root,
    required String prefix,
    required DateTime now,
  }) async {
    final candidates = await root
        .list()
        .where((entity) => entity is File)
        .cast<File>()
        .map((file) => _ReusableFile.fromFile(file, prefix))
        .where((file) => file != null)
        .cast<_ReusableFile>()
        .toList();
    candidates.sort((a, b) => b.startedAt.compareTo(a.startedAt));

    for (final candidate in candidates) {
      if (now.difference(candidate.startedAt) < _config.fileRollingInterval) {
        return candidate;
      }
    }
    return null;
  }

  String _fileTimestamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    String three(int value) => value.toString().padLeft(3, '0');
    return '${time.year}${two(time.month)}${two(time.day)}'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}'
        '${three(time.millisecond)}${three(time.microsecond)}';
  }

  String _sanitizeSegment(String value) {
    final sanitized = value.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    return sanitized.isEmpty ? 'default' : sanitized;
  }

  String _buildFileEntry({
    required DateTime time,
    required Object? error,
    required List<String> lines,
    required bool addDivider,
  }) {
    final contentLines = _contentLines(lines);
    final messageLines = _messageLines(contentLines, time);
    final buffer = StringBuffer();
    if (addDivider) buffer.writeln('====================');
    for (final line in messageLines) {
      buffer.writeln(line);
    }
    if (error != null) {
      buffer.writeln('error: $error');
      for (final line in contentLines) {
        if (RegExp(r'^#\d+\s').hasMatch(line)) {
          buffer.writeln(line);
        }
      }
    }
    return buffer.toString();
  }

  List<String> _contentLines(List<String> renderedLines) {
    final border = RegExp(r'^[┌├└][─┄]+$');
    final ansi = RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]');

    return renderedLines
        .map((line) => line.replaceAll(ansi, ''))
        .where((line) => !border.hasMatch(line))
        .map((line) => line.startsWith('│ ') ? line.substring(2) : line)
        .toList();
  }

  List<String> _messageLines(List<String> lines, DateTime time) {
    const icons = ['🐛', '💡', '⚠️', '⛔', '👾'];
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      if (line.startsWith('[')) return lines.sublist(index);
      for (final icon in icons) {
        if (line.startsWith(icon)) {
          final message = line.substring(icon.length).trimLeft();
          return [
            '[${time.toIso8601String()}] $icon$message',
            ...lines.sublist(index + 1),
          ];
        }
      }
    }
    final message = lines.firstWhere(
      (line) => line.isNotEmpty && !RegExp(r'^#\d+\s').hasMatch(line),
      orElse: () => '',
    );
    return ['[${time.toIso8601String()}] $message'];
  }
}

class _ActiveFile {
  _ActiveFile({required this.file, required this.startedAt});

  final File file;
  final DateTime startedAt;
}

class _ReusableFile {
  _ReusableFile({required this.file, required this.startedAt});

  final File file;
  final DateTime startedAt;

  static _ReusableFile? fromFile(File file, String prefix) {
    final name = XLogPath.basename(file.path);
    final match = RegExp(
      '^${RegExp.escape(prefix)}_(\\d{14})(\\d{6})?\\.txt\$',
    ).firstMatch(name);
    if (match == null) return null;

    final timestamp = '${match.group(1)}${match.group(2) ?? '000000'}';
    final startedAt = DateTime(
      int.parse(timestamp.substring(0, 4)),
      int.parse(timestamp.substring(4, 6)),
      int.parse(timestamp.substring(6, 8)),
      int.parse(timestamp.substring(8, 10)),
      int.parse(timestamp.substring(10, 12)),
      int.parse(timestamp.substring(12, 14)),
      int.parse(timestamp.substring(14, 17)),
      int.parse(timestamp.substring(17, 20)),
    );
    return _ReusableFile(file: file, startedAt: startedAt);
  }
}
