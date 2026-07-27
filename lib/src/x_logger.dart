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

  static void config(XLoggerConfig config) => xlog._configure(config);

  static Future<String> logFolderPath() => xlog.logFolderPath();
}

class XLoggerFacade {
  XLoggerFacade._() {
    _configure(const XLoggerConfig());
  }

  XLoggerConfig _config = const XLoggerConfig();
  late logger.Logger _logger;
  late XLogFormatter _formatter;
  XLogFileWriter? _fileWriter;

  void _configure(XLoggerConfig config) {
    _config = config;
    _formatter = XLogFormatter(maxChunkLength: config.maxChunkLength);
    _logger = logger.Logger(
      printer: config.createPrinter(),
      output: config.output,
    );
    _fileWriter = config.fileEnabled
        ? XLogFileWriter(
            config: config,
            onPathCreated: (path, suffix) {
              if (!_config.enabled) return;
              _logger.i('x_logger_plus file path: $path');
            },
          )
        : null;
  }

  Future<String> logFolderPath() async {
    final writer = _fileWriter;
    if (writer != null) {
      return writer.logFolderPath();
    }
    return XLogFileWriter(
      config: _config,
      onPathCreated: (_, _) {},
    ).logFolderPath();
  }

  Interceptor dioInterceptor() => XLogDioInterceptor(this, _config);

  void attachDio(Dio dio) {
    dio.interceptors.add(dioInterceptor());
  }

  void t(Object? message, {String? tag, String? suffix}) {
    _log(logger.Level.trace, 'TRACE', message, tag: tag, suffix: suffix);
  }

  void d(Object? message, {String? tag, String? suffix}) {
    _log(logger.Level.debug, 'DEBUG', message, tag: tag, suffix: suffix);
  }

  void i(Object? message, {String? tag, String? suffix}) {
    _log(logger.Level.info, 'INFO', message, tag: tag, suffix: suffix);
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
      'WARNING',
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
      'ERROR',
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
      'FATAL',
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
    _log(logger.Level.info, 'INFO', message, suffix: 'network');
  }

  void logNetworkResponse(
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      error == null ? logger.Level.info : logger.Level.error,
      error == null ? 'INFO' : 'ERROR',
      message,
      suffix: 'network',
      error: error,
      stackTrace: stackTrace,
    );
  }

  void _log(
    logger.Level level,
    String levelName,
    Object? message, {
    String? tag,
    String? suffix,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!_config.enabled) return;

    final formatted = _formatter.formatMessage(message, tag: tag);
    final chunks = _formatter.chunks(formatted);
    for (final chunk in chunks) {
      _logger.log(level, chunk, error: error, stackTrace: stackTrace);
    }

    _fileWriter?.write(
      level: levelName,
      message: message,
      tag: tag,
      suffix: suffix,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
