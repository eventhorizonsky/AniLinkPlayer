import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 应用控件层：统一转发到 Material 3 Expressive。
///
/// 页面只依赖 `App*` 控件，不再直接散落 `M3E*` 构造；样式、形状、
/// 状态层与动效全部由 M3E 提供。
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.onPressed,
    this.child,
    this.icon,
    this.label,
    this.selectedIcon,
    this.selectedLabel,
    this.isSelected,
    this.style = M3EButtonStyle.filled,
    this.size = M3EButtonSize.sm,
    this.shape = M3EButtonShape.round,
    this.enabled = true,
    this.isGroupConnected = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.decoration,
    this.tooltip,
    this.semanticLabel,
    this.autofocus = false,
    this.onLongPress,
  });

  const AppButton.filled({
    super.key,
    required this.onPressed,
    this.child,
    this.icon,
    this.label,
    this.selectedIcon,
    this.selectedLabel,
    this.isSelected,
    this.size = M3EButtonSize.sm,
    this.shape = M3EButtonShape.round,
    this.enabled = true,
    this.isGroupConnected = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.decoration,
    this.tooltip,
    this.semanticLabel,
    this.autofocus = false,
    this.onLongPress,
  }) : style = M3EButtonStyle.filled;

  const AppButton.tonal({
    super.key,
    required this.onPressed,
    this.child,
    this.icon,
    this.label,
    this.selectedIcon,
    this.selectedLabel,
    this.isSelected,
    this.size = M3EButtonSize.sm,
    this.shape = M3EButtonShape.round,
    this.enabled = true,
    this.isGroupConnected = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.decoration,
    this.tooltip,
    this.semanticLabel,
    this.autofocus = false,
    this.onLongPress,
  }) : style = M3EButtonStyle.tonal;

  const AppButton.outlined({
    super.key,
    required this.onPressed,
    this.child,
    this.icon,
    this.label,
    this.selectedIcon,
    this.selectedLabel,
    this.isSelected,
    this.size = M3EButtonSize.sm,
    this.shape = M3EButtonShape.round,
    this.enabled = true,
    this.isGroupConnected = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.decoration,
    this.tooltip,
    this.semanticLabel,
    this.autofocus = false,
    this.onLongPress,
  }) : style = M3EButtonStyle.outlined;

  const AppButton.text({
    super.key,
    required this.onPressed,
    this.child,
    this.icon,
    this.label,
    this.selectedIcon,
    this.selectedLabel,
    this.isSelected,
    this.size = M3EButtonSize.sm,
    this.shape = M3EButtonShape.round,
    this.enabled = true,
    this.isGroupConnected = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.decoration,
    this.tooltip,
    this.semanticLabel,
    this.autofocus = false,
    this.onLongPress,
  }) : style = M3EButtonStyle.text;

  factory AppButton.icon({
    Key? key,
    required VoidCallback? onPressed,
    required Widget icon,
    required Widget label,
    Widget? selectedIcon,
    Widget? selectedLabel,
    bool? isSelected,
    M3EButtonStyle style = M3EButtonStyle.filled,
    M3EButtonSize size = M3EButtonSize.sm,
    M3EButtonShape shape = M3EButtonShape.round,
    bool enabled = true,
    bool isGroupConnected = false,
    bool isFirstInGroup = true,
    bool isLastInGroup = true,
    M3EButtonDecoration? decoration,
    String? tooltip,
    String? semanticLabel,
    bool autofocus = false,
    VoidCallback? onLongPress,
  }) {
    return AppButton(
      key: key,
      onPressed: onPressed,
      icon: icon,
      label: label,
      selectedIcon: selectedIcon,
      selectedLabel: selectedLabel,
      isSelected: isSelected,
      style: style,
      size: size,
      shape: shape,
      enabled: enabled,
      isGroupConnected: isGroupConnected,
      isFirstInGroup: isFirstInGroup,
      isLastInGroup: isLastInGroup,
      decoration: decoration,
      tooltip: tooltip,
      semanticLabel: semanticLabel,
      autofocus: autofocus,
      onLongPress: onLongPress,
    );
  }

  final VoidCallback? onPressed;
  final Widget? child;
  final Widget? icon;
  final Widget? label;
  final Widget? selectedIcon;
  final Widget? selectedLabel;
  final bool? isSelected;
  final M3EButtonStyle style;
  final M3EButtonSize size;
  final M3EButtonShape shape;
  final bool enabled;
  final bool isGroupConnected;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final M3EButtonDecoration? decoration;
  final String? tooltip;
  final String? semanticLabel;
  final bool autofocus;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return M3EButton(
      onPressed: onPressed,
      icon: icon,
      label: label,
      selectedIcon: selectedIcon,
      selectedLabel: selectedLabel,
      isSelected: isSelected,
      style: style,
      size: size,
      shape: shape,
      enabled: enabled,
      isGroupConnected: isGroupConnected,
      isFirstInGroup: isFirstInGroup,
      isLastInGroup: isLastInGroup,
      decoration: decoration,
      tooltip: tooltip,
      semanticLabel: semanticLabel,
      autofocus: autofocus,
      onLongPress: onLongPress,
      child: child,
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.semanticLabel,
    this.variant = M3EIconButtonVariant.filled,
    this.size = M3EIconButtonSize.sm,
    this.shape = M3EIconButtonShapeVariant.round,
    this.width = M3EIconButtonWidth.defaultWidth,
    this.isSelected,
    this.selectedIcon,
    this.enableFeedback,
    this.badgeValue,
    this.visualSize,
    this.decoration,
    this.isGroupConnected = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.inflateHitTarget = true,
    this.matchParentConstraints = false,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? semanticLabel;
  final M3EIconButtonVariant variant;
  final M3EIconButtonSize size;
  final M3EIconButtonShapeVariant shape;
  final M3EIconButtonWidth width;
  final bool? isSelected;
  final Widget? selectedIcon;
  final bool? enableFeedback;
  final Object? badgeValue;
  final Size? visualSize;
  final M3EIconButtonDecoration? decoration;
  final bool isGroupConnected;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final bool inflateHitTarget;
  final bool matchParentConstraints;

  @override
  Widget build(BuildContext context) {
    return M3EIconButton(
      icon: icon,
      onPressed: onPressed,
      tooltip: tooltip,
      semanticLabel: semanticLabel,
      variant: variant,
      size: size,
      shape: shape,
      width: width,
      isSelected: isSelected,
      selectedIcon: selectedIcon,
      enableFeedback: enableFeedback,
      badgeValue: badgeValue,
      visualSize: visualSize,
      decoration: decoration,
      isGroupConnected: isGroupConnected,
      isFirstInGroup: isFirstInGroup,
      isLastInGroup: isLastInGroup,
      inflateHitTarget: inflateHitTarget,
      matchParentConstraints: matchParentConstraints,
    );
  }
}

class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.type = M3EChipType.assist,
    this.leading,
    this.avatar,
    this.trailing,
    this.selected = false,
    this.elevated = false,
    this.onPressed,
    this.onDeleted,
  });

  final String label;
  final M3EChipType type;
  final Widget? leading;
  final Widget? avatar;
  final Widget? trailing;
  final bool selected;
  final bool elevated;
  final VoidCallback? onPressed;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    return M3EChip(
      label: label,
      type: type,
      leading: leading,
      avatar: avatar,
      trailing: trailing,
      selected: selected,
      elevated: elevated,
      onPressed: onPressed,
      onDeleted: onDeleted,
    );
  }
}

class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final m3e = M3ETheme.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    // M3E 默认用 `onPrimary` 画选中圆点；浅色主题下部分强调色的
    // `onPrimary` 是近黑色，白天看起来像一个黑点。这里只在浅色主题下
    // 把启用态的圆点固定为白色，轨道、动效和禁用态仍沿用 M3E。
    return M3ETheme(
      data: light ? m3e.copyWith(switchTheme: const _LightSwitchTheme()) : m3e,
      child: M3ESwitch(value: value, onChanged: onChanged),
    );
  }
}

class _LightSwitchTheme extends M3ESwitchTheme {
  const _LightSwitchTheme() : super();

  @override
  Color thumbColor(
    M3EColorScheme scheme, {
    required bool enabled,
    required bool value,
    bool hovered = false,
    bool focused = false,
    bool pressed = false,
  }) {
    if (enabled && value) return Colors.white;
    return super.thumbColor(
      scheme,
      enabled: enabled,
      value: value,
      hovered: hovered,
      focused: focused,
      pressed: pressed,
    );
  }
}

class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    super.key,
    required this.value,
    this.onChanged,
    this.tristate = false,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final bool tristate;

  @override
  Widget build(BuildContext context) {
    return M3ECheckbox(value: value, onChanged: onChanged, tristate: tristate);
  }
}

class AppProgressIndicator extends StatelessWidget {
  const AppProgressIndicator.circular({
    super.key,
    this.value,
    this.color,
    this.trackColor,
    this.strokeWidth = 4,
    this.size = 24,
    this.showTrack = true,
  }) : _linear = false;

  const AppProgressIndicator.linear({
    super.key,
    this.value,
    this.color,
    this.trackColor,
    this.strokeWidth = 4,
    this.size,
    this.showTrack = true,
  }) : _linear = true;

  final bool _linear;
  final double? value;
  final Color? color;
  final Color? trackColor;
  final double strokeWidth;
  final double? size;
  final bool showTrack;

  @override
  Widget build(BuildContext context) {
    if (_linear) {
      return M3EProgressIndicator.linear(
        value: value,
        color: color,
        trackColor: trackColor,
        strokeWidth: strokeWidth,
      );
    }
    return M3EProgressIndicator.circular(
      value: value,
      color: color,
      trackColor: trackColor,
      strokeWidth: strokeWidth,
      size: size ?? 24,
      showTrack: showTrack,
    );
  }
}

class AppDivider extends StatelessWidget {
  const AppDivider({
    super.key,
    this.axis = M3EDividerAxis.horizontal,
    this.thickness,
    this.color,
    this.indent,
    this.endIndent,
  });

  final M3EDividerAxis axis;
  final double? thickness;
  final Color? color;
  final double? indent;
  final double? endIndent;

  @override
  Widget build(BuildContext context) {
    return M3EDivider(
      axis: axis,
      thickness: thickness,
      color: color,
      indent: indent,
      endIndent: endIndent,
    );
  }
}

class AppListItem extends StatelessWidget {
  const AppListItem({
    super.key,
    required this.headline,
    this.supportingText,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.showDivider = false,
    this.enabled = true,
  });

  final String headline;
  final String? supportingText;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool showDivider;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return M3EListItem(
      headline: headline,
      supportingText: supportingText,
      leading: leading,
      trailing: trailing,
      onTap: enabled ? onTap : null,
      selected: selected,
      showDivider: showDivider,
    );
  }
}

class AppTab {
  const AppTab({required this.label, this.icon});

  final String label;
  final Widget? icon;
}

class AppTabs extends StatelessWidget {
  const AppTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
    this.scrollable = false,
    this.alignment = M3ETabsAlignment.fill,
  });

  final List<AppTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final bool scrollable;
  final M3ETabsAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return M3ETabs(
      tabs: [for (final t in tabs) M3ETab(label: t.label)],
      selectedIndex: selectedIndex,
      onTabSelected: onTabSelected,
      scrollable: scrollable,
      alignment: alignment,
    );
  }
}

class AppDropdownMenu<T> extends StatelessWidget {
  const AppDropdownMenu({
    super.key,
    required this.items,
    this.singleSelect = false,
    this.searchEnabled = false,
    this.showChipAnimation = true,
    this.maxSelections = 0,
    this.onSelectionChanged,
    this.onSearchChanged,
    this.controller,
    this.enabled = true,
    this.containerRadius = 28,
    this.fieldStyle = const M3EDropdownFieldStyle(),
    this.closeOnBackButton = false,
  });

  final List<M3EDropdownItem<T>> items;
  final bool singleSelect;
  final bool searchEnabled;
  final bool showChipAnimation;
  final int maxSelections;
  final ValueChanged<List<M3EDropdownItem<T>>>? onSelectionChanged;
  final ValueChanged<String>? onSearchChanged;
  final M3EDropdownController<T>? controller;
  final bool enabled;
  final double containerRadius;
  final M3EDropdownFieldStyle fieldStyle;
  final bool closeOnBackButton;

  @override
  Widget build(BuildContext context) {
    return M3EDropdownMenu<T>(
      items: items,
      singleSelect: singleSelect,
      searchEnabled: searchEnabled,
      showChipAnimation: showChipAnimation,
      maxSelections: maxSelections,
      onSelectionChanged: onSelectionChanged,
      onSearchChanged: onSearchChanged,
      controller: controller,
      enabled: enabled,
      containerRadius: containerRadius,
      fieldStyle: fieldStyle,
      closeOnBackButton: closeOnBackButton,
    );
  }
}

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.titleText,
    this.title,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.toolbarHeight,
  });

  final String? titleText;
  final Widget? title;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final double? toolbarHeight;

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight ?? AppTopBarSpec.height);

  @override
  Widget build(BuildContext context) {
    final effectiveTitle =
        title ?? (titleText == null ? null : AppTopBarTitle(titleText!));
    return M3EAppBar.top(
      title: effectiveTitle,
      actions: actions,
      automaticallyImplyLeading: automaticallyImplyLeading,
      toolbarHeight: toolbarHeight ?? AppTopBarSpec.height,
    );
  }
}

/// 顶栏的统一尺寸。
///
/// 与 M3EAppBar 的小号顶栏一致：内容区 64dp、标题 22sp/500、图标 24dp。
/// 首页左上角的站点切换标题是特例，保持它自己的大标题与副标题布局。
abstract final class AppTopBarSpec {
  static const double height = 64;
  static const double iconSize = 24;
  static const double titleSize = 22;

  static TextStyle titleStyle(ThemeData theme) {
    return (theme.textTheme.titleLarge ?? const TextStyle()).copyWith(
      fontSize: titleSize,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
    );
  }
}

class AppTopBarTitle extends StatelessWidget {
  const AppTopBarTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTopBarSpec.titleStyle(Theme.of(context)),
    );
  }
}

class AppTopBarIcon extends StatelessWidget {
  const AppTopBarIcon({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      variant: M3EIconButtonVariant.standard,
      onPressed: onPressed,
      icon: Icon(icon, size: AppTopBarSpec.iconSize),
      tooltip: tooltip,
    );
  }
}

class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    required this.child,
    this.count,
    this.maxCount = 99,
    this.label,
  });

  final Widget child;
  final Object? count;
  final int maxCount;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final Object? rawCount = count;
    final int? countValue = rawCount is int
        ? rawCount
        : rawCount == null
        ? null
        : int.tryParse(rawCount.toString());
    return M3EBadge(
      count: countValue,
      maxCount: maxCount,
      label: label,
      child: child,
    );
  }
}

class AppFab extends StatelessWidget {
  const AppFab({
    super.key,
    required this.onPressed,
    required this.icon,
    this.tooltip,
    this.color = M3EFabColor.primaryFilled,
    this.size = M3EFabSize.regular,
    this.elevation = 2,
  });

  final VoidCallback? onPressed;
  final Widget icon;
  final String? tooltip;
  final M3EFabColor color;
  final M3EFabSize size;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    return M3EFab(
      onPressed: onPressed,
      icon: icon,
      tooltip: tooltip,
      color: color,
      size: size,
      elevation: elevation,
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.onPressed,
    this.color,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final VoidCallback? onPressed;
  final Color? color;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return M3ECard(
      padding: padding,
      borderRadius: borderRadius,
      onPressed: onPressed,
      color: color,
      clipBehavior: clipBehavior,
      child: child,
    );
  }
}

class AppExtendedFab extends StatelessWidget {
  const AppExtendedFab({
    super.key,
    required this.label,
    required this.onPressed,
    required this.icon,
    this.size = M3EExtendedFabSize.small,
    this.color = M3EFabColor.primary,
    this.elevation = 4,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget icon;
  final M3EExtendedFabSize size;
  final M3EFabColor color;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    return M3EExtendedFab(
      label: label,
      onPressed: onPressed,
      icon: icon,
      size: size,
      color: color,
      elevation: elevation,
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.placeholder,
    this.leading,
    this.trailing,
    this.obscureText = false,
    this.showPasswordToggle = false,
    this.onSubmitted,
    this.onChanged,
    this.onTapOutside,
    this.keyboardType,
    this.textInputAction,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.errorText,
    this.showCounter = true,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? placeholder;
  final Widget? leading;
  final Widget? trailing;
  final bool obscureText;
  final bool showPasswordToggle;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TapRegionCallback? onTapOutside;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int? maxLength;
  final int maxLines;
  final int? minLines;
  final String? errorText;
  final bool showCounter;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return M3ETextField(
      controller: controller,
      focusNode: focusNode,
      label: label,
      placeholder: placeholder,
      leading: leading,
      trailing: trailing,
      obscureText: obscureText,
      showPasswordToggle: showPasswordToggle,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      onTapOutside: onTapOutside,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLength: maxLength,
      maxLines: maxLines,
      minLines: minLines,
      errorText: errorText,
      showCounter: showCounter,
      enabled: enabled,
      readOnly: readOnly,
      autofocus: autofocus,
      textAlign: textAlign,
    );
  }
}

class AppNavDestination {
  const AppNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<AppNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return M3ENavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      labelBehavior: M3ENavBarLabelBehavior.alwaysShow,
      destinations: [
        for (final d in destinations)
          M3ENavigationBarDestination(
            icon: Icon(d.icon),
            selectedIcon: Icon(d.selectedIcon),
            label: d.label,
          ),
      ],
    );
  }
}

class AppNavigationRail extends StatelessWidget {
  const AppNavigationRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.extended = false,
  });

  final List<AppNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    return M3ENavigationRail(
      type: extended
          ? M3ENavigationRailType.alwaysExpand
          : M3ENavigationRailType.alwaysCollapse,
      alignment: M3ENavigationRailAlignment.center,
      labelBehavior: extended
          ? M3ENavigationRailLabelBehavior.alwaysShow
          : M3ENavigationRailLabelBehavior.onlySelected,
      showDivider: false,
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      sections: [
        M3ENavigationRailSection(
          destinations: [
            for (final d in destinations)
              M3ENavigationRailDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: d.label,
              ),
          ],
        ),
      ],
    );
  }
}

class AppRefreshIndicator extends StatelessWidget {
  const AppRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 用 Material 的标准刷新指示器，而不是 M3E 的液态玻璃样式：
    // 后者在部分 Android 设备上会渲染出带暗色模糊阴影的齿轮状圆斑。
    // 这里显式 elevation=0 并给实心背景，保证下拉时只出现干净的小圆环。
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: scheme.primary,
      backgroundColor: scheme.surfaceContainerHigh,
      elevation: 0,
      strokeWidth: 2.4,
      displacement: 32,
      edgeOffset: 4,
      child: child,
    );
  }
}
