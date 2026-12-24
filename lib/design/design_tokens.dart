import 'package:material_ui/material_ui.dart';

/// 几何 token。
///
/// 应用只保留 Material Design 3 一套设计语言：色调面板、小圆角、
/// 贴边导航、无水波纹之外的自定义按压缩放。
@immutable
class AppDesignTokens {
  const AppDesignTokens({
    required this.cardRadius,
    required this.groupRadius,
    required this.controlRadius,
    required this.chipRadius,
    required this.coverSmallRadius,
    required this.coverLargeRadius,
    required this.dialogRadius,
    required this.sheetRadius,
    required this.menuRadius,
    required this.miniPlayerRadius,
    required this.barRadius,
    required this.pageHorizontalPadding,
    required this.sectionSpacing,
    required this.grid,
  });

  /// 普通卡片（列表项、统计块）。
  final double cardRadius;

  /// 分组容器（设置页的一整块、详情页的信息卡）。
  final double groupRadius;

  /// 控件（输入框、按钮底座）。
  final double controlRadius;

  /// 标签/筛选 chip。
  final double chipRadius;

  final double coverSmallRadius;
  final double coverLargeRadius;
  final double dialogRadius;
  final double sheetRadius;
  final double menuRadius;
  final double miniPlayerRadius;

  /// 顶栏/底栏/侧栏容器的圆角。MD3 贴边（0）。
  final double barRadius;

  final double pageHorizontalPadding;
  final double sectionSpacing;

  /// 网格密度规格。
  final GridSpec grid;

  BorderRadius get cardBorder => BorderRadius.circular(cardRadius);
  BorderRadius get groupBorder => BorderRadius.circular(groupRadius);
  BorderRadius get coverSmallBorder => BorderRadius.circular(coverSmallRadius);
  BorderRadius get coverLargeBorder => BorderRadius.circular(coverLargeRadius);
  BorderRadius get sheetBorder =>
      BorderRadius.vertical(top: Radius.circular(sheetRadius));
}

/// 网格密度规格。
@immutable
class GridSpec {
  const GridSpec({
    required this.pageHorizontalPadding,
    required this.contentPadding,
    required this.spacing,
    required this.minCellSize,
    required this.twoColumnPhone,
  });

  /// 页面左右外边距。
  final double pageHorizontalPadding;

  /// 网格自身的左右内边距。
  final double contentPadding;

  /// 卡片间距（横竖相同）。
  final double spacing;

  /// 自适应网格的最小单元宽度。
  final double minCellSize;

  /// 手机上是否强制两列（保留字段以兼容历史调用）。
  final bool twoColumnPhone;
}

/// MD3 几何：小圆角、贴边栏、无描边、三列密度。
const AppDesignTokens materialTokens = AppDesignTokens(
  cardRadius: 16,
  groupRadius: 24,
  controlRadius: 16,
  chipRadius: 12,
  coverSmallRadius: 10,
  coverLargeRadius: 16,
  dialogRadius: 28,
  sheetRadius: 28,
  menuRadius: 16,
  miniPlayerRadius: 24,
  barRadius: 0,
  pageHorizontalPadding: 16,
  sectionSpacing: 20,
  grid: GridSpec(
    pageHorizontalPadding: 16,
    contentPadding: 8,
    spacing: 10,
    minCellSize: 120,
    twoColumnPhone: false,
  ),
);

/// 平板布局断点。
///
/// 与 Material 3 window size class 的 expanded 档对齐（840dp），
/// 这样网格、双栏、侧栏不会在 720–839dp 之间出现半平板状态。
const double kTabletBreakpoint = 840;

bool isTabletLayout(double windowWidth) => windowWidth >= kTabletBreakpoint;

/// 横向卡片（继续观看、横向榜单）的固定宽度。
double shelfCardWidth(double windowWidth) =>
    isTabletLayout(windowWidth) ? 150 : 118;

/// 横向列表的左右内边距与卡片间距。
const double kShelfContentPadding = 8;
const double kShelfCardSpacing = 12;

/// 把设计 token 传遍整棵树。
class AppDesign extends InheritedWidget {
  const AppDesign({super.key, required this.tokens, required super.child});

  final AppDesignTokens tokens;

  static AppDesignTokens of(BuildContext context) {
    final design = context.dependOnInheritedWidgetOfExactType<AppDesign>();
    return design?.tokens ?? materialTokens;
  }

  static AppDesignTokens read(BuildContext context) {
    final design = context.getInheritedWidgetOfExactType<AppDesign>();
    return design?.tokens ?? materialTokens;
  }

  @override
  bool updateShouldNotify(AppDesign oldWidget) => oldWidget.tokens != tokens;
}

extension AppDesignContext on BuildContext {
  AppDesignTokens get design => AppDesign.of(this);
}
