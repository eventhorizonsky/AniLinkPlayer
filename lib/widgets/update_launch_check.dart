import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import 'update_dialog.dart';

/// 启动后延迟检查更新，并在回到前台时再尝试一次。
///
/// 参考 dsh-Go 的时机策略：
/// * 启动后等 6 秒，避免和首屏加载抢资源/视线；
/// * 回到前台时重试，但受每日节流约束；
/// * 当前不在主页面（被详情/设置等路由覆盖）或键盘弹出时不弹窗，
///   避免打断正在阅读、输入的人；新版本仍会留在「关于」页的标记里。
class UpdateLaunchCheck extends StatefulWidget {
  const UpdateLaunchCheck({super.key, this.delay = const Duration(seconds: 6)});

  final Duration delay;

  @override
  State<UpdateLaunchCheck> createState() => _UpdateLaunchCheckState();
}

class _UpdateLaunchCheckState extends State<UpdateLaunchCheck> {
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () => unawaited(_run()));
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_onResume()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }

  bool get _foreground =>
      (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
      AppLifecycleState.resumed;

  Future<void> _onResume() async {
    // 启动计时器还没到点时，交给那次计时器处理，避免重复检查。
    if (_timer?.isActive ?? false) return;
    await _run();
  }

  Future<void> _run() async {
    if (!mounted || !_foreground || _running) return;
    final scope = AppScope.maybeOf(context);
    final controller = scope?.updates;
    if (scope == null || controller == null) return;
    _running = true;
    try {
      final offer = await controller.autoCheckIfDue(
        enabled: scope.settings.value.autoCheckUpdates,
      );
      if (!offer || !mounted || !_foreground) return;
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (View.of(context).viewInsets.bottom > 0) return;
      await showUpdateDialog(context, controller);
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
