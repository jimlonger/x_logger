import 'package:dio/dio.dart';

import 'x_logger.dart';
import 'x_logger_config.dart';

typedef XLogDioFilter = bool Function(RequestOptions options, Object? data);

class XLogDioInterceptor extends Interceptor {
  XLogDioInterceptor(this._xlog, this._config);

  final XLoggerFacade _xlog;
  final XLoggerConfig _config;

  static const _startedAtKey = 'x_logger_plus_started_at';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!_config.enabled) {
      handler.next(options);
      return;
    }
    options.extra[_startedAtKey] = DateTime.now().microsecondsSinceEpoch;
    _xlog.logNetworkRequest(_requestLog(options));
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (_config.enabled) {
      _xlog.logNetworkResponse(_responseLog(response));
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_config.enabled && _config.networkError) {
      _xlog.logNetworkResponse(
        _errorLog(err),
        error: err,
        stackTrace: err.stackTrace,
      );
    }
    handler.next(err);
  }

  String _requestLog(RequestOptions options) {
    final buffer = StringBuffer()
      ..writeln('*** Request ***')
      ..writeln('${options.method} ${options.uri}');
    if (_config.networkRequestHeader) {
      buffer
        ..writeln('Headers:')
        ..writeln(_formatMap(options.headers));
    }
    buffer.writeln('Query: ${_formatQuery(options.queryParameters)}');
    if (options.extra.isNotEmpty) {
      buffer
        ..writeln('Extra:')
        ..writeln(
          _formatMap(
            Map<String, dynamic>.from(options.extra)..remove(_startedAtKey),
          ),
        );
    }
    buffer.writeln('Content-Type: ${options.contentType}');
    buffer.writeln(
      'Timeouts: connect=${options.connectTimeout}, send=${options.sendTimeout}, receive=${options.receiveTimeout}',
    );
    if (_config.networkRequestBody) {
      buffer
        ..writeln('Body:')
        ..writeln(_formatData(options.data));
    }
    if (_config.networkLogCurl) {
      buffer
        ..writeln('Curl:')
        ..writeln(_curl(options));
    }
    return buffer.toString();
  }

  String _responseLog(Response<dynamic> response) {
    final options = response.requestOptions;
    final buffer = StringBuffer()
      ..writeln('*** Response ***')
      ..writeln('${options.method} ${options.uri}')
      ..writeln(
        'Status: ${response.statusCode} ${response.statusMessage ?? ''}',
      );
    if (_config.networkLogElapsedTime) {
      buffer.writeln('Elapsed: ${_elapsed(options)}ms');
    }
    if (_config.networkResponseHeader) {
      buffer
        ..writeln('Headers:')
        ..writeln(response.headers.toString());
    }
    if (response.redirects.isNotEmpty) {
      buffer
        ..writeln('Redirects:')
        ..writeln(response.redirects.join('\n'));
    }
    if (_config.networkResponseBody) {
      buffer
        ..writeln('Body:')
        ..writeln(_formatData(response.data));
    }
    return buffer.toString();
  }

  String _errorLog(DioException err) {
    final options = err.requestOptions;
    final buffer = StringBuffer()
      ..writeln('*** Dio Error ***')
      ..writeln('${options.method} ${options.uri}')
      ..writeln('Type: ${err.type}')
      ..writeln('Message: ${err.message}');
    if (_config.networkLogElapsedTime) {
      buffer.writeln('Elapsed: ${_elapsed(options)}ms');
    }
    if (_config.networkRequestHeader) {
      buffer
        ..writeln('Request Headers:')
        ..writeln(_formatMap(options.headers));
    }
    if (_config.networkRequestBody) {
      buffer
        ..writeln('Request Body:')
        ..writeln(_formatData(options.data));
    }
    final response = err.response;
    if (response != null) {
      buffer.writeln(
        'Status: ${response.statusCode} ${response.statusMessage ?? ''}',
      );
      if (_config.networkResponseHeader) {
        buffer
          ..writeln('Response Headers:')
          ..writeln(response.headers.toString());
      }
      if (_config.networkResponseBody) {
        buffer
          ..writeln('Response Body:')
          ..writeln(_formatData(response.data));
      }
    }
    return buffer.toString();
  }

  int _elapsed(RequestOptions options) {
    final startedAt = options.extra[_startedAtKey];
    if (startedAt is! int) return 0;
    final micros = DateTime.now().microsecondsSinceEpoch - startedAt;
    return (micros / 1000).round();
  }

  String _formatMap(Map<dynamic, dynamic> map) {
    if (map.isEmpty) return '{}';
    return map.entries
        .map((entry) => '${entry.key}: ${entry.value}')
        .join('\n');
  }

  String _formatQuery(Map<dynamic, dynamic> queryParameters) {
    if (queryParameters.isEmpty) return '{}';
    return queryParameters.entries
        .map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key.toString())}='
              '${Uri.encodeQueryComponent(entry.value.toString())}',
        )
        .join('&');
  }

  String _formatData(Object? data) {
    if (data == null) return 'null';
    if (data is List<int>) {
      return 'Binary data: ${data.length} bytes';
    }
    if (data is FormData) {
      final fields = data.fields.map((entry) => '${entry.key}: ${entry.value}');
      final files = data.files.map(
        (entry) => '${entry.key}: ${entry.value.filename}',
      );
      return [...fields, ...files].join('\n');
    }
    return data.toString();
  }

  String _curl(RequestOptions options) {
    final parts = <String>['curl -X ${options.method}'];
    options.headers.forEach((key, value) {
      parts.add("-H '$key: $value'");
    });
    if (options.data != null) {
      parts.add("--data '${options.data}'");
    }
    parts.add("'${options.uri}'");
    return parts.join(' ');
  }
}
