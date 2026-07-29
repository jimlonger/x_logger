import 'package:flutter_test/flutter_test.dart';

import 'package:xlogger_example/main.dart';

void main() {
  testWidgets('shows the file rolling controls', (WidgetTester tester) async {
    await tester.pumpWidget(const LoggerExampleApp());

    expect(find.text('文件滚动与跨启动复用测试'), findsOneWidget);
    expect(find.text('写入 cache'), findsOneWidget);
    expect(find.text('写入 default'), findsOneWidget);
    expect(find.text('模拟重启后初始化'), findsOneWidget);
    expect(find.text('检测 Dio 请求'), findsOneWidget);
  });
}
