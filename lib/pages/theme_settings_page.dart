import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../design/app_controls.dart';

import 'package:material_3_expressive/material_3_expressive.dart';

import '../app_scope.dart';
import '../data/settings_store.dart';
import '../data/system_channel.dart';
import '../theme.dart';
import '../utils/motion.dart';
import 'trending_board_page.dart';

/// 主题与色彩。
///
/// ## 分组原则：带预览的那组必须是「颜色」
///
/// 白天/夜间只有**三个互斥取值**，用户不需要看预览就知道「深色 = 黑的」；
/// 挤成三张手机预览卡占掉的半屏空间，反而让真正需要预览的东西
/// ——**六种主题色**——只能排成一排小圆点，看不出「选中这个色以后
/// App 长什么样」。
///
/// 所以这里反过来：
/// * **主题色**用一排缩微界面卡片（每张用它自己的 accent 实拍一遍
///   首页长什么样），点哪张整机就变成哪张；
/// * **外观模式**收进一个下拉框，选中项旁边带当前模式的小图标。
///
/// 每一项都**立即生效并落盘**，没有「确定」按钮——调外观是试错过程，
/// 多一步确认只会让用户不敢点。
class ThemeSettingsPage extends StatefulWidget {
  const ThemeSettingsPage({super.key, this.embedded = false});

  /// 只渲染内容、不带 `Scaffold`/`AppBar`。
  ///
  /// 双栏设置页（[SettingsSplitView]）的右栏需要「纯内容」：它自己已经有
  /// 页头和导航栏，再嵌一层 AppBar 会在同一屏出现两个标题和一个返回箭头。
  final bool embedded;

  @override
  State<ThemeSettingsPage> createState() => _ThemeSettingsPageState();
}

class _ThemeSettingsPageState extends State<ThemeSettingsPage> {
  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).settings;
    final theme = Theme.of(context);

    final content = ValueListenableBuilder<AppSettings>(
      valueListenable: store,
      builder: (context, settings, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _sectionLabel(theme, '主题色'),
            const SizedBox(height: 12),
            _buildAccentCards(store, settings),

            const SizedBox(height: 20),
            _sectionLabel(theme, '外观模式'),
            const SizedBox(height: 10),
            _buildModeDropdown(store, settings),

            const SizedBox(height: 20),
            AppDivider(color: theme.dividerColor),
            const SizedBox(height: 4),

            _switchTile(
              store,
              settings,
              icon: M3EIcons.palette_rounded,
              title: '动态色彩',
              subtitle: SystemChannel.supportsDynamicColor
                  ? '使用系统壁纸强调色（Android 12+）'
                  : '当前系统版本不支持（需 Android 12 以上）',
              value: settings.useDynamicColor,
              enabled: SystemChannel.supportsDynamicColor,
              onChanged: (value) => settings.copyWith(useDynamicColor: value),
            ),
            _switchTile(
              store,
              settings,
              icon: M3EIcons.contrast_rounded,
              title: 'AMOLED 纯黑背景',
              subtitle: '深色模式使用纯黑背景，省电但不等于系统高对比度模式',
              value: settings.highContrastDark,
              onChanged: (value) => settings.copyWith(highContrastDark: value),
            ),
            _switchTile(
              store,
              settings,
              icon: M3EIcons.auto_awesome_rounded,
              title: '条目详情页使用动态主题',
              subtitle: '根据封面生成强调色，标题与按钮跟随番剧配色',
              value: settings.detailDynamicTheme,
              onChanged: (value) =>
                  settings.copyWith(detailDynamicTheme: value),
            ),
            _switchTile(
              store,
              settings,
              icon: M3EIcons.gradient_rounded,
              title: '条目详情页动态渐变背景',
              subtitle: '根据封面生成动态渐变背景。开启后可能导致设备发热和耗电增加',
              value: settings.detailDynamicGradient,
              onChanged: (value) =>
                  settings.copyWith(detailDynamicGradient: value),
            ),
          ],
        );
      },
    );

    if (widget.embedded) return content;
    return Scaffold(
      appBar: const SecondaryAppBar(title: '主题与色彩', showHome: false),
      body: content,
    );
  }

  Widget _sectionLabel(ThemeData theme, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.primary,
      ),
    );
  }

  // ---- 外观模式：下拉框 ----

  /// 当前模式下预览卡该按明还是暗来画。
  bool _previewDark(AppSettings settings) {
    return switch (settings.themeMode) {
      AppThemeMode.light => false,
      AppThemeMode.dark => true,
      // 「跟随系统」在没法探测系统明暗之前的保守取值：画深的。
      // 与建主题时的默认一致，不会出现「预览是白的、实际是黑的」。
      AppThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
  }

  Widget _buildModeDropdown(SettingsStore store, AppSettings settings) {
    return AppDropdownMenu<AppThemeMode>(
      // 用 key 强制重建：AppDropdownMenu 自己缓存选中项，store 更新后
      // 不重建可能显示旧的标签。
      key: ValueKey(settings.themeMode),
      singleSelect: true,
      items: [
        for (final mode in AppThemeMode.values)
          M3EDropdownItem(
            label: mode.label,
            value: mode,
            selected: mode == settings.themeMode,
          ),
      ],
      fieldStyle: M3EDropdownFieldStyle(
        hintText: '浅色 / 深色 / 跟随系统',
        prefixIcon: Icon(_modeIcon(settings.themeMode), size: 20),
      ),
      onSelectionChanged: (items) {
        if (items.isEmpty) return;
        final mode = items.first.value;
        unawaited(store.update(settings.copyWith(themeMode: mode)));
      },
    );
  }

  static IconData _modeIcon(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => M3EIcons.light_mode_rounded,
    AppThemeMode.dark => M3EIcons.dark_mode_rounded,
    AppThemeMode.system => M3EIcons.brightness_auto_rounded,
  };

  // ---- 主题色：一排缩微界面预览卡 ----

  Widget _buildAccentCards(SettingsStore store, AppSettings settings) {
    final dark = _previewDark(settings);

    return SizedBox(
      height: 148,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: AccentPreset.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final preset = AccentPreset.values[index];
          return _AccentPreviewCard(
            preset: preset,
            dark: dark,
            selected: preset == settings.accent,
            onTap: () =>
                unawaited(store.update(settings.copyWith(accent: preset))),
          );
        },
      ),
    );
  }

  // ---- 开关行 ----

  Widget _switchTile(
    SettingsStore store,
    AppSettings settings, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required AppSettings Function(bool) onChanged,
    bool enabled = true,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 21,
            color: enabled
                ? theme.colorScheme.onSurfaceVariant
                : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    color: enabled ? null : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: enabled ? 1 : 0.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppSwitch(
            value: value,
            // 设备不支持时禁用而不是隐藏：隐藏会让用户以为「这个 App 没这功能」，
            // 禁用 + 说明原因才是诚实的做法。
            onChanged: enabled
                ? (next) => unawaited(store.update(onChanged(next)))
                : null,
          ),
        ],
      ),
    );
  }
}

/// 一张主题色预览卡：用它自己的强调色「实拍」一遍首页缩微图。
///
/// 这是「有预览效果的主题切换」——用户点的不是一个色点，
/// 而是「点下去以后 App 会长成的样子」。
class _AccentPreviewCard extends StatelessWidget {
  const _AccentPreviewCard({
    required this.preset,
    required this.dark,
    required this.selected,
    required this.onTap,
  });

  final AccentPreset preset;

  /// 当前外观模式是不是深色（决定预览图画明还是画暗）。
  final bool dark;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = dark ? preset.dark : preset.light;

    return Semantics(
      button: true,
      selected: selected,
      label: preset.label,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 88,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppMotion.short,
                curve: AppMotion.enter,
                height: 116,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                    width: selected ? 2.4 : 1,
                  ),
                ),
                padding: const EdgeInsets.all(6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: CustomPaint(
                    painter: _SchemePreviewPainter(accent: accent, dark: dark),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(
                      M3EIcons.check_circle_rounded,
                      size: 13,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    preset.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SchemePreviewPainter extends CustomPainter {
  _SchemePreviewPainter({required this.accent, required this.dark});

  final Color accent;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    final bg = dark ? const Color(0xFF111318) : const Color(0xFFF7F5F3);
    final cardBg = dark ? const Color(0xFF1D2027) : Colors.white;
    final textBg = dark ? const Color(0xFF2C313A) : const Color(0xFFE6E2DE);

    canvas.drawRect(rect, Paint()..color = bg);

    // 顶部大色块（模拟封面/横幅）。
    final headerRect = Rect.fromLTWH(
      size.width * 0.09,
      size.height * 0.07,
      size.width * 0.82,
      size.height * 0.30,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(headerRect, const Radius.circular(7)),
      Paint()..color = accent,
    );

    // 三行文字条。
    for (var i = 0; i < 3; i++) {
      final widthFactor = [0.66, 0.5, 0.4][i];
      final top = size.height * (0.45 + 0.09 * i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * 0.13,
            top,
            size.width * widthFactor,
            size.height * 0.045,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = textBg,
      );
    }

    // 底部导航条 + 一个强调色胶囊。
    final navRect = Rect.fromLTWH(
      size.width * 0.09,
      size.height * 0.80,
      size.width * 0.82,
      size.height * 0.13,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(navRect, const Radius.circular(7)),
      Paint()..color = cardBg,
    );
    canvas.drawCircle(
      Offset(size.width * 0.22, navRect.center.dy),
      size.height * 0.028,
      Paint()..color = accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.32,
          navRect.center.dy - size.height * 0.028,
          size.width * 0.42,
          size.height * 0.056,
        ),
        const Radius.circular(14),
      ),
      Paint()..color = accent.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_SchemePreviewPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.dark != dark;
}
