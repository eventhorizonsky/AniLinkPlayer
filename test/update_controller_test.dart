import 'package:anilink_player_demo/data/update_controller.dart';
import 'package:anilink_player_demo/data/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('自动检查每日节流，并尊重跳过版本', () async {
    SharedPreferences.setMockInitialValues({});
    var now = DateTime(2026, 1, 1, 12);
    var calls = 0;
    final info = const UpdateInfo(
      version: '9.9.9',
      tagName: 'v9.9.9',
      releaseUrl: 'https://example.com/release',
      notes: '更新说明',
    );
    final controller = UpdateController(
      checker: (_) async {
        calls++;
        return info;
      },
      now: () => now,
    );
    addTearDown(controller.dispose);

    expect(await controller.autoCheckIfDue(enabled: true), isTrue);
    expect(calls, 1);

    // 同一天再次启动：不重复请求。
    expect(await controller.autoCheckIfDue(enabled: true), isFalse);
    expect(calls, 1);

    await controller.skipCurrent();
    now = now.add(const Duration(days: 1, minutes: 1));
    expect(await controller.autoCheckIfDue(enabled: true), isFalse);
    expect(calls, 2);

    // 用户手动检查时，即使跳过过该版本也仍然展示。
    expect(await controller.checkForUpdates(), isNotNull);
    expect(calls, 3);
  });

  test('关闭自动检查时不发请求', () async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    final controller = UpdateController(
      checker: (_) async {
        calls++;
        return null;
      },
    );
    addTearDown(controller.dispose);

    expect(await controller.autoCheckIfDue(enabled: false), isFalse);
    expect(calls, 0);
  });
}
