import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 应用统一的搜索输入框：紧凑、圆角、无下划线。
///
/// M3ETextField 的默认 filled 样式是表单用的 56dp 高、带底部指示线的
/// 大输入框，直接用在搜索栏里会显得笨重。这里用局部 M3ETheme 把它收成
/// 44dp 的圆角搜索框，同时保留 M3E 的焦点/输入动效。
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    this.controller,
    required this.placeholder,
    this.leadingIcon,
    this.trailing,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.search,
  });

  final TextEditingController? controller;
  final String placeholder;
  final IconData? leadingIcon;
  final Widget? trailing;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m3e = M3ETheme.of(context);
    final fieldTheme = m3e.textFieldTheme.copyWith(
      containerHeight: 44,
      verticalPadding: 0,
      horizontalPadding: 12,
      iconEdgePadding: 10,
      iconSize: 20,
      iconTextGap: 10,
      density: 0,
      filledShape: BorderRadius.circular(12),
      activeIndicatorWidth: 0,
      focusActiveIndicatorWidth: 0,
      inputTextStyle: theme.textTheme.bodyMedium?.copyWith(
        fontSize: 14,
        color: theme.colorScheme.onSurface,
        height: 1.2,
      ),
      colors: M3ETextFieldColorTheme(
        containerColor: WidgetStatePropertyAll(
          theme.colorScheme.surfaceContainerHigh,
        ),
        inputTextColor: WidgetStatePropertyAll(theme.colorScheme.onSurface),
        affixColor: WidgetStatePropertyAll(theme.colorScheme.onSurfaceVariant),
        caretColor: WidgetStatePropertyAll(theme.colorScheme.primary),
        activeIndicatorColor: const WidgetStatePropertyAll(Colors.transparent),
        focusRingColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    );

    return M3ETheme(
      data: m3e.copyWith(textFieldTheme: fieldTheme),
      child: M3ETextField(
        controller: controller,
        textInputAction: textInputAction,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        placeholder: placeholder,
        leading: leadingIcon == null ? null : Icon(leadingIcon, size: 20),
        trailing: trailing,
        showCounter: false,
        density: 0,
      ),
    );
  }
}
