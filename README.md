# x_logger_plus

`x_logger_plus` 是一个计划发布到 pub.dev 的可复用 Flutter 日志 package，提供内置的应用日志能力和可选的文件日志。

初始实现需求见 [doc/requirements.md](doc/requirements.md)。

## 使用

不配置时默认只打印日志，不写入文件：

```dart
import 'package:x_logger_plus/x_logger_plus.dart';

xlog.i('App started');
```

开启文件日志：

```dart
XLogger.init(
  const XLoggerConfig(
    enabled: true,
    fileEnabled: true,
    fileDefaultSuffix: 'app',
  ),
);

xlog.d('Cache hit', tag: 'UserRepository', suffix: 'cache');
```

当前日志目录：

```dart
final folder = await xlog.logFolderPath();
```
