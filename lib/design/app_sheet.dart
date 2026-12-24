import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 打开一个应用统一的 M3E 底部面板。
///
/// 面板的拖拽勾柄、半屏/全屏吸附、遮罩与圆角全部交给
/// [M3EBottomSheet.show]，不再使用 Material 的 `showModalBottomSheet`。
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool expandable = true,
  Color? barrierColor,
}) {
  return M3EBottomSheet.show<T>(
    context,
    builder: builder,
    showDragHandle: true,
    enableDrag: true,
    isDismissible: true,
    initialValue: M3EBottomSheetValue.collapsed,
    expandToFullScreen: expandable,
  );
}
