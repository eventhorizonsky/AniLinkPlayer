import 'package:anilink_player_demo/design/app_sheet.dart';
import 'package:anilink_player_demo/data/update_controller.dart';
import 'package:anilink_player_demo/data/update_service.dart';
import 'package:anilink_player_demo/design/app_controls.dart';
import 'package:anilink_player_demo/theme.dart';
import 'package:anilink_player_demo/widgets/update_dialog.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('竖屏底部弹窗点击面板外区域可关闭', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showAppSheet<void>(
                  context: context,
                  builder: (_) => const Text('弹窗内容'),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('弹窗内容'), findsOneWidget);

    // 面板从底部展开，上方 20,20 在面板外的遮罩区域。
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('弹窗内容'), findsNothing);
  });

  testWidgets('浅色主题透明 AppBar 使用深色状态栏图标，深色主题反之', (tester) async {
    final light = buildTheme(
      brightness: Brightness.light,
      accent: AccentPreset.ember,
    );
    final dark = buildTheme(
      brightness: Brightness.dark,
      accent: AccentPreset.ember,
    );

    expect(
      light.appBarTheme.systemOverlayStyle?.statusBarIconBrightness,
      Brightness.dark,
    );
    expect(
      dark.appBarTheme.systemOverlayStyle?.statusBarIconBrightness,
      Brightness.light,
    );
  });

  testWidgets('浅色主题启用态开关圆点为白色', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          brightness: Brightness.light,
          accent: AccentPreset.ember,
        ),
        home: Scaffold(body: AppSwitch(value: true, onChanged: (_) {})),
      ),
    );
    final context = tester.element(find.byType(M3ESwitch));
    final m3e = M3ETheme.of(context);
    expect(
      m3e.switchTheme.thumbColor(m3e.colorScheme, enabled: true, value: true),
      Colors.white,
    );
  });

  testWidgets('更新弹窗可渲染更新说明', (tester) async {
    final controller = UpdateController(checker: (_) async => null)
      ..latest = const UpdateInfo(
        version: '9.9.9',
        tagName: 'v9.9.9',
        releaseUrl: 'https://example.com/release',
        notes: '## 更新内容\n\n- 修复了详情页双 Tab\n- 调整了更新弹窗',
      );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          brightness: Brightness.light,
          accent: AccentPreset.ember,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showUpdateDialog(context, controller),
              child: const Text('打开更新'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开更新'));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 v9.9.9'), findsOneWidget);
    expect(find.textContaining('修复了详情页双 Tab'), findsOneWidget);
    expect(find.text('稍后'), findsOneWidget);
    expect(find.text('打开发布页'), findsOneWidget);
  });
}
