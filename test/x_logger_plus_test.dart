import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart' as logger;
import 'package:x_logger_plus/x_logger_plus.dart';

void main() {
  test(
    'init does not create files until the first accepted log write',
    () async {
      final dir = await Directory.systemTemp.createTemp('x_logger_plus_init_');
      addTearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
        XLogger.init(const XLoggerConfig());
      });

      XLogger.init(
        XLoggerConfig(
          fileEnabled: true,
          fileDirectory: dir.path,
          fileAppIdentifier: 'test.app',
          fileRollingInterval: const Duration(milliseconds: 1),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(dir.listSync().whereType<File>(), isEmpty);

      xlog.d('created on demand', suffix: 'cache');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final files = dir.listSync().whereType<File>().toList();
      expect(files, hasLength(1));
      expect(files.single.path, contains('test.app_cache_'));
    },
  );

  test(
    'fileEnabled saves timestamped logger content without printer boxes',
    () async {
      final dir = await Directory.systemTemp.createTemp('x_logger_plus_test_');
      addTearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
        XLogger.init(const XLoggerConfig());
      });

      final output = _CapturingLogOutput();
      XLogger.init(
        XLoggerConfig(
          fileEnabled: true,
          fileDirectory: dir.path,
          fileAppIdentifier: 'test.app',
          fileRollingInterval: const Duration(minutes: 30),
          output: output,
        ),
      );

      xlog.i('first raw message', suffix: 'cache');
      xlog.i('second raw message', suffix: 'cache');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final files = dir.listSync().whereType<File>().toList();
      expect(files, hasLength(1));
      expect(files.single.path, contains('test.app_cache_'));

      final content = await files.single.readAsString();
      expect(content, isNot(contains('x_logger_plus file path:')));
      expect(content, isNot(contains('x_logger_plus log folder:')));
      expect(content, contains('first raw message'));
      expect(content, contains('second raw message'));
      expect(content, contains('[${output.times.first.toIso8601String()}]'));
      expect(content, contains('[${output.times[1].toIso8601String()}]'));
      expect(content, contains('[${output.times.first.toIso8601String()}] 💡'));
      expect(content, isNot(contains('┌')));
      expect(content, isNot(contains('└')));
      expect(content, isNot(contains('│ ')));
      expect(output.lines.first, contains('┌'));
      expect(output.lines, contains(contains('#0')));
      expect(
        output.lines,
        contains(contains('[${output.times.first.toIso8601String()}] 💡')),
      );
      expect(output.lines.join('\n'), isNot(contains('\x1B')));
      expect(content, isNot(contains('#0')));
    },
  );

  test('does not write the log folder prompt into log files', () async {
    final dir = await Directory.systemTemp.createTemp('x_logger_plus_folder_');
    addTearDown(() async {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      XLogger.init(const XLoggerConfig());
    });

    XLogger.init(
      XLoggerConfig(
        fileEnabled: true,
        fileDirectory: dir.path,
        fileAppIdentifier: 'test.app',
      ),
    );

    xlog.d('cache message', suffix: 'cache');
    xlog.d('default message');
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final files = dir.listSync().whereType<File>().toList();
    expect(files, hasLength(2));
    for (final file in files) {
      expect(
        await file.readAsString(),
        isNot(contains('x_logger_plus log folder:')),
      );
    }
  });

  test('missing suffix writes to default suffix', () async {
    final dir = await Directory.systemTemp.createTemp('x_logger_plus_default_');
    addTearDown(() async {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      XLogger.init(const XLoggerConfig());
    });

    XLogger.init(
      XLoggerConfig(
        fileEnabled: true,
        fileDirectory: dir.path,
        fileAppIdentifier: 'test.app',
        fileDefaultSuffix: 'app',
      ),
    );

    xlog.d('default file message');
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final files = dir.listSync().whereType<File>().toList();
    expect(files, hasLength(1));
    expect(files.single.path, contains('test.app_app_'));
  });

  test(
    'Dio logs use a separate file with a divider before each network record',
    () async {
      final dir = await Directory.systemTemp.createTemp('x_logger_plus_dio_');
      addTearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
        XLogger.init(const XLoggerConfig());
      });

      XLogger.init(
        XLoggerConfig(
          fileEnabled: true,
          fileDirectory: dir.path,
          fileAppIdentifier: 'test.app',
        ),
      );

      xlog.logNetworkRequest('*** Request ***\nGET https://example.test');
      xlog.i('application message');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final names = dir
          .listSync()
          .whereType<File>()
          .map((file) => file.uri.pathSegments.last)
          .toList();
      expect(names, hasLength(2));
      expect(names.any((name) => name.contains('test.app_dio_')), isTrue);
      expect(names.any((name) => name.contains('test.app_default_')), isTrue);

      final dioFile = dir.listSync().whereType<File>().singleWhere(
        (file) => file.path.contains('test.app_dio_'),
      );
      final content = await dioFile.readAsString();
      expect(content, startsWith('====================\n'));
      expect(content, contains('*** Request ***'));
      expect(content, contains('GET https://example.test'));
      expect(content, isNot(contains('#0')));
    },
  );

  test(
    'Dio response remains one console event and is written as a full record',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'x_logger_plus_dio_body_',
      );
      final output = _CapturingLogOutput();
      addTearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
        XLogger.init(const XLoggerConfig());
      });

      XLogger.init(
        XLoggerConfig(
          fileEnabled: true,
          fileDirectory: dir.path,
          fileAppIdentifier: 'test.app',
          maxChunkLength: 10,
          output: output,
        ),
      );

      xlog.logNetworkResponse(
        '*** Response ***\nHeaders:\nx-trace: abc\nBody:\n{"id": 1}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(output.events, hasLength(1));
      final dioFile = dir.listSync().whereType<File>().single;
      final content = await dioFile.readAsString();
      expect(content, startsWith('====================\n'));
      expect(content, contains('x-trace: abc'));
      expect(content, contains('{"id": 1}'));
    },
  );

  test('Dio error does not print error details or stack frames', () {
    final output = _CapturingLogOutput();
    XLogger.init(XLoggerConfig(errorMethodCount: 12, output: output));
    addTearDown(() => XLogger.init(const XLoggerConfig()));

    xlog.logNetworkResponse(
      '*** Dio Error ***\nType: connectionTimeout\nMessage: timeout',
      error: StateError('timeout'),
      stackTrace: StackTrace.current,
    );

    expect(output.events, hasLength(1));
    expect(output.lines, contains(contains('*** Dio Error ***')));
    expect(output.lines, isNot(contains(contains('Bad state: timeout'))));
    expect(output.lines, isNot(contains(contains('#0'))));
  });

  test(
    'reuses latest suffix file across init calls within rolling window',
    () async {
      final dir = await Directory.systemTemp.createTemp('x_logger_plus_reuse_');
      addTearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
        XLogger.init(const XLoggerConfig());
      });

      final config = XLoggerConfig(
        fileEnabled: true,
        fileDirectory: dir.path,
        fileAppIdentifier: 'test.app',
        fileRollingInterval: const Duration(minutes: 30),
      );

      XLogger.init(config);
      xlog.i('first launch message', suffix: 'cache');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      XLogger.init(config);
      xlog.i('second launch message', suffix: 'cache');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final files = dir.listSync().whereType<File>().toList();
      expect(files, hasLength(1));

      final content = await files.single.readAsString();
      expect(content, contains('first launch message'));
      expect(content, contains('second launch message'));
    },
  );

  test('enabled false short-circuits file output', () async {
    final dir = await Directory.systemTemp.createTemp(
      'x_logger_plus_disabled_',
    );
    addTearDown(() async {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      XLogger.init(const XLoggerConfig());
    });

    XLogger.init(
      XLoggerConfig(
        enabled: false,
        fileEnabled: true,
        fileDirectory: dir.path,
        fileAppIdentifier: 'test.app',
      ),
    );

    xlog.e('must not be written');
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(dir.listSync().whereType<File>(), isEmpty);
  });
}

class _CapturingLogOutput extends logger.LogOutput {
  final List<String> lines = [];
  final List<DateTime> times = [];
  final List<List<String>> events = [];

  @override
  void output(logger.OutputEvent event) {
    lines.addAll(event.lines);
    times.add(event.origin.time);
    events.add(event.lines);
  }
}
