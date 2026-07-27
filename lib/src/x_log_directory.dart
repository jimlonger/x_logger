import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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
    try {
      final info = await PackageInfo.fromPlatform();
      final value = info.packageName.trim().isNotEmpty
          ? info.packageName
          : info.appName;
      return _sanitizeSegment(value);
    } catch (_) {
      return _sanitizeSegment(
        Platform.resolvedExecutable.isNotEmpty
            ? p.basenameWithoutExtension(Platform.resolvedExecutable)
            : 'app',
      );
    }
  }

  Future<Directory> _directoryFromConfiguredValue(String value) async {
    final dir = p.isAbsolute(value)
        ? Directory(value)
        : Directory(
            p.join((await getApplicationDocumentsDirectory()).path, value),
          );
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

  String _sanitizeSegment(String value) {
    final sanitized = value.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    return sanitized.isEmpty ? 'app' : sanitized;
  }
}
