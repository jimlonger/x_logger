import 'dart:io';

class XLogFile {
  const XLogFile({
    required this.path,
    required this.size,
    required this.modifiedAt,
  });

  final String path;
  final int size;
  final DateTime modifiedAt;
}

class XLogFileGroup {
  const XLogFileGroup({
    required this.appIdentifier,
    required this.suffix,
    required this.typeKey,
    required this.displayName,
    required this.files,
  });

  final String appIdentifier;
  final String suffix;
  final String typeKey;
  final String displayName;
  final List<XLogFile> files;

  XLogFile? get latestFile => files.isEmpty ? null : files.first;

  int get totalBytes => files.fold(0, (sum, file) => sum + file.size);

  static XLogFile fromFile(File file) {
    return XLogFile(
      path: file.path,
      size: file.existsSync() ? file.lengthSync() : 0,
      modifiedAt: file.existsSync()
          ? file.lastModifiedSync()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
