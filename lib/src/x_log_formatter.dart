import 'dart:convert';

class XLogFormatter {
  const XLogFormatter({required this.maxChunkLength});

  final int maxChunkLength;

  String formatMessage(Object? message, {String? tag}) {
    final text = _stringify(message);
    final cleanTag = tag?.trim();
    if (cleanTag == null || cleanTag.isEmpty) {
      return text;
    }
    return '[$cleanTag] $text';
  }

  List<String> chunks(String message) {
    final length = maxChunkLength <= 0 ? 800 : maxChunkLength;
    if (message.length <= length) {
      return [message];
    }
    final result = <String>[];
    var start = 0;
    while (start < message.length) {
      final end = start + length;
      result.add(
        message.substring(start, end > message.length ? message.length : end),
      );
      start = end;
    }
    return result;
  }

  String _stringify(Object? value) {
    if (value == null) return 'null';
    if (value is String) return value;
    try {
      if (value is Map || value is Iterable) {
        return const JsonEncoder.withIndent('  ').convert(value);
      }
    } catch (_) {
      // Fall back to toString when the object is not JSON encodable.
    }
    return value.toString();
  }
}
