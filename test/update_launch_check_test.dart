import 'package:anilink_player_demo/data/update_controller.dart';
import 'package:anilink_player_demo/data/update_service.dart';
import 'package:anilink_player_demo/widgets/update_launch_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('自动检查遇到二级页面会等待，回到主页面后再检查并弹窗', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const info = UpdateInfo(
      version: '9.9.9',
      tagName: 'v9.9.9',
      releaseUrl: 'https://example.com/release',
      notes: '修复若干问题',
    );
    final controller = UpdateController(
      checker: (_) async => info,
      now: () => DateTime(2026, 1, 1, 12),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.initialize);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(body: Text('详情页')),
                    ),
                  ),
                  child: const Text('打开详情'),
                ),
                UpdateLaunchCheck(
                  controller: controller,
                  enabled: true,
                  delay: const Duration(seconds: 6),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开详情'));
    await tester.pumpAndSettle();

    // 停留在详情页时到点也不检查，不打断用户，也不消耗节流时间。
    await tester.pump(const Duration(seconds: 6));
    expect(controller.latest, isNull);
    expect(find.textContaining('发现新版本'), findsNothing);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('详情页'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(controller.latest?.version, '9.9.9');
    expect(find.textContaining('发现新版本'), findsOneWidget);
  });
}
