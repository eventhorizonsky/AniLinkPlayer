import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 应用统一的 M3E Snackbar 入口。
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
