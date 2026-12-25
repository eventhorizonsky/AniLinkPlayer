import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/update_controller.dart';
import 'update_dialog.dart';

/// 启动后延迟检查更新，并在回到前台时再尝试一次。
///
/// 参考 dsh-Go 的时机策略：
/// * 启动后等 6 秒，避免和首屏加载抢资源/视线；
/// * 回到前台时重试，但受每小时节流约束；
/// * 当前不在主页面（被详情/设置等路由覆盖）或键盘弹出时不弹窗，
///   避免打断正在阅读、输入的人；等回到主页面且键盘收起后再展示，
///   不会因为一次时机不对就把更新提示吞掉。
class UpdateLaunchCheck extends StatefulWidget {
  const UpdateLaunchCheck({
    super.key,
    this.delay = const Duration(seconds: 6),
    this.controller,
    this.enabled,
  });

  final Duration delay;

  /// 测试或独立页面可注入；默认读取 `AppScope.updates`。
  final UpdateController? controller;

  /// 测试或独立页面可注入；默认读取站点设置中的自动检查开关。
  final bool? enabled;

  @override
  State<UpdateLaunchCheck> createState() => _UpdateLaunchCheckState();
}

class _UpdateLaunchCheckState extends State<UpdateLaunchCheck> {
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _running = false;

  /// 自动检查已经找到、但因为不在主页面或键盘打开而尚未展示的版本。
  String? _pendingVersion;

  /// 本次进程已经自动展示过的版本，用户点「稍后」后不要立刻重复弹窗。
  String? _shownVersion;

  @override
  void initState() {
    super.initState();
    _schedule(widget.delay);
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_onResume()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(_run()));
  }

  bool get _foreground =>
      (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
      AppLifecycleState.resumed;

  bool get _canPresent {
    if (!mounted || !_foreground) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    if (View.of(context).viewInsets.bottom > 0) return false;
    return true;
  }

  Future<void> _onResume() async {
    // 启动计时器还没到点时，交给那次计时器处理，避免重复检查。
    if (_timer?.isActive ?? false) return;
    await _run();
  }

  Future<void> _run() async {
    if (!mounted || !_foreground || _running) return;
    // 不在主页面或键盘打开时，先不消耗检查节流；稍后继续尝试。
    if (!_canPresent) {
      _schedule(const Duration(seconds: 2));
      return;
    }
    final scope = AppScope.maybeOf(context);
    final controller = widget.controller ?? scope?.updates;
    final enabled =
        widget.enabled ?? scope?.settings.value.autoCheckUpdates ?? false;
    if (controller == null) return;
    _running = true;
    try {
      final offer = await controller.autoCheckIfDue(enabled: enabled);
      if (!mounted || !_foreground) return;
      final latest = controller.latest;
      if (offer && latest != null) {
        _pendingVersion = latest.version;
      }
      if (!enabled || latest == null) return;
      if (_pendingVersion != latest.version) return;
      if (_shownVersion == latest.version) {
        _pendingVersion = null;
        return;
      }
      // 检查期间用户可能已经离开主页面或弹出键盘：保留这次更新提示，
      // 等页面重新可见时再弹窗，不要吞掉。
      if (!_canPresent) {
        _schedule(const Duration(seconds: 2));
        return;
      }
      _pendingVersion = null;
      _shownVersion = latest.version;
      await showUpdateDialog(context, controller);
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
