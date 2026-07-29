import 'package:dio/dio.dart';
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
  static const _appIdentifier = 'com.example.xloggerExample';
  double _rollingMinutes = 30;
  String _folder = 'Not resolved';
  String _status = 'Ready';
  int _sequence = 0;
  final List<String> _events = [];
  Dio? _dio;
  bool _isRequesting = false;

  @override
  void initState() {
    super.initState();
    _initLogger();
  }

  void _initLogger() {
    XLogger.init(XLoggerConfig(enabled: true, fileEnabled: true));
    _dio = Dio(
      BaseOptions(
        baseUrl: 'https://jsonplaceholder.typicode.com',
        headers: const {
          'Accept': 'application/json',
          'Accept-Encoding': 'gzip',
          'Accept-Language': 'zh-CN,zh;q=0.9',
          'User-Agent': 'x_logger_plus-example/1.0',
          'X-XLogger-Example': 'dio-request-check',
        },
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    xlog.attachDio(_dio!);
    setState(() {
      _status = 'Initialized: ${_rollingMinutes.round()} minute rolling window';
      _events.insert(0, 'XLogger.init');
    });
  }

  Future<void> _sendDioRequest() async {
    final dio = _dio;
    if (dio == null || _isRequesting) return;

    setState(() {
      _isRequesting = true;
      _status = '正在检测 Dio 请求';
    });

    try {
      final response = await dio.get<dynamic>(
        '/posts/1',
        queryParameters: const {'source': 'x_logger_plus'},
      );
      if (!mounted) return;
      setState(() {
        _status = 'Dio 请求完成：${response.statusCode}';
        _events.insert(
          0,
          'Dio ${response.requestOptions.method} -> ${response.statusCode}',
        );
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = 'Dio 请求失败：${error.type}';
        _events.insert(0, 'Dio error -> ${error.type}');
      });
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
      }
    }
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
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isRequesting ? null : _sendDioRequest,
              icon: const Icon(Icons.http),
              label: const Text('检测 Dio 请求'),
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
