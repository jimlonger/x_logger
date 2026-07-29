# XLogger File Test

用于验证 `x_logger_plus` 文件日志的独立 Flutter 应用。它通过 `path: ../` 使用当前工作区中的 package 源码，不依赖已发布版本。

在本目录运行：

```sh
flutter pub get
flutter run
```

验证复用逻辑时，选择一个滚动时间窗口，点击 `Write cache`，彻底停止并再次启动应用，再点击相同按钮。若两次写入发生在窗口内，应继续写入同一个 `cache` 文件；`default` 是独立 suffix，会使用自己的文件。

`Show log folder` 会显示实际日志目录，便于在模拟器或桌面环境中检查文件数量。

`检测 Dio 请求` 会请求 JSONPlaceholder 的公开 `GET /posts/1` 接口，并附带 `Accept`、`Accept-Encoding`、`Accept-Language`、`User-Agent`、`X-XLogger-Example` 和 query 参数，便于验证请求日志中的 headers 与 query。若网络不可用，会输出错误日志。日志写入独立的 `dio` suffix 文件，并使用与应用日志相同的滚动和复用规则。
