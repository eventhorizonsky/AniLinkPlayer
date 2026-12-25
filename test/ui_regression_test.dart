import 'package:anilink_player_demo/design/app_sheet.dart';
import 'package:anilink_player_demo/data/update_controller.dart';
import 'package:anilink_player_demo/data/update_service.dart';
import 'package:anilink_player_demo/design/app_controls.dart';
import 'package:anilink_player_demo/theme.dart';
import 'package:anilink_player_demo/widgets/update_dialog.dart';
import 'package:anilink_player_demo/widgets/animated_tab_stack.dart';
import 'package:anilink_player_demo/widgets/user_avatar.dart';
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

  testWidgets('根导航切换播放过渡并保留页面状态', (tester) async {
    final index = ValueNotifier<int>(0);
    addTearDown(index.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<int>(
            valueListenable: index,
            builder: (context, value, _) => AnimatedTabStack(
              index: value,
              children: const [
                _CounterPage(key: ValueKey('page-a'), label: 'a'),
                _CounterPage(key: ValueKey('page-b'), label: 'b'),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('a:0'));
    await tester.pump();
    expect(find.text('a:1'), findsOneWidget);

    index.value = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    expect(find.text('a:1'), findsOneWidget);
    expect(find.text('b:0'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('a:1'), findsNothing);
    expect(find.text('b:0'), findsOneWidget);

    index.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('a:1'), findsOneWidget);
  });

  testWidgets('下拉刷新使用无阴影的标准 Material 指示器', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          brightness: Brightness.light,
          accent: AccentPreset.ember,
        ),
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async {},
            child: ListView(
              children: const [SizedBox(height: 600, child: Text('内容'))],
            ),
          ),
        ),
      ),
    );

    final indicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    expect(indicator.elevation, 0);
    expect(indicator.backgroundColor, isNotNull);
    expect(find.byType(M3ERefreshIndicator), findsNothing);
  });

  testWidgets('用户头像未设置时回退为用户名首字母', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          brightness: Brightness.light,
          accent: AccentPreset.ember,
        ),
        home: const Scaffold(
          body: Center(
            child: UserAvatarView(
              url: null,
              initial: 'alice',
              size: 64,
              radius: 16,
            ),
          ),
        ),
      ),
    );

    expect(find.text('A'), findsOneWidget);
  });
}

class _CounterPage extends StatefulWidget {
  const _CounterPage({super.key, required this.label});

  final String label;

  @override
  State<_CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<_CounterPage> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => setState(() => _count++),
        child: Text('${widget.label}:$_count'),
      ),
    );
  }
}
