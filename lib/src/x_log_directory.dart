import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'x_log_path.dart';
import 'x_logger_config.dart';

class XLogDirectory {
  XLogDirectory(this.config);

  final XLoggerConfig config;

  Future<Directory> resolveDirectory() async {
    final configured = _folderForCurrentPlatform();
    if (configured != null && configured.trim().isNotEmpty) {
      return _directoryFromConfiguredValue(configured.trim());
    }

    final fallback = config.fileDirectory;
    if (fallback != null && fallback.trim().isNotEmpty) {
      return _directoryFromConfiguredValue(fallback.trim());
    }

    return _directoryFromConfiguredValue('logs');
  }

  Future<String> resolveAppIdentifier() async {
    final configured = config.fileAppIdentifier?.trim();
    if (configured != null && configured.isNotEmpty) {
      return _sanitizeSegment(configured);
    }
    if (Platform.isAndroid) {
      final packageName = await _androidPackageNameFromBaseDirectory();
      if (packageName != null && packageName.isNotEmpty) {
        return _sanitizeSegment(packageName);
      }
    }
    final executable = Platform.resolvedExecutable;
    return _sanitizeSegment(
      executable.isNotEmpty
          ? XLogPath.basenameWithoutExtension(executable)
          : 'app',
    );
  }

  Future<Directory> _directoryFromConfiguredValue(String value) async {
    final dir = XLogPath.isAbsolute(value)
        ? Directory(value)
        : Directory(XLogPath.join((await _resolveBaseDirectory()).path, value));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String? _folderForCurrentPlatform() {
    final specific = switch (_currentPlatform()) {
      XLogPlatform.android => config.androidLogFolder,
      XLogPlatform.ios => config.iosLogFolder,
      XLogPlatform.macos => config.macosLogFolder,
      XLogPlatform.windows => config.windowsLogFolder,
      XLogPlatform.linux => config.linuxLogFolder,
      XLogPlatform.web => config.webLogFolder,
      _ => null,
    };
    if (specific != null && specific.trim().isNotEmpty) {
      return specific;
    }
    return config.platformLogDirectories[_currentPlatform()];
  }

  XLogPlatform _currentPlatform() {
    if (kIsWeb) {
      return XLogPlatform.web;
    }
    if (Platform.isAndroid) return XLogPlatform.android;
    if (Platform.isIOS) return XLogPlatform.ios;
    if (Platform.isMacOS) return XLogPlatform.macos;
    if (Platform.isWindows) return XLogPlatform.windows;
    if (Platform.isLinux) return XLogPlatform.linux;
    if (Platform.isFuchsia) return XLogPlatform.fuchsia;
    return XLogPlatform.unknown;
  }

  Future<String?> _androidPackageNameFromBaseDirectory() async {
    final basePath = (await _resolveBaseDirectory()).path;
    final appRoot = XLogPath.dirname(basePath);
    final packageName = XLogPath.basename(appRoot);
    return packageName.isEmpty ? null : packageName;
  }

  Future<Directory> _resolveBaseDirectory() {
    return switch (_baseDirectoryForCurrentPlatform()) {
      XLogBaseDirectory.cache => getTemporaryDirectory(),
      XLogBaseDirectory.support => getApplicationSupportDirectory(),
      XLogBaseDirectory.documents => getApplicationDocumentsDirectory(),
    };
  }

  XLogBaseDirectory _baseDirectoryForCurrentPlatform() {
    return switch (_currentPlatform()) {
      XLogPlatform.android =>
        config.androidFileBaseDirectory ?? config.fileBaseDirectory,
      XLogPlatform.ios =>
        config.iosFileBaseDirectory ?? config.fileBaseDirectory,
      XLogPlatform.macos =>
        config.macosFileBaseDirectory ?? config.fileBaseDirectory,
      XLogPlatform.windows =>
        config.windowsFileBaseDirectory ?? config.fileBaseDirectory,
      XLogPlatform.linux =>
        config.linuxFileBaseDirectory ?? config.fileBaseDirectory,
      _ => config.fileBaseDirectory,
    };
  }

  String _sanitizeSegment(String value) {
    final sanitized = value.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    return sanitized.isEmpty ? 'app' : sanitized;
  }
}
