import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// 为整棵应用树注入 Material 3 Expressive 主题。
///
/// 全应用（MD3 与液态玻璃两种风格）的交互控件都使用 M3E 组件与图标；
/// 这里从当前 Material ThemeData 派生 M3EThemeData，保留项目既有配色，
/// 同时让 M3E 组件获得 expressive 的排版、形状、弹簧动效与状态层。
class Md3NavigationScope extends StatelessWidget {
  const Md3NavigationScope({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = M3EThemeData.fromMaterial(Theme.of(context));
    final itemTheme = base.listTheme.item;
    // 本项目用 AppSurface(group) 统一绘制分组卡片；分组内的列表行应当是
    // 平铺行（standard，无独立底色），否则每行都会自带分段圆角与阴影，
    // 出现行与行之间「圆角夹杂阴影」的破碎观感。
    final data = base.copyWith(
      listTheme: base.listTheme.copyWith(
        item: itemTheme.copyWith(
          style: M3EListStyle.standard,
          containerColor: Colors.transparent,
        ),
      ),
    );
    return M3ETheme(data: data, child: child);
  }
}
