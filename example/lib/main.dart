import 'package:flutter/material.dart';
import 'package:x_logger_plus/x_logger_plus.dart';

void main() {
  runApp(const LoggerExampleApp());
}

class LoggerExampleApp extends StatelessWidget {
  const LoggerExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XLogger File Test',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const LogTestPage(),
    );
  }
}

class LogTestPage extends StatefulWidget {
  const LogTestPage({super.key});

  @override
  State<LogTestPage> createState() => _LogTestPageState();
}

class _LogTestPageState extends State<LogTestPage> {
  static const _appIdentifier = 'com.example.xlogger_example';
  double _rollingMinutes = 30;
  String _folder = 'Not resolved';
  String _status = 'Ready';
  int _sequence = 0;
  final List<String> _events = [];

  @override
  void initState() {
    super.initState();
    _initLogger();
  }

  void _initLogger() {
    XLogger.init(
      const XLoggerConfig(
        enabled: true,
        fileEnabled: true,
        fileAppIdentifier: _appIdentifier,
      ),
    );
    setState(() {
      _status = 'Initialized: ${_rollingMinutes.round()} minute rolling window';
      _events.insert(0, 'XLogger.init');
    });
  }

  void _writeLog({required String suffix}) {
    _sequence++;
    xlog.d(
      'Test log #$_sequence. Restart the app and write this suffix again.',
      tag: 'FileRollingTest',
      suffix: suffix,
    );
    setState(() {
      _status = 'Wrote #$_sequence to suffix: $suffix';
      _events.insert(0, 'xlog.d #$_sequence -> $suffix');
    });
  }

  Future<void> _resolveFolder() async {
    final folder = await XLogger.logFolderPath();
    if (!mounted) return;
    setState(() {
      _folder = folder;
      _status = 'Log folder resolved';
      _events.insert(0, 'XLogger.logFolderPath');
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('XLogger 文件测试')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('文件滚动与跨启动复用测试', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('App identifier: $_appIdentifier'),
            const SizedBox(height: 24),
            Text('滚动窗口：${_rollingMinutes.round()} 分钟'),
            Slider(
              value: _rollingMinutes,
              min: 1,
              max: 60,
              divisions: 59,
              label: '${_rollingMinutes.round()} 分钟',
              onChanged: (value) => setState(() => _rollingMinutes = value),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _initLogger,
              icon: const Icon(Icons.restart_alt),
              label: const Text('模拟重启后初始化'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _writeLog(suffix: 'cache'),
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: const Text('写入 cache'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _writeLog(suffix: 'default'),
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('写入 default'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _resolveFolder,
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('获取日志目录'),
            ),
            const SizedBox(height: 24),
            Text('当前状态', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(_status),
            const SizedBox(height: 16),
            Text('日志目录', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            SelectableText(_folder),
            const SizedBox(height: 24),
            Text('操作记录', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            if (_events.isEmpty) const Text('暂无操作'),
            ..._events.map(
              (event) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(event),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
