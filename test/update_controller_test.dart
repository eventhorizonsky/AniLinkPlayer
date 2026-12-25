import 'package:anilink_player_demo/data/update_controller.dart';
import 'package:anilink_player_demo/data/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('自动检查按小时节流，并尊重跳过版本', () async {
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

    // 不满一小时仍不重复请求。
    now = now.add(const Duration(minutes: 30));
    expect(await controller.autoCheckIfDue(enabled: true), isFalse);
    expect(calls, 1);

    await controller.skipCurrent();
    now = now.add(const Duration(minutes: 31));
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

  test('自动检查请求失败不写入节流时间，恢复后可以立即重试', () async {
    SharedPreferences.setMockInitialValues({});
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
        if (calls == 1) throw const UpdateException('network down');
        return info;
      },
      now: () => DateTime(2026, 1, 1, 12),
    );
    addTearDown(controller.dispose);

    expect(await controller.autoCheckIfDue(enabled: true), isFalse);
    expect(calls, 1);
    expect(controller.lastAutoCheckAt, isNull);

    // 网络恢复后无需等待一小时。
    expect(await controller.autoCheckIfDue(enabled: true), isTrue);
    expect(calls, 2);
    expect(controller.lastAutoCheckAt, isNotNull);
  });

  test('旧版本保存的自动检查时间不会阻塞新版本检查', () async {
    final now = DateTime(2026, 1, 1, 12);
    SharedPreferences.setMockInitialValues({
      'update_last_auto_check_ms': now.millisecondsSinceEpoch,
      'update_last_auto_check_version': '1.5.6',
    });
    var calls = 0;
    final controller = UpdateController(
      checker: (_) async {
        calls++;
        return null;
      },
      now: () => now,
    );
    addTearDown(controller.dispose);

    await controller.autoCheckIfDue(enabled: true);
    // 测试环境 currentVersion 不是 1.5.6，旧版本的节流记录应被忽略。
    expect(calls, 1);
  });
}
