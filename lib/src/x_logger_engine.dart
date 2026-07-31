import 'dart:async';
import 'dart:convert';

/// Logging severity used by [Logger].
enum Level {
  trace,
  debug,
  info,
  warning,
  error,
  fatal;

  bool operator >=(Level other) => index >= other.index;
}

/// A single log record passed from [Logger] to a [LogPrinter].
class LogEvent {
  const LogEvent(
    this.level,
    this.message, {
    required this.time,
    this.error,
    this.stackTrace,
  });

  final Level level;
  final Object? message;
  final DateTime time;
  final Object? error;
  final StackTrace? stackTrace;
}

/// A rendered log record passed to a [LogOutput].
class OutputEvent {
  const OutputEvent(this.origin, this.lines);

  final LogEvent origin;
  final List<String> lines;
}

/// Converts a log record into console lines.
abstract class LogPrinter {
  const LogPrinter();

  Future<void> init() async {}

  List<String> log(LogEvent event);

  Future<void> destroy() async {}
}

/// Receives rendered log lines.
abstract class LogOutput {
  Future<void> init() async {}

  void output(OutputEvent event);

  Future<void> destroy() async {}
}

/// Sends each rendered line to the system console.
class ConsoleOutput extends LogOutput {
  @override
  void output(OutputEvent event) {
    for (final line in event.lines) {
      // ignore: avoid_print
      print(line);
    }
  }
}

/// Compact, readable box-style console printer used by default.
class PrettyPrinter extends LogPrinter {
  PrettyPrinter({
    this.methodCount = 2,
    this.errorMethodCount = 12,
    this.printEmojis = false,
    this.colors = false,
    this.lineLength = 120,
  });

  final int methodCount;
  final int errorMethodCount;
  final bool printEmojis;
  final bool colors;
  final int lineLength;

  @override
  List<String> log(LogEvent event) {
    final width = lineLength.clamp(20, 200);
    final top = '┌${'─' * (width - 1)}';
    final divider = '├${'┄' * (width - 1)}';
    final bottom = '└${'─' * (width - 1)}';
    final lines = <String>[top];

    final frameCount = event.error == null ? methodCount : errorMethodCount;
    final stackLines = _stackLines(event.stackTrace, frameCount);
    if (stackLines.isNotEmpty) {
      for (final line in stackLines) {
        lines.add('│ $line');
      }
      lines.add(divider);
    }

    for (final line in _messageLines(event.message)) {
      lines.add('│ $line');
    }

    if (event.error != null) {
      lines.add(divider);
      lines.add('│ ${event.error}');
    }
    lines.add(bottom);
    return lines;
  }

  List<String> _stackLines(StackTrace? stackTrace, int count) {
    if (stackTrace == null || stackTrace == StackTrace.empty || count <= 0) {
      return const [];
    }
    final rawLines = stackTrace
        .toString()
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .take(count)
        .toList();
    return [
      for (var index = 0; index < rawLines.length; index++)
        rawLines[index].replaceFirst(RegExp(r'^#\d+'), '#$index'),
    ];
  }

  List<String> _messageLines(Object? message) {
    if (message is String) return message.split('\n');
    if (message == null) return const ['null'];
    try {
      return const JsonEncoder.withIndent('  ').convert(message).split('\n');
    } catch (_) {
      return message.toString().split('\n');
    }
  }
}

/// Coordinates filtering, rendering and delivery of log events.
class Logger {
  Logger({LogPrinter? printer, LogOutput? output, Level? level})
    : _printer = printer ?? PrettyPrinter(),
      _output = output ?? ConsoleOutput(),
      _level = level ?? Level.trace {
    _initialization = Future.wait([_printer.init(), _output.init()]);
  }

  final LogPrinter _printer;
  final LogOutput _output;
  final Level _level;
  late final Future<void> _initialization;
  bool _closed = false;

  Future<void> get init => _initialization;

  void log(
    Level level,
    Object? message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_closed || level.index < _level.index) return;
    final event = LogEvent(
      level,
      message,
      time: time ?? DateTime.now(),
      error: error,
      stackTrace: stackTrace,
    );
    final lines = _printer.log(event);
    if (lines.isNotEmpty) {
      _output.output(OutputEvent(event, lines));
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _printer.destroy();
    await _output.destroy();
  }
}
