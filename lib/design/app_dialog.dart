import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'app_controls.dart';

/// 对话框里的一个动作。
class AppDialogAction {
  const AppDialogAction({
    required this.label,
    this.onPressed,
    this.isPrimary = false,
    this.isDestructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool isDestructive;
}

/// 打开一个应用统一的 M3E 对话框。
Future<T?> showAppDialog<T>({
  required BuildContext context,
  String? title,
  String? message,
  IconData? icon,
  required List<AppDialogAction> actions,
  bool barrierDismissible = true,
}) {
  return M3EDialog.show<T>(
    context,
    barrierDismissible: barrierDismissible,
    dialog: M3EDialog(
      title: title,
      icon: icon == null ? null : Icon(icon),
      content: message == null ? null : Text(message),
      actions: [for (final action in actions) _buildAction(context, action)],
    ),
  );
}

/// 带自定义内容区的对话框（更新说明、进度列表等）。
Future<T?> showAppCustomDialog<T>({
  required BuildContext context,
  String? title,
  Widget? content,
  List<Widget> actions = const [],
  bool barrierDismissible = true,
}) {
  return M3EDialog.show<T>(
    context,
    barrierDismissible: barrierDismissible,
    dialog: M3EDialog(title: title, content: content, actions: actions),
  );
}

Widget _buildAction(BuildContext context, AppDialogAction action) {
  final style = action.isPrimary ? M3EButtonStyle.filled : M3EButtonStyle.text;
  final scheme = Theme.of(context).colorScheme;
  return AppButton(
    style: style,
    onPressed: action.onPressed,
    decoration: action.isDestructive
        ? M3EButtonDecoration(
            foregroundColor: WidgetStatePropertyAll(scheme.error),
          )
        : null,
    child: Text(action.label),
  );
}

/// 兼容旧调用点：对话框内容由 M3E 组件渲染。
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    this.title,
    this.message,
    this.icon,
    required this.actions,
  });

  final String? title;
  final String? message;
  final IconData? icon;
  final List<AppDialogAction> actions;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return M3EDialog(
      title: title,
      icon: icon == null ? null : Icon(icon),
      content: message == null ? null : Text(message),
      actions: [for (final action in actions) _buildAction(context, action)],
    );
  }
}

/// 弹出一个只有一段说明、一个「知道了」的提示框。
Future<void> showAppNotice(
  BuildContext context, {
  required String message,
  String? title,
  IconData? icon,
}) {
  return showAppDialog<void>(
    context: context,
    title: title,
    message: message,
    icon: icon,
    actions: [
      AppDialogAction(
        label: '知道了',
        isPrimary: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

/// 确认框：返回 true 表示用户确认。
Future<bool> showAppConfirm(
  BuildContext context, {
  required String message,
  String? title,
  String confirmLabel = '确定',
  String cancelLabel = '取消',
  bool destructive = false,
}) async {
  final result = await showAppDialog<bool>(
    context: context,
    title: title,
    message: message,
    icon: destructive ? M3EIcons.warning_amber_rounded : null,
    actions: [
      AppDialogAction(
        label: cancelLabel,
        onPressed: () => Navigator.of(context).pop(false),
      ),
      AppDialogAction(
        label: confirmLabel,
        isPrimary: !destructive,
        isDestructive: destructive,
        onPressed: () => Navigator.of(context).pop(true),
      ),
    ],
  );
  return result ?? false;
}

/// 从一组选项里选一个（单选列表对话框）。
Future<T?> showAppChoiceDialog<T>(
  BuildContext context, {
  required String title,
  required List<(T value, String label, IconData? icon)> options,
  T? selected,
}) {
  return M3EDialog.show<T>(
    context,
    dialog: Builder(
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return M3EDialog(
          title: title,
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final option in options)
                  AppListItem(
                    leading: option.$3 == null
                        ? null
                        : Icon(
                            option.$3,
                            color: option.$1 == selected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                    headline: option.$2,
                    trailing: option.$1 == selected
                        ? Icon(
                            M3EIcons.check_rounded,
                            color: theme.colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(dialogContext).pop(option.$1),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
