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

Android 默认通过 `path_provider.getTemporaryDirectory()` 写入应用私有 cache
目录下的 `logs`，不会将路径强制改写成 `/data/data/<package>`。
如需改为 documents 目录，可配置：

```dart
XLogger.init(
  const XLoggerConfig(
    fileEnabled: true,
    androidFileBaseDirectory: XLogBaseDirectory.documents,
  ),
);
```

当前日志目录：

```dart
final folder = await xlog.logFolderPath();
```
