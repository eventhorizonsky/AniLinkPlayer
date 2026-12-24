import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'design_tokens.dart';

/// 容器角色。
enum SurfaceRole {
  /// 列表项、统计块这类独立小卡片。
  card,

  /// 一整块分组（设置页的一组、详情页的信息区）。
  group,

  /// 分组内部的行（设置页的一行）。
  row,

  /// 底部面板 / 侧滑面板。
  sheet,

  /// 弹窗。
  dialog,

  /// 标签 / 筛选 chip。
  chip,

  /// 顶栏 / 底栏 / 侧栏 / 迷你播放条。
  bar,
}

/// 统一容器：MD3 下是 M3E filled 卡片。
///
/// 所有「面」都走这里，圆角、底色与描边来自 [AppDesignTokens]，
/// 点击反馈由 `M3ECard.onPressed` 的 expressive 按压/形状动效处理。
class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.role = SurfaceRole.card,
    this.padding,
    this.margin,
    this.radius,
    this.color,
    this.onTap,
    this.borderSide,
    this.clipBehavior = Clip.antiAlias,
    this.showHairline = false,
  });

  final Widget child;
  final SurfaceRole role;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// 覆盖 token 圆角（少数需要特殊形状的地方用）。
  final double? radius;

  /// 覆盖 MD3 填充色。
  final Color? color;

  final VoidCallback? onTap;
  final BorderSide? borderSide;
  final Clip clipBehavior;

  /// 是否画 1dp 发丝描边。MD3 默认不画。
  final bool showHairline;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = AppDesign.of(context);
    final effectiveRadius = radius ?? _radiusFor(role, tokens);

    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    final surface = M3ECard(
      variant: M3ECardVariant.filled,
      padding: EdgeInsets.zero,
      borderRadius: BorderRadius.circular(effectiveRadius),
      color: color ?? _md3ColorFor(role, scheme),
      border:
          borderSide ??
          (showHairline
              ? BorderSide(color: scheme.outlineVariant, width: 1)
              : null),
      onPressed: onTap,
      clipBehavior: clipBehavior,
      child: content,
    );

    if (margin == null) return surface;
    return Padding(padding: margin!, child: surface);
  }

  static double _radiusFor(SurfaceRole role, AppDesignTokens tokens) {
    switch (role) {
      case SurfaceRole.card:
        return tokens.cardRadius;
      case SurfaceRole.group:
        return tokens.groupRadius;
      case SurfaceRole.row:
        return 12;
      case SurfaceRole.sheet:
        return tokens.sheetRadius;
      case SurfaceRole.dialog:
        return tokens.dialogRadius;
      case SurfaceRole.chip:
        return tokens.chipRadius;
      case SurfaceRole.bar:
        return tokens.barRadius;
    }
  }

  static Color _md3ColorFor(SurfaceRole role, ColorScheme scheme) {
    switch (role) {
      case SurfaceRole.card:
        return scheme.surfaceContainer;
      case SurfaceRole.group:
        return scheme.surfaceContainer;
      case SurfaceRole.row:
        return Colors.transparent;
      case SurfaceRole.sheet:
        return scheme.surfaceContainer;
      case SurfaceRole.dialog:
        return scheme.surfaceContainerHigh;
      case SurfaceRole.chip:
        return scheme.surfaceContainerHighest;
      case SurfaceRole.bar:
        return scheme.surfaceContainer;
    }
  }
}
