/// Lightweight path helpers used internally for log file names and folders.
///
/// This intentionally covers only the operations needed by this package, so it
/// does not require the general-purpose `path` package.
class XLogPath {
  XLogPath._();

  static bool isAbsolute(String value) {
    if (value.startsWith('/') || value.startsWith('\\\\')) return true;
    return RegExp(r'^[A-Za-z]:[\\/]').hasMatch(value);
  }

  static String join(String base, String child) {
    if (base.isEmpty) return child;
    if (child.isEmpty) return base;
    if (isAbsolute(child)) return child;

    final separator = base.contains('\\') && !base.contains('/') ? '\\' : '/';
    final trimmedBase = base.replaceFirst(RegExp(r'[\\/]+$'), '');
    final trimmedChild = child.replaceFirst(RegExp(r'^[\\/]+'), '');
    return '$trimmedBase$separator$trimmedChild';
  }

  static String basename(String value) {
    final trimmed = value.replaceFirst(RegExp(r'[\\/]+$'), '');
    final separator = trimmed.lastIndexOf(RegExp(r'[\\/]'));
    return separator == -1 ? trimmed : trimmed.substring(separator + 1);
  }

  static String basenameWithoutExtension(String value) {
    final name = basename(value);
    final extension = name.lastIndexOf('.');
    return extension > 0 ? name.substring(0, extension) : name;
  }

  static String dirname(String value) {
    final trimmed = value.replaceFirst(RegExp(r'[\\/]+$'), '');
    final separator = trimmed.lastIndexOf(RegExp(r'[\\/]'));
    return separator == -1 ? '' : trimmed.substring(0, separator);
  }
}
