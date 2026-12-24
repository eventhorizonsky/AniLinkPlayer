import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 菜单里的一项。
class AppMenuItem<T> {
  const AppMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.destructive = false,
    this.enabled = true,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool destructive;
  final bool enabled;
}

/// 打开一个应用统一的 M3E 菜单（锚定在 [globalPosition]）。
Future<T?> showAppMenu<T>({
  required BuildContext context,
  required Offset globalPosition,
  required List<AppMenuItem<T>> items,
}) {
  return showM3EMenu<T>(
    context: context,
    anchor: Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
    position: M3EMenuAnchorPosition.bottomStart,
    closeOnSelect: true,
    children: [
      for (final item in items)
        M3EMenuEntry(
          label: item.label,
          leading: item.icon == null ? null : Icon(item.icon, size: 20),
          enabled: item.enabled,
          isDestructive: item.destructive,
          value: item.value,
        ),
    ],
  );
}

/// 从某个 widget 的位置弹出菜单（常用：长按列表项）。
Future<T?> showAppMenuAt<T>({
  required BuildContext context,
  required BuildContext anchorContext,
  required List<AppMenuItem<T>> items,
}) {
  final box = anchorContext.findRenderObject();
  if (box is! RenderBox) return Future<T?>.value();
  final origin = box.localToGlobal(Offset.zero);
  return showAppMenu<T>(
    context: context,
    globalPosition: origin + Offset(box.size.width * 0.5, box.size.height),
    items: items,
  );
}
