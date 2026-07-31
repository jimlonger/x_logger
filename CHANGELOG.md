## Unreleased

- Added configurable base directories for file logs.
- Android now defaults to the path_provider cache directory without forcing path rewrites.

## 0.1.1

- Added on-demand rolling file reuse across app restarts and `XLogger.init` calls.
- Added a full Flutter example and compact timestamped file output.

## 0.1.0

- Initial reusable x_logger_plus package implementation.
- Added global `xlog` facade and `XLogger.config`.
- Added PrettyPrinter console output and optional rolling file logs.
