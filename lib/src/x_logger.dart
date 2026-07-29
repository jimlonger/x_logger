import 'dart:async';

import 'package:dio/dio.dart';
import 'package:logger/logger.dart' as logger;

import 'x_dio_logger.dart';
import 'x_log_file_writer.dart';
import 'x_log_formatter.dart';
import 'x_logger_config.dart';

final XLoggerFacade xlog = XLoggerFacade._();

class XLogger {
  XLogger._();

  static void init(XLoggerConfig config) => xlog._init(config);

  @Deprecated('Use XLogger.init instead.')
  static void config(XLoggerConfig config) => init(config);

  static Future<String> logFolderPath() => xlog.logFolderPath();
}

class XLoggerFacade {
  XLoggerFacade._() {
    _applyConfig(const XLoggerConfig());
  }

  XLoggerConfig _config = const XLoggerConfig();
  late logger.Logger _logger;
  late XLogFormatter _formatter;
  XLogFileWriter? _fileWriter;
  _PendingFileWrite? _pendingFileWrite;
  bool _initialized = false;
  bool _usesDefaultPrinter = true;

  void _init(XLoggerConfig config) {
    _initialized = true;
    _applyConfig(config);
  }

  void _applyConfig(XLoggerConfig config) {
    _config = config;
    _usesDefaultPrinter = config.printer == null;
    _formatter = XLogFormatter(maxChunkLength: config.maxChunkLength);
    final fileWriter = config.fileEnabled
        ? XLogFileWriter(
            config: config,
            onDirectoryResolved: (path) {
              if (!_config.enabled) return;
              // ignore: avoid_print
              print('x_logger_plus log folder: $path');
            },
          )
        : null;
    _fileWriter = fileWriter;
    _logger = logger.Logger(
      printer: config.createPrinter(),
      output: _XLoggerOutput(
        delegate: config.output ?? logger.ConsoleOutput(),
        onOutput: (event) {
          final pending = _pendingFileWrite;
          if (pending == null) return;
          pending.writer.writeRendered(
            suffix: pending.suffix,
            time: event.origin.time,
            error: event.origin.error,
            lines: event.lines,
            addDivider: pending.addDivider,
          );
        },
      ),
    );
  }

  Future<String> logFolderPath() async {
    final writer = _fileWriter;
    if (writer != null) {
      return writer.logFolderPath();
    }
    final config = _initialized ? _config : const XLoggerConfig();
    return XLogFileWriter(
      config: config,
      onDirectoryResolved: (_) {},
    ).logFolderPath();
  }

  Interceptor dioInterceptor() => XLogDioInterceptor(this, _config);

  void attachDio(Dio dio) {
    dio.interceptors.add(dioInterceptor());
  }

  void t(Object? message, {String? tag, String? suffix}) {
    _log(logger.Level.trace, message, tag: tag, suffix: suffix);
  }

  void d(Object? message, {String? tag, String? suffix}) {
    _log(logger.Level.debug, message, tag: tag, suffix: suffix);
  }

  void i(Object? message, {String? tag, String? suffix}) {
    _log(logger.Level.info, message, tag: tag, suffix: suffix);
  }

  void w(
    Object? message, {
    String? tag,
    String? suffix,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      logger.Level.warning,
      message,
      tag: tag,
      suffix: suffix,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void e(
    Object? message, {
    String? tag,
    String? suffix,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      logger.Level.error,
      message,
      tag: tag,
      suffix: suffix,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void f(
    Object? message, {
    String? tag,
    String? suffix,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      logger.Level.fatal,
      message,
      tag: tag,
      suffix: suffix,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void dLazy(Object? Function() messageBuilder, {String? tag, String? suffix}) {
    if (!_config.enabled) return;
    d(messageBuilder(), tag: tag, suffix: suffix);
  }

  void iLazy(Object? Function() messageBuilder, {String? tag, String? suffix}) {
    if (!_config.enabled) return;
    i(messageBuilder(), tag: tag, suffix: suffix);
  }

  void logNetworkRequest(String message) {
    _log(
      logger.Level.info,
      message,
      suffix: 'dio',
      suppressCallerStack: true,
      fileEntryDivider: true,
    );
  }

  void logNetworkResponse(
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      error == null ? logger.Level.info : logger.Level.error,
      message,
      suffix: 'dio',
      suppressCallerStack: true,
      suppressPrinterError: error != null,
      fileEntryDivider: true,
    );
  }

  void _log(
    logger.Level level,
    Object? message, {
    String? tag,
    String? suffix,
    Object? error,
    StackTrace? stackTrace,
    bool suppressCallerStack = false,
    bool suppressPrinterError = false,
    bool writeToFile = true,
    bool fileEntryDivider = false,
  }) {
    if (!_config.enabled) return;

    final formatted = _formatter.formatMessage(message, tag: tag);
    final chunks = [formatted];
    final effectiveStackTrace = suppressCallerStack
        ? StackTrace.empty
        : stackTrace ?? _callerStackTrace();
    final printerError = suppressPrinterError ? null : error;
    for (final chunk in chunks) {
      final loggedAt = DateTime.now();
      _pendingFileWrite = !writeToFile || _fileWriter == null
          ? null
          : _PendingFileWrite(
              _fileWriter!,
              suffix,
              addDivider: fileEntryDivider,
            );
      try {
        _logger.log(
          level,
          _consoleMessage(level, chunk, loggedAt),
          time: loggedAt,
          error: printerError,
          stackTrace: effectiveStackTrace,
        );
      } finally {
        _pendingFileWrite = null;
      }
    }
  }

  StackTrace _callerStackTrace() {
    final lines = StackTrace.current.toString().split('\n');
    return StackTrace.fromString(lines.skip(3).join('\n'));
  }

  String _consoleMessage(logger.Level level, String message, DateTime time) {
    if (!_usesDefaultPrinter) return message;
    final icon = switch (level) {
      logger.Level.debug => '🐛',
      logger.Level.info => '💡',
      logger.Level.warning => '⚠️',
      logger.Level.error => '⛔',
      logger.Level.fatal => '👾',
      _ => '',
    };
    return '[${time.toIso8601String()}] $icon$message';
  }
}

class _PendingFileWrite {
  const _PendingFileWrite(this.writer, this.suffix, {this.addDivider = false});

  final XLogFileWriter writer;
  final String? suffix;
  final bool addDivider;
}

class _XLoggerOutput extends logger.LogOutput {
  _XLoggerOutput({required this.delegate, required this.onOutput});

  final logger.LogOutput delegate;
  final void Function(logger.OutputEvent event) onOutput;

  @override
  void output(logger.OutputEvent event) {
    delegate.output(event);
    onOutput(event);
  }

  @override
  Future<void> init() => delegate.init();

  @override
  Future<void> destroy() => delegate.destroy();
}
