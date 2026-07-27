import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xlogger/xlogger.dart';

void main() {
  test(
    'fileEnabled writes raw messages into one suffix file per window',
    () async {
      final dir = await Directory.systemTemp.createTemp('xlogger_test_');
      addTearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
        XLogger.config(const XLoggerConfig());
      });

      XLogger.config(
        XLoggerConfig(
          fileEnabled: true,
          fileDirectory: dir.path,
          fileAppIdentifier: 'test.app',
          fileRollingInterval: const Duration(minutes: 30),
        ),
      );

      xlog.i('first raw message', suffix: 'cache');
      xlog.i('second raw message', suffix: 'cache');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final files = dir.listSync().whereType<File>().toList();
      expect(files, hasLength(1));
      expect(files.single.path, contains('test.app_cache_'));

      final content = await files.single.readAsString();
      expect(content, contains('xlogger file path:'));
      expect(content, contains('first raw message'));
      expect(content, contains('second raw message'));
      expect(content, isNot(contains('┌')));
    },
  );

  test('missing suffix writes to default suffix', () async {
    final dir = await Directory.systemTemp.createTemp('xlogger_default_');
    addTearDown(() async {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      XLogger.config(const XLoggerConfig());
    });

    XLogger.config(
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

  test('enabled false short-circuits file output', () async {
    final dir = await Directory.systemTemp.createTemp('xlogger_disabled_');
    addTearDown(() async {
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      XLogger.config(const XLoggerConfig());
    });

    XLogger.config(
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
