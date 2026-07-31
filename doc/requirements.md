# x_logger_plus 需求文档

`x_logger_plus` 是一个可发布到 pub.dev 的 Flutter 日志 package，提供内置的统一应用日志入口和可选的本地文件日志。

## 核心能力

- 通过全局 `xlog` 输出 trace、debug、info、warning、error 与 fatal 日志。
- 使用 `PrettyPrinter` 提供可配置的控制台日志样式。
- 可选将已打印的日志按 suffix 分组、滚动写入本地文件。
- 支持查询日志目录，以及发现和导出日志文件。
- 支持配置日志开关、文件目录、应用标识、文件保留策略和输出目标。

## 使用方式

```dart
XLogger.init(
  const XLoggerConfig(
    enabled: true,
    fileEnabled: true,
    fileDefaultSuffix: 'app',
  ),
);

xlog.i('App started');
xlog.d('Cache hit', tag: 'UserRepository', suffix: 'cache');
```

日志文件仅在实际写入日志时创建；同一 suffix 的文件可按配置的滚动间隔复用和清理。
