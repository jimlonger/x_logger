import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'x_log_directory.dart';
import 'x_logger_config.dart';

typedef XLogPathCreated = void Function(String path, String suffix);

class XLogFileWriter {
  XLogFileWriter({required XLoggerConfig config, required this._onPathCreated})
    : _config = config,
      _directory = XLogDirectory(config);

  final XLoggerConfig _config;
  final XLogDirectory _directory;
  final XLogPathCreated _onPathCreated;
  final Map<String, _ActiveFile> _activeFiles = {};
  Future<void> _queue = Future<void>.value();
  Directory? _rootDir;
  String? _appIdentifier;

  Future<String> logFolderPath() async {
    return (await _ensureRootDir()).path;
  }

  void write({
    required String level,
    required Object? message,
    required String? tag,
    required String? suffix,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final effectiveSuffix = _sanitizeSegment(
      (suffix == null || suffix.trim().isEmpty)
          ? _config.fileDefaultSuffix
          : suffix,
    );
    final capturedAt = DateTime.now();
    final raw = _buildRawEntry(
      time: capturedAt,
      level: level,
      suffix: effectiveSuffix,
      tag: tag,
      message: message,
      error: error,
      stackTrace: stackTrace,
    );

    _queue = _queue
        .then((_) => _writeRaw(effectiveSuffix, capturedAt, raw))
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
    final appId = await _ensureAppIdentifier();
    final file = File(
      p.join(root.path, '${appId}_${suffix}_${_fileTimestamp(now)}.txt'),
    );
    if (!await file.exists()) {
      await file.create(recursive: true);
    }
    final next = _ActiveFile(file: file, startedAt: now);
    _activeFiles[suffix] = next;
    _onPathCreated(file.path, suffix);
    await file.writeAsString(
      '[${now.toIso8601String()}] [INFO] [$suffix] x_logger_plus file path: ${file.path}\n',
      mode: FileMode.append,
      flush: _config.fileFlush,
    );
    await _trimOldFiles(root: root, prefix: '${appId}_$suffix');
    return next;
  }

  Future<Directory> _ensureRootDir() async {
    return _rootDir ??= await _directory.resolveDirectory();
  }

  Future<String> _ensureAppIdentifier() async {
    return _appIdentifier ??= await _directory.resolveAppIdentifier();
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
              p.basename(entity.path).startsWith('${prefix}_'),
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

  String _buildRawEntry({
    required DateTime time,
    required String level,
    required String suffix,
    required Object? message,
    required String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final buffer = StringBuffer()
      ..write('[${time.toIso8601String()}] [$level] [$suffix]');
    if (tag != null && tag.trim().isNotEmpty) {
      buffer.write(' [${tag.trim()}]');
    }
    buffer
      ..write(' ')
      ..writeln(message?.toString() ?? 'null');
    if (error != null) {
      buffer.writeln('error: $error');
    }
    if (stackTrace != null) {
      buffer.writeln('stackTrace: $stackTrace');
    }
    return buffer.toString();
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
}

class _ActiveFile {
  _ActiveFile({required this.file, required this.startedAt});

  final File file;
  final DateTime startedAt;
}
