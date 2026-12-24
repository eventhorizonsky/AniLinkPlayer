import 'package:material_ui/material_ui.dart';

/// 轻量可点击区域：替代 Material `InkWell` / `InkResponse`。
///
/// M3E 的弹层（BottomSheet / Dialog）不再保证上方存在 Material 墨迹层，
/// 旧 InkWell 会抛 “No Material widget found”。这里统一改用
/// `GestureDetector`，既保留点击/长按/按压回调，又不再依赖 Material 祖先。
/// 视觉上的按压反馈交给外层 M3E 组件或调用方传入的 `onHighlightChanged`。
class AppTappable extends StatelessWidget {
  const AppTappable({
    super.key,
    required this.child,
    this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.onHighlightChanged,
    this.borderRadius,
    this.customBorder,
    this.radius,
    this.splashColor,
    this.highlightColor,
    this.hoverColor,
    this.focusColor,
    this.overlayColor,
    this.splashFactory,
    this.behavior,
    this.mouseCursor,
    this.enableFeedback,
    this.containedInkWell,
    this.highlightShape,
    this.excludeFromSemantics,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final GestureTapCancelCallback? onTapCancel;
  final ValueChanged<bool>? onHighlightChanged;

  // 以下参数为兼容旧 InkWell 调用点保留，GestureDetector 不使用。
  final BorderRadiusGeometry? borderRadius;
  final ShapeBorder? customBorder;
  final double? radius;
  final Color? splashColor;
  final Color? highlightColor;
  final Color? hoverColor;
  final Color? focusColor;
  final Object? overlayColor;
  final Object? splashFactory;
  final HitTestBehavior? behavior;
  final MouseCursor? mouseCursor;
  final bool? enableFeedback;
  final bool? containedInkWell;
  final BoxShape? highlightShape;
  final bool? excludeFromSemantics;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: behavior ?? HitTestBehavior.opaque,
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      onLongPress: onLongPress,
      onTapDown: (details) {
        onTapDown?.call(details);
        onHighlightChanged?.call(true);
      },
      onTapUp: (details) {
        onTapUp?.call(details);
        onHighlightChanged?.call(false);
      },
      onTapCancel: () {
        onTapCancel?.call();
        onHighlightChanged?.call(false);
      },
      child: child,
    );
  }
}
