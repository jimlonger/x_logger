import 'package:logger/logger.dart';

enum XLogPlatform { android, ios, macos, windows, linux, web, fuchsia, unknown }

class XLoggerConfig {
  const XLoggerConfig({
    this.enabled = true,
    this.printer,
    this.methodCount = 2,
    this.errorMethodCount = 12,
    this.output,
    this.maxChunkLength = 800,
    this.fileEnabled = false,
    this.fileDirectory,
    this.platformLogDirectories = const {},
    this.androidLogFolder,
    this.iosLogFolder,
    this.macosLogFolder,
    this.windowsLogFolder,
    this.linuxLogFolder,
    this.webLogFolder,
    this.fileAppIdentifier,
    this.fileRollingInterval = const Duration(minutes: 30),
    this.fileDefaultSuffix = 'default',
    this.fileMaxFilesPerSuffix = 5,
    this.fileMaxTotalBytes,
    this.fileFlush = true,
    this.networkRequestHeader = true,
    this.networkRequestBody = true,
    this.networkResponseHeader = true,
    this.networkResponseBody = true,
    this.networkError = true,
    this.networkCompact = true,
    this.networkMaxWidth = 90,
    this.networkLogCurl = false,
    this.networkLogElapsedTime = true,
  });

  factory XLoggerConfig.debug() => const XLoggerConfig();

  final bool enabled;
  final LogPrinter? printer;
  final int methodCount;
  final int errorMethodCount;
  final LogOutput? output;
  final int maxChunkLength;
  final bool fileEnabled;
  final String? fileDirectory;
  final Map<XLogPlatform, String> platformLogDirectories;
  final String? androidLogFolder;
  final String? iosLogFolder;
  final String? macosLogFolder;
  final String? windowsLogFolder;
  final String? linuxLogFolder;
  final String? webLogFolder;
  final String? fileAppIdentifier;
  final Duration fileRollingInterval;
  final String fileDefaultSuffix;
  final int fileMaxFilesPerSuffix;
  final int? fileMaxTotalBytes;
  final bool fileFlush;
  final bool networkRequestHeader;
  final bool networkRequestBody;
  final bool networkResponseHeader;
  final bool networkResponseBody;
  final bool networkError;
  final bool networkCompact;
  final int networkMaxWidth;
  final bool networkLogCurl;
  final bool networkLogElapsedTime;

  LogPrinter createPrinter() {
    final custom = printer;
    if (custom != null) {
      return custom;
    }
    return PrettyPrinter(
      methodCount: methodCount,
      errorMethodCount: errorMethodCount,
      printEmojis: false,
      colors: false,
    );
  }
}
