# x_logger_plus

`x_logger_plus` 是一个计划发布到 pub.dev 的可复用 Flutter 日志 package，提供基于 `logger` 的应用日志能力，以及可选的 Dio 网络日志接入能力。

初始实现需求见 [doc/requirements.md](doc/requirements.md)。

## 使用

不配置时默认只打印日志，不写入文件：

```dart
import 'package:x_logger_plus/x_logger_plus.dart';

xlog.i('App started');
```

开启文件日志：

```dart
XLogger.config(
  const XLoggerConfig(
    enabled: true,
    fileEnabled: true,
    fileDefaultSuffix: 'app',
  ),
);

xlog.d('Cache hit', tag: 'UserRepository', suffix: 'cache');
```

Dio 接入：

```dart
xlog.attachDio(dio);
```

当前日志目录：

```dart
final folder = await xlog.logFolderPath();
```
