import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 应用统一的 M3E Snackbar 入口。
///
/// 全应用不再直接使用 `ScaffoldMessenger` / `SnackBar`；M3E 的 Snackbar
/// 自带一次只显示一条的控制器、expressive 形状与动效。
void showAppSnackBar(
  BuildContext context, {
  required String message,
  String? actionLabel,
  VoidCallback? onAction,
  bool showCloseButton = false,
  Duration? duration,
}) {
  M3ESnackbar.show(
    context,
    message: message,
    actionLabel: actionLabel,
    onAction: onAction,
    showCloseButton: showCloseButton,
    duration: duration,
  );
}
