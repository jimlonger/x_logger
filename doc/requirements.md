# x_logger_plus 需求文档

## 1. 背景

`x_logger_plus` 计划作为一个可发布到 pub.dev 的可复用 Flutter package，结合两个成熟日志库的能力：

- `logger`：由 SourceHorizon 维护，用于应用级日志输出。
- `pretty_dio_logger`：由 Milad-Akarie 维护，本项目参考其可读输出风格，但不直接依赖其拦截器实现。

目标是为 Flutter 应用提供统一的日志入口，同时让网络日志可以按需启用，默认更适合开发与调试场景。包的 API、依赖、文档、示例和测试都应按可复用 package 的标准设计，而不是绑定某个单一业务 App。

## 2. 目标

- 提供简单的应用日志 API，覆盖 debug、info、warning、error、fatal 等级。
- 封装 `logger`，避免调用方直接依赖底层配置细节。
- 提供 Dio 一键接入能力，并输出详细的请求与响应日志。
- 所有日志，包括超长日志，都必须保持统一的 `logger` 样式输出。
- 支持将所有已打印日志按顺序、非阻塞地写入本地文件。
- 支持通过调用方传入的 `suffix` 对日志文件分组，便于同类日志统一导出。
- 支持按环境控制日志行为，尤其是 debug 环境下的详细网络日志。
- 不内置脱敏逻辑，调用方传入什么就输出什么。
- 保持包体能力小而清晰，行为可预测，易于测试。
- 满足 pub.dev 可发布 package 的基本要求，包括清晰 README、example、API 文档、license、changelog 和可运行测试。

## 3. 非目标

- 不替代 Firebase Crashlytics、Sentry 等崩溃上报工具。
- 第一版不实现远程日志采集或上传服务。
- 不把所有响应体解析或转换为自定义分析格式。

## 4. 目标用户

- 希望统一应用日志和网络日志入口的 Flutter 开发者。
- 使用 Dio，并希望在开发阶段看到可读网络日志的团队。
- 希望集中管理日志开关和文件导出的项目。

## 5. 核心能力

### 5.1 应用日志

包需要暴露轻量的应用日志 API：

- `verbose` 或 `trace`：非常详细的调试信息。
- `debug`：开发诊断信息。
- `info`：正常生命周期或业务事件。
- `warning`：可恢复的问题。
- `error`：失败日志，可附带 error 对象和 stack trace。
- `fatal`：不可恢复的严重失败。

应用日志底层基于 `logger`，并支持：

- 可配置 printer 样式。
- 默认 printer 使用 `PrettyPrinter(methodCount: 2, errorMethodCount: 12)` 方框样式；时间、等级图标、tag 和消息组合在同一内容行，例如 `[时间] 🐛[tag] message`。默认关闭 ANSI 颜色码，避免 Flutter/IDE 控制台显示转义字符。
- `methodCount` 和 `errorMethodCount` 必须可配置。
- 可配置 output，为后续扩展输出目标保留边界。
- 运行时启用或禁用日志打印。
- 超长日志保持为一次完整打印，并保持统一的 `logger` 视觉样式。
- 支持 String、object、map、list、error、stack trace 等输入。
- 可选文件输出，所有已打印日志都可以写入文件。

超长日志不能退化为裸 `print`。一次日志调用必须对应一次完整的 `logger` 事件，不得按字符分片为多次打印；继续通过配置好的 `logger` 实例输出，确保视觉样式一致。

Printer 配置规则：

- 默认使用带 `[时间] 图标[tag] 消息` 内容行的 `PrettyPrinter(methodCount: 2, errorMethodCount: 12)` 风格。
- `methodCount` 控制普通日志显示的调用栈方法数量，默认 2。
- `errorMethodCount` 控制 error/fatal 日志显示的调用栈方法数量，默认 12。
- 调用方可以通过 `printer` 直接传入完整自定义 printer。
- 当同时传入 `printer` 和 `methodCount` / `errorMethodCount` 时，`printer` 优先，数值字段只用于构建默认 `PrettyPrinter`。
- 相关配置必须通过 `XLogger.init` 生效；未配置时使用默认 PrettyPrinter 语义。

### 5.2 文件日志

文件日志必须可选、可配置。启用后，每一条通过总开关和过滤器的日志，都要在控制台输出之外写入本地文件。

文件输出的前提是日志有打印资格：如果日志总开关关闭，或日志被过滤器拦截，则即使 `fileEnabled` 为 true，也不能写入文件。

关闭日志打印时，调用方代码不能因为保留日志调用而影响 App 性能；关闭文件输出时，日志仍然正常打印，只是不产生文件相关开销：

- `enabled` 为 false 时，`xlog.d/i/w/e` 必须尽早同步短路。
- 短路后不能执行字符串拼接之外的重型格式化、JSON 编码、对象深拷贝、堆栈解析、长日志拆分、文件路径解析、文件创建、文件写入队列入队等操作。
- `fileEnabled` 为 false 且 `enabled` 为 true 时，只执行控制台日志输出，不得解析日志目录、创建日志文件、维护文件滚动状态或向文件写入队列添加任务。
- `enabled` 为 false 或未接入 Dio 拦截器时，不得格式化 request/response body，不得读取大体积响应体用于日志。
- 对于昂贵日志内容，API 应考虑支持 lazy message，例如 `xlog.dLazy(() => buildExpensiveMessage())`，只有日志真正会输出时才执行构造函数。

默认行为：

- 日志打印由 `enabled` 总开关控制。
- 文件输出由配置控制。
- `XLogger.init` 只初始化配置和内部状态，不解析日志目录、不创建日志文件。
- 日志文件只能在真正调用 `xlog.d/i/w/e/f/t` 或 Dio 日志写入路径时按需创建。
- 文件滚动间隔默认 30 分钟。
- 每次日志写入都必须先根据有效 `suffix` 查找当前活跃文件；未传 `suffix` 时使用 `fileDefaultSuffix`。
- 相同 `suffix` 的日志在当前滚动周期内写入同一个活跃文件。
- `fileRollingInterval` 表示同类型文件的滚动窗口；在同一个时间窗口内，相同 `suffix` 默认只会有一个活跃文件。
- 活跃文件状态需要优先使用内存缓存；当 App 重启或重新 `XLogger.init` 导致内存状态丢失时，必须从日志目录扫描同 `{appIdentifier}_{suffix}_...txt` 前缀的最新文件，若文件开始时间仍在 `fileRollingInterval` 内，则继续复用该文件。
- 只有在第一次写入某个 `suffix` 时没有可复用文件，或写入时已超过该 `suffix` 当前活跃文件的 `fileRollingInterval`，才创建下一个同类型文件。
- 仅调用 `XLogger.init` 后即使时间超过 `fileRollingInterval`，也不得主动创建或滚动文件；滚动判断只能由后续日志写入触发。
- 未传 `suffix` 的普通日志写入统一的默认文件。
- 文件名以平台应用标识、`suffix`、文件开始时间组成。
- 每条写入文件的日志都以当前毫秒级日志时间开头。
- 内部串行化写入，保证文件内容保持调用顺序。
- 调用方不需要 `await` 文件写入。
- 文件写入失败不能影响控制台日志输出。

公共 API 应支持基于 `suffix` 的分组：

```dart
xlog.d('Cache hit', suffix: 'cache');
xlog.i('Purchase started', suffix: 'purchase');
xlog.w('No suffix log'); // 写入默认文件
```

当 `suffix` 为 `purchase` 时，活跃文件命名应类似：

```text
{appIdentifier}_purchase_yyyyMMddHHmmss.txt
```

当调用方未传 `suffix` 时，必须使用配置中的 `fileDefaultSuffix`，默认建议为 `default` 或 `app`，并写入同一个默认日志文件组。

`appIdentifier` 的解析规则：

- Android：使用 `context.packageName`。
- iOS：使用 bundle identifier。
- 其他平台：使用包名、可执行文件名，或调用方提供的兜底值。

调用方应能通过配置覆盖自动解析出的应用标识，便于测试、多 flavor 或特殊宿主场景。

文件开始时间是该文件第一条日志的时间，不是滚动桶的固定开始时间。时间格式需要兼容日志导出分组逻辑：

```text
com.example.app_purchase_20260727143001.txt
```

如果需要更高唯一性，可以使用：

```text
com.example.app_purchase_20260727143001123000.txt
```

每条普通文件日志必须写成 `[时间] {logger 图标}{tag 与消息}`，例如 `[2026-07-27T14:30:01.123] 🐛[purchase] Purchase started`。普通日志不保存 `methodCount` 调用栈、PrettyPrinter 边框、分隔线、行首竖线或 ANSI 颜色码。只有 error 日志才在消息后保存 error 对象和由 `errorMethodCount` 裁剪的调用栈。文件名中的时间仍使用毫秒级精度：

```text
[2026-07-27T14:30:01.123] 🐛[purchase] Purchase started
```

多行日志和超长日志必须按顺序写入。文件输出使用紧凑文本格式；控制台保留 PrettyPrinter 样式，文件不保存普通日志调用栈。

当文件写入开启时，首次真正写入文件日志并解析到日志目录后，必须直接打印该日志目录路径一次，便于开发者定位日志文件夹。该提示不经过 `logger`，不输出调用栈、方框或具体文件名；同一个初始化后的 writer 只输出一次，即使后续不同 `suffix` 创建多个文件也不得重复输出。

文件目录规则：

- `platformLogDirectories` 是所有平台的默认兜底目录映射。
- 每个平台都可以在 `XLogger.init` 中单独配置输出目录到任意位置。
- 单平台专用配置优先级高于 `platformLogDirectories`，例如 `androidLogFolder`、`iosLogFolder`、`macosLogFolder`、`windowsLogFolder`、`linuxLogFolder`。
- 如果调用方配置了当前平台目录，必须优先使用最具体的当前平台目录。
- 平台目录配置可以是绝对目录，也可以是约定为应用 Documents 下相对目录的值，具体解析规则需要文档化。
- Android 默认使用相对目录 `logs`，解析到当前应用 Documents 下的 `logs` 目录。
- 如果调用方希望写入 Android 共享存储 Documents，例如 `/storage/emulated/0/Documents/logs`，可以通过 `androidLogFolder` 显式配置。
- iOS 写入应用 Documents 下的 `logs` 目录。
- 其他平台在支持时写入 application documents 目录下的 `logs` 目录。
- 包需要提供获取当前实际日志文件夹路径的 API，例如 `XLogger.logFolderPath()` 或 `xlog.logFolderPath()`，返回当前平台最终解析后的文件夹路径。

目录和文件命名行为应兼容 `baby_heart_android` 现有日志导出页面模式：

- 递归扫描 `Documents/logs`。
- 只处理 `.txt` 文件。
- 按 `_yyyyMMddHHmmss...txt` 前面的前缀分组，其中前缀为 `{appIdentifier}_{suffix}`。
- 分组和组内文件按修改时间倒序排列。
- 支持导出某个分组的最新文件或全部文件。
- 支持直接暴露原始文件路径用于分享、导出或复制。

保留策略必须可配置：

- 同一 `suffix` 默认最多保留 5 个文件，且必须可配置。
- 可选限制日志总大小。
- 可选清理空滚动目录。
- 默认值应保守，避免日志无限增长。

### 5.3 Dio 网络日志

包需要提供 Dio 网络日志的一键接入能力：

```dart
xlog.attachDio(dio);

// 或
dio.interceptors.add(xlog.dioInterceptor());
```

Dio 集成由 `x_logger_plus` 自己实现 Dio 拦截器，并匹配 `pretty_dio_logger` 的可读输出风格。`x_logger_plus` 必须控制最终打印路径，确保请求和响应日志仍然通过统一的 `logger` 样式输出。

请求日志中的 `Query:` 必须在同一行按 URL 查询串格式输出，例如 `Query: source=x_logger_plus&page=1`，而不是 map 的 `key: value` 格式。

每个 Dio 调用最多产生两次日志事件：

- 请求发送前输出一次请求日志。
- 收到响应后输出一次响应日志；如果请求失败，则输出一次错误日志。

Dio 日志写入独立的 `dio` suffix 文件，并使用普通文件滚动和跨启动复用规则。每一条 Dio 请求、响应或错误记录写入前必须增加一行 20 个等号组成的 `====================` 分隔线，随后完整写入对应网络诊断内容；不写入普通日志方法栈。Dio 错误不使用 `errorMethodCount`，也不输出 `DioException` 的独立异常区块或调用堆栈；仅输出拦截器生成的完整 `*** Dio Error ***` 请求诊断内容。

请求日志必须包含：

- HTTP method。
- 完整 URL，包括 base URL、path、query 参数。
- 请求 headers。
- query 参数。
- path 参数，如果可从 `RequestOptions.extra` 或调用方元数据中获得。
- 请求 body 或 form data。
- content type。
- 必要时输出 timeout 配置。
- extra 元数据。

响应日志必须包含：

- HTTP method。
- 完整 URL。
- status code 和 status message。
- 响应 headers。
- 响应 body。
- 可用时输出重定向信息。
- 如果拦截器记录了请求开始时间，则输出耗时。

错误日志必须包含：

- HTTP method。
- 完整 URL。
- 错误类型和错误信息。
- 请求 headers 和请求 body。
- 可用时输出响应 status、headers、body。
- 可用时输出 stack trace。

拦截器必须支持：

- 请求 header 输出。
- 请求 body 输出。
- 响应 header 输出。
- 响应 body 输出。
- 错误日志输出。
- compact 或 expanded 输出模式。
- 最大行宽。
- debug-only 启用。
- 请求/响应过滤器。
- 默认且必须保持“两次输出”模式。
- 当文件日志启用时，Dio 请求和响应日志写入独立的 `dio` suffix 文件；每一条记录以前置 20 个等号的 `====================` 行分隔。

### 5.4 敏感数据

`x_logger_plus` 不内置敏感字段脱敏逻辑。调用方传入什么内容，`x_logger_plus` 就按配置输出什么内容，包括 headers、query、body、error、stack trace 和文件日志。

如果调用方需要隐藏 token、password、cookie、手机号、邮箱或其他敏感数据，必须在调用 `xlog` 或发起 Dio 请求前自行处理。`x_logger_plus` 不修改、不隐藏、不替换调用方传入的内容。

### 5.5 日志过滤

包需要允许调用方跳过以下日志：

- 指定 URL path。
- 图片、下载、`Uint8List` 等二进制响应。
- 过大的响应体。
- 健康检查或轮询接口。

### 5.6 配置

包需要暴露统一配置模型，暂定为 `XLoggerConfig`，字段包括：

- `enabled`，表示是否输出日志打印，是所有输出链路的总开关，默认 true。
- `printer`
- `methodCount`
- `errorMethodCount`
- `output`
- `maxChunkLength`
- `fileEnabled`，表示是否启用文件写入，默认 false。
- `fileDirectory`，作为所有平台的默认兜底目录。
- `platformLogDirectories`，所有平台的默认兜底目录映射，例如 android、ios、macos、windows、linux、web。
- `androidLogFolder`
- `iosLogFolder`
- `macosLogFolder`
- `windowsLogFolder`
- `linuxLogFolder`
- `webLogFolder`
- `fileAppIdentifier`
- `fileRollingInterval`
- `fileDefaultSuffix`
- `fileMaxFilesPerSuffix`
- `fileMaxTotalBytes`
- `fileFlush`
- `networkRequestHeader`
- `networkRequestBody`
- `networkResponseHeader`
- `networkResponseBody`
- `networkError`
- `networkCompact`
- `networkMaxWidth`
- `networkLogCurl`
- `networkLogElapsedTime`

默认配置应在 debug 环境下开箱可用，在 release 环境下相对保守。

`XLogger.init` 应为唯一初始化/配置入口，并且是可选调用。调用方需要自定义配置时推荐使用它；不调用时，`xlog` 只需要输出日志打印，不写入文件，也不启用依赖配置的额外能力。

调用 `XLogger.init` 时，需要接收配置对象，并为全局便捷对象 `xlog` 保存配置：

```dart
XLogger.init(
  XLoggerConfig(
    enabled: true,
    methodCount: 2,
    errorMethodCount: 12,
    fileEnabled: true,
    platformLogDirectories: {
      XLogPlatform.android: 'logs',
      XLogPlatform.ios: 'logs', // 相对应用 Documents 目录
      XLogPlatform.macos: 'logs',
      XLogPlatform.windows: 'logs',
      XLogPlatform.linux: 'logs',
    },
    androidLogFolder: 'logs',
    iosLogFolder: 'logs',
    fileRollingInterval: Duration(minutes: 30),
    fileMaxFilesPerSuffix: 5,
  ),
);
```

只保留 `XLogger.init` 作为主配置入口，避免重复入口带来的歧义。历史 `XLogger.config` 如需保留，只能作为兼容别名并标记废弃。

如果在 `init` 前使用 `xlog`，必须回退到“仅打印”的默认配置，不应抛出异常。

### 5.7 日志发现与导出数据

包应暴露原始日志文件发现 API，让应用页面可以在不了解内部目录规则的情况下构建日志导出页面。

需要的数据模型：

- `XLogFileGroup`
- `appIdentifier`
- `suffix`
- `typeKey`，等于 `{appIdentifier}_{suffix}`
- `displayName`
- `files`
- `latestFile`
- `totalBytes`
- 文件路径
- 文件大小
- 修改时间

需要的服务能力：

- 确保日志根目录存在。
- 递归列出所有日志文件。
- 按 `{appIdentifier}_{suffix}` 前缀对日志文件分组。
- 分组按最新修改文件倒序排列。
- 组内文件按修改时间倒序排列。
- 返回原始文件路径，便于应用分享、复制、上传或检查 `.txt` 原始数据。

分组规则应匹配：

```text
{appIdentifier}_{suffix}_yyyyMMddHHmmss*.txt
```

这可以保持 `x_logger_plus` 与现有 `baby_heart_android` 日志导出页面逻辑兼容，同时允许应用后续替换为包内提供的原始元数据能力。

## 6. 预期公共 API

第一版实现应尽量接近以下 API：

```dart
XLogger.init(
  XLoggerConfig.debug(),
);

xlog.d('Cache hit', tag: 'UserRepository');
xlog.d('Cache hit', tag: 'UserRepository', suffix: 'cache');
xlog.i('User signed in');
xlog.w('Retrying request');
xlog.e(
  'Failed to load profile',
  error: error,
  stackTrace: stackTrace,
);

dio.interceptors.add(
  xlog.dioInterceptor(),
);

xlog.attachDio(dio);

final folder = await xlog.logFolderPath();
```

全局 `xlog` facade 是唯一主 API。调用方只通过 `XLogger.init` 配置全局日志器，并通过 `xlog.d`、`xlog.i`、`xlog.w`、`xlog.e` 等方法输出日志；不提供直接实例化 `XLogger` 作为常规用法。

## 7. 架构

实现应拆分为小文件：

- `x_logger_plus.dart`：公共导出。
- `src/x_logger.dart`：主 facade、全局 `xlog` 对象和唯一主 API。
- `src/x_logger_config.dart`：配置模型。
- `src/x_log_formatter.dart`：对象格式化。
- `src/x_log_file_writer.dart`：基于 suffix 的滚动文件写入器，内部串行化写入。
- `src/x_log_directory.dart`：平台感知的日志目录解析。
- `src/x_log_export_service.dart`：原始日志文件发现、分组和导出元数据。
- `src/x_dio_logger.dart`：自研 Dio 拦截器工厂，负责两段式请求/响应输出，并匹配 `pretty_dio_logger` 的可读风格。

应用级日志依赖 `logger`。
Dio 网络日志依赖 `dio`。
`pretty_dio_logger` 只作为输出风格参考，不作为必需运行时依赖。

文件日志通过 `logger` 的 `LogOutput` 获取 printer 已渲染的行，再由 `x_logger_plus` 旁路按 suffix 保存。控制台和文件使用同一个 `LogPrinter` 结果。推荐链路：

```text
xlog.d(msg, suffix)
 -> enabled 判断
 -> logger + PrettyPrinter / 自定义 printer
 -> 控制台：渲染行
 -> 文件：事件时间戳 + logger 图标 + 消息；error 追加 errorMethodCount 栈帧
```

## 8. 依赖

必需依赖：

- `logger`
- `dio`
- `path`
- `path_provider`

开发依赖：

- `flutter_test`
- `flutter_lints`

版本约束应兼容当前 `pubspec.yaml` 中的 Dart SDK 约束。

## 9. 发布环境行为

默认行为：

- 未调用 `XLogger.init`：只进行日志打印，不写入文件。
- `enabled: true`：允许应用日志和已接入的 Dio 日志打印，这是默认值。
- `enabled: false`：所有日志调用尽早短路，不打印、不写文件。
- `fileEnabled: true`：在日志有打印资格的前提下附加写入文件。
- `fileEnabled: false`：只进行控制台打印，不产生文件相关开销，这是默认值。

调用方必须可以显式覆盖这些默认行为。

## 10. 验收标准

- 项目暴露文档化的 `xlog` 调用入口。
- 全局 `xlog` facade 是唯一主 API，不提供直接实例化 `XLogger` 作为常规用法。
- `XLogger.init` 可以接收并应用 `XLoggerConfig`。
- 未调用 `init` 时，`xlog` 使用“仅打印、不写文件”的默认配置正常工作。
- `XLogger.init` 只应用配置，不创建日志目录和日志文件。
- `enabled` 默认值为 true。
- `fileEnabled` 默认值为 false。
- 应用日志可以按所有支持等级输出。
- 默认 printer 使用 `PrettyPrinter(methodCount: 2, errorMethodCount: 12)` 方框，并在内容行输出 `[时间] 图标[tag] 消息`。
- `methodCount` 和 `errorMethodCount` 可以通过配置修改。
- 传入自定义 `printer` 时，优先使用自定义 printer。
- 日志打印开关关闭时，不输出控制台日志，也不写入文件日志。
- 日志打印开关关闭时，日志调用必须尽早短路，不触发重型格式化、文件路径解析、文件队列或 Dio body 日志处理。
- 超长应用日志保持配置好的 `logger` 输出样式，不通过裸 `print` 输出。
- error 日志可以包含 error 对象和 stack trace。
- 文件输出可以通过配置启用或禁用。
- 文件输出启用后，每条具备打印资格并被接受的日志也会写入文件。
- 文件输出依赖打印开关；打印关闭时，即使文件输出开启也不写入文件。
- 文件输出关闭但日志打印开启时，只执行控制台输出，不解析目录、不创建文件、不维护滚动文件状态、不向文件写入队列入队。
- 文件输出默认 30 分钟滚动。
- 同一个 `fileRollingInterval` 时间窗口内，相同 `suffix` 只会创建并写入一个活跃文件，跨 App 重启或重新 `XLogger.init` 也必须复用窗口内已有文件。
- 超过 `fileRollingInterval` 后不会因为初始化而创建新文件；只有下一次写入对应 `suffix` 时才允许滚动创建。
- 首次文件日志写入并解析到日志目录时，直接输出日志目录完整路径一次，不经过 logger 的 methodCount/errorMethodCount 或 PrettyPrinter，不输出具体日志文件名。
- 相同 `suffix` 的日志写入同一个活跃滚动文件。
- 未传 `suffix` 的日志写入同一个默认活跃滚动文件。
- 相同 `suffix` 默认最多保留 5 个文件，且限制可配置。
- 文件名遵循 `{appIdentifier}_{suffix}_yyyyMMddHHmmss[SSSuuu].txt`，或其他文档化且兼容导出分组的格式。
- 每条文件日志都包含毫秒级时间戳。
- 每次文件写入都包含对应 logger 事件的毫秒级时间戳和消息。普通日志不保存 methodCount 调用栈；error 日志保存 error 对象和 errorMethodCount 调用栈。
- 文件写入内部串行化，并保持调用顺序。
- 调用方不需要 `await` 文件写入。
- 每个平台的输出文件夹都可以在 config 中分别配置。
- `platformLogDirectories` 作为默认兜底映射，单平台 `androidLogFolder`、`iosLogFolder` 等配置可以覆盖任意平台输出目录。
- 包能返回当前平台最终解析后的日志文件夹路径。
- Android 默认写入应用 Documents 下的 `logs` 目录，也可配置为共享存储 Documents 下的 `logs` 目录。
- iOS 写入应用 Documents 下的 `logs` 目录。
- 现有原始日志导出页面行为可以列出、分组、排序、分享最新文件和分享全部文件。
- 包内发现 API 返回可供导出页面使用的原始分组日志文件元数据。
- Dio 日志可以通过单个拦截器帮助方法启用。
- Dio 请求精确输出一次详细请求日志。
- Dio 成功响应精确输出一次详细响应日志。
- Dio 失败时，在请求日志之后精确输出一次详细错误日志。
- Dio 日志按照配置包含完整 URL、method、headers、query 参数、请求 body、响应 headers、响应 body、status 信息等。
- 文件日志启用时，Dio 请求和响应日志写入独立的 `dio` 文件，并遵循普通 suffix 相同的滚动、跨启动复用和保留策略；每一条 Dio 文件记录以前置 20 个等号的 `====================` 行分隔。
- Dio 日志是否输出由 `enabled` 总开关和是否接入 Dio 拦截器共同决定。
- 二进制响应可以被过滤。
- 单元测试覆盖默认配置、`enabled` 总开关、`fileEnabled` 文件开关、printer 默认值、`methodCount` / `errorMethodCount` 配置、自定义 printer 优先级、平台目录解析、日志文件夹路径返回、超长日志完整打印、文件 suffix 分组、滚动区间选择、串行写入顺序、Dio 两段式行为和过滤行为。
- README 包含安装和使用示例。
- 作为可发布到 pub.dev 的可复用 Flutter package，项目需要提供 example、API 文档、license、changelog，并移除私有应用发布限制。
