import 'package:dio/dio.dart';
import 'package:logger_plus/logger_plus.dart';

void main() async {
  XLogger.config(
    const XLoggerConfig(
      enabled: true,
      fileEnabled: true,
      fileDefaultSuffix: 'app',
    ),
  );

  xlog.i('logger_plus example started');
  xlog.d('Cache hit', tag: 'Example', suffix: 'cache');

  final dio = Dio();
  xlog.attachDio(dio);

  final folder = await xlog.logFolderPath();
  xlog.i('Log folder: $folder');
}
