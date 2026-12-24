import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'design/design_tokens.dart';

/// 主题色预设。
///
/// 取值与网页端 `utils/themeColors.js` 一一对应（同一个 key、同一组色值），
/// 这样两端切到「青碧」时是同一个颜色。
///
/// **浅色与深色各一套**：浅色模式下的强调色要压暗
/// （`#c45d2b`），否则 `#e0804e` 在白底上对比度不足，按钮文字看不清；
/// 深色模式下要提亮，否则在深背景上发闷。
enum AccentPreset {
  ember('ember', '赤陶', light: Color(0xFFC45D2B), dark: Color(0xFFE0804E)),
  ocean('ocean', '青碧', light: Color(0xFF1E7B6B), dark: Color(0xFF4EC9B5)),
  indigo('indigo', '靛蓝', light: Color(0xFF4F5BD5), dark: Color(0xFF7C86F0)),
  rose('rose', '樱花', light: Color(0xFFD94F70), dark: Color(0xFFF07A97)),
  violet('violet', '暮紫', light: Color(0xFF7C5CD6), dark: Color(0xFFA78BFA)),
  sky('sky', '海蓝', light: Color(0xFF0E86C8), dark: Color(0xFF5CB8EF));

  const AccentPreset(
    this.key,
    this.label, {
    required this.light,
    required this.dark,
  });

  /// 与网页端一致的稳定 key，用于持久化。
  final String key;
  final String label;

  /// 浅色模式下的强调色（网页端 `light.accent`）。
  final Color light;

  /// 深色模式下的强调色（网页端 `dark.accent`）。
  final Color dark;

  Color colorFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static AccentPreset fromKey(String? key) {
    for (final preset in AccentPreset.values) {
      if (preset.key == key) return preset;
    }
    return AccentPreset.ember;
  }
}

/// 主题模式：浅色 / 深色 / 跟随系统。
enum AppThemeMode {
  light('light', '浅色', ThemeMode.light),
  dark('dark', '深色', ThemeMode.dark),
  system('system', '自动', ThemeMode.system);

  const AppThemeMode(this.id, this.label, this.mode);

  final String id;
  final String label;
  final ThemeMode mode;

  static AppThemeMode fromId(String? id) {
    for (final value in AppThemeMode.values) {
      if (value.id == id) return value;
    }
    return AppThemeMode.system;
  }
}

/// 构建整套 Material Design 3 主题。
///
/// 配色走 `ColorScheme.fromSeed` 生成 M3 色调板，surface 一族显式覆盖成
/// 中性灰，避免纯 seed 输出带明显色相、污染海报颜色。
ThemeData buildTheme({
  required Brightness brightness,
  required AccentPreset accent,
  Color? dynamicSeed,
  bool highContrastDark = false,
}) {
  final isDark = brightness == Brightness.dark;
  final accentColor = dynamicSeed ?? accent.colorFor(brightness);

  final scheme = _materialScheme(
    brightness: brightness,
    accentColor: accentColor,
    highContrastDark: highContrastDark,
  );

  const tokens = materialTokens;
  final controlRadius = tokens.controlRadius;
  final chipRadius = tokens.chipRadius;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    hoverColor: scheme.onSurface.withValues(alpha: 0.04),
    splashColor: scheme.onSurface.withValues(alpha: 0.06),
    highlightColor: scheme.onSurface.withValues(alpha: 0.06),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
      scrolledUnderElevation: 0,
      // 透明 AppBar 的默认亮度估算会把背景当作纯黑，浅色主题下生成
      // 白色状态栏图标，铺在浅色页面上几乎看不见。显式跟随主题亮度。
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarContrastEnforced: false,
      ),
      // surfaceTint 会在滚动时把顶栏染成主题色，和「透明顶栏 + 页面自绘」冲突。
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
    ),
    listTileTheme: ListTileThemeData(
      // 设置页的行高：单行 56 / 双行 72。
      minVerticalPadding: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      iconColor: scheme.onSurface,
      textColor: scheme.onSurface,
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 3,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.5),
      thickness: 1,
      space: 1,
    ),
    // 使用平台默认转场：Android 预测性返回、iOS/macOS 边缘返回手势、
    // 桌面淡入/缩放。不要在所有平台强制同一套滑动转场。
    pageTransitionsTheme: const PageTransitionsTheme(),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: isDark
          ? const Color(0xFF232A36)
          : const Color(0xFF2C3038),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      // 指示器 64×32dp 胶囊。
      indicatorColor: scheme.secondaryContainer.withValues(alpha: 0.72),
      indicatorShape: const StadiumBorder(),
      elevation: 0,
      height: 80,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 24,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surface,
      // Rail 指示器是 56×32dp 胶囊。
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      elevation: 0,
      selectedIconTheme: IconThemeData(
        size: 24,
        color: scheme.onPrimaryContainer,
      ),
      unselectedIconTheme: IconThemeData(
        size: 24,
        color: scheme.onSurfaceVariant,
      ),
      selectedLabelTextStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: scheme.onPrimaryContainer,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: scheme.onSurfaceVariant,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.dialogRadius),
      ),
      elevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainer,
      modalBackgroundColor: scheme.surfaceContainer,
      // MD3 面板的顶部圆角是 28dp。
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(tokens.sheetRadius),
        ),
      ),
      dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
      dragHandleSize: const Size(32, 4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(controlRadius),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(controlRadius),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(controlRadius),
        borderSide: BorderSide(color: scheme.primary, width: 1),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(chipRadius),
      ),
      labelStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      showCheckmark: false,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        final disabled = states.contains(WidgetState.disabled);
        if (disabled) {
          return selected
              ? scheme.surface
              : scheme.onSurface.withValues(alpha: 0.38);
        }
        return selected ? scheme.onPrimary : scheme.outline;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        final disabled = states.contains(WidgetState.disabled);
        if (disabled) {
          return selected
              ? scheme.onSurface.withValues(alpha: 0.12)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.12);
        }
        return selected ? scheme.primary : scheme.surfaceContainerHighest;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? Colors.transparent
            : scheme.outline;
      }),
    ),
  );
}

ColorScheme _materialScheme({
  required Brightness brightness,
  required Color accentColor,
  required bool highContrastDark,
}) {
  final base = ColorScheme.fromSeed(
    seedColor: accentColor,
    brightness: brightness,
  );
  return brightness == Brightness.dark
      ? _darkScheme(base, accentColor, highContrastDark)
      : _lightScheme(base, accentColor);
}

/// 深色配色。
///
/// 三个自由度：
/// * [highContrastDark] → 纯黑背景（AMOLED 省电、高对比）；
/// * 强调色 → 用户选的预设色，不用 seed 生成的（seed 会把色相拉偏）；
/// * surface 一族 → 中性深灰蓝，而不是带粉/绿的 seed 输出。
ColorScheme _darkScheme(
  ColorScheme base,
  Color accentColor,
  bool highContrastDark,
) {
  const surface = Color(0xFF101317);
  const surfaceHigh = Color(0xFF181C22);

  return base.copyWith(
    primary: accentColor,
    onPrimary: _onColor(accentColor),
    primaryContainer: Color.lerp(surfaceHigh, accentColor, 0.30)!,
    onPrimaryContainer: Color.lerp(Colors.white, accentColor, 0.75)!,
    secondaryContainer: Color.lerp(surfaceHigh, accentColor, 0.26)!,
    onSecondaryContainer: Color.lerp(Colors.white, accentColor, 0.70)!,
    surface: highContrastDark ? Colors.black : surface,
    onSurface: const Color(0xFFE7EAF0),
    onSurfaceVariant: const Color(0xFF9BA3B0),
    surfaceContainerLowest: highContrastDark
        ? Colors.black
        : const Color(0xFF0B0E12),
    surfaceContainerLow: highContrastDark
        ? const Color(0xFF070707)
        : const Color(0xFF12161B),
    surfaceContainer: highContrastDark ? const Color(0xFF121212) : surfaceHigh,
    surfaceContainerHigh: highContrastDark
        ? const Color(0xFF1A1A1A)
        : const Color(0xFF1E232B),
    surfaceContainerHighest: highContrastDark
        ? const Color(0xFF202020)
        : const Color(0xFF252B35),
    outline: const Color(0xFF4A515C),
    outlineVariant: const Color(0xFF2C323B),
    error: const Color(0xFFFF6B6B),
    onError: const Color(0xFF2B0909),
    surfaceTint: Colors.transparent,
  );
}

/// 浅色配色。
///
/// **暖白底**（不是纯白）+ 高对比文字。纯白背景在手机上偏刺眼。
ColorScheme _lightScheme(ColorScheme base, Color accentColor) {
  return base.copyWith(
    primary: accentColor,
    onPrimary: _onColor(accentColor),
    // M3 的容器色来自色调板（浅色下约 P90），比「14% 强调色叠白」实得多。
    // 用透明度调出来的容器会淡到看不清图标，只剩一个若有若无的色块。
    primaryContainer: Color.lerp(Colors.white, accentColor, 0.24)!,
    onPrimaryContainer: Color.lerp(Colors.black, accentColor, 0.55)!,
    secondaryContainer: Color.lerp(Colors.white, accentColor, 0.20)!,
    onSecondaryContainer: Color.lerp(Colors.black, accentColor, 0.50)!,
    surface: const Color(0xFFF7F5F3),
    onSurface: const Color(0xFF1B1D21),
    onSurfaceVariant: const Color(0xFF5C6169),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: const Color(0xFFFDFCFB),
    surfaceContainer: Colors.white,
    surfaceContainerHigh: const Color(0xFFF2EFEC),
    surfaceContainerHighest: const Color(0xFFEAE6E2),
    outline: const Color(0xFF8C9099),
    outlineVariant: const Color(0xFFD9D4CF),
    error: const Color(0xFFC0332F),
    onError: Colors.white,
    surfaceTint: Colors.transparent,
  );
}

/// 取与背景对比度更高的前景色（白色或近黑色）。
Color _onColor(Color background) {
  final lum = background.computeLuminance();
  const dark = Color(0xFF120E0C);
  final whiteContrast = 1.05 / (lum + 0.05);
  final darkContrast = (lum + 0.05) / (dark.computeLuminance() + 0.05);
  return whiteContrast >= darkContrast ? Colors.white : dark;
}
