import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../data/settings_store.dart';
import '../data/update_controller.dart';
import '../data/update_service.dart';
import '../design/app_controls.dart';
import '../design/app_snackbar.dart';
import '../widgets/update_dialog.dart';
import 'trending_board_page.dart' show SecondaryAppBar;

/// 独立的「关于」页面（从「我的 › 帮助与关于」进入）。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: SecondaryAppBar(title: '关于', showHome: false),
      body: AboutSettingsPane(),
    );
  }
}

/// 「关于」面板：版本信息、更新检查与安装、项目链接和开源许可。
///
/// 布局参考 dsh-Go 的关于页：分组列表 + 版本行 + 检查更新行 + 自动检查
/// 开关 + 项目/许可入口 + 底部品牌说明；更新提示本身参考 novelia。
class AboutSettingsPane extends StatefulWidget {
  const AboutSettingsPane({super.key});

  @override
  State<AboutSettingsPane> createState() => _AboutSettingsPaneState();
}

class _AboutSettingsPaneState extends State<AboutSettingsPane> {
  String _versionLabel = '...';
  UpdateController? _updates;
  bool _ownsUpdates = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadVersion());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provided = AppScope.maybeOf(context)?.updates;
    if (provided != null) {
      if (_updates != provided) {
        if (_ownsUpdates) _updates?.dispose();
        _updates = provided;
        _ownsUpdates = false;
      }
    } else if (_updates == null) {
      _updates = UpdateController();
      _ownsUpdates = true;
      unawaited(_updates!.initialize());
    }
  }

  @override
  void dispose() {
    if (_ownsUpdates) _updates?.dispose();
    super.dispose();
  }

  Future<void> _loadVersion() async {
    final label = await UpdateService.currentVersionLabel();
    if (!mounted) return;
    setState(() => _versionLabel = label);
  }

  Future<void> _checkForUpdates() async {
    final controller = _updates;
    if (controller == null || controller.isChecking) return;
    if (controller.isDownloading || controller.downloadedFile != null) {
      await showUpdateDialog(context, controller);
      return;
    }
    final info = await controller.checkForUpdates();
    if (!mounted) return;
    if (info != null) {
      await showUpdateDialog(context, controller);
      return;
    }
    if (controller.checkPhase == UpdateCheckPhase.upToDate) {
      showAppSnackBar(context, message: '当前已是最新版本');
    } else if (controller.errorMessage != null) {
      showAppSnackBar(context, message: controller.errorMessage!);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showAppSnackBar(context, message: '没有可打开该链接的应用');
    }
  }

  void _showLicenses() {
    showLicensePage(
      context: context,
      applicationName: 'AniLink Player',
      applicationVersion: _versionLabel,
      applicationIcon: Padding(
        padding: const EdgeInsets.all(12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset(
            'assets/icon/app_icon.png',
            width: 56,
            height: 56,
            fit: BoxFit.cover,
          ),
        ),
      ),
      applicationLegalese:
          'AniLink Player 是面向自建 AniLinkService / NAS 媒体库的 Flutter 客户端。'
          '内容与账号权限由所连接的 AniLink 服务提供。',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = _updates;
    if (controller == null) return const SizedBox.shrink();
    final store = AppScope.maybeOf(context)?.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?store]),
      builder: (context, _) {
        final settings = store?.value ?? const AppSettings();
        return ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            _buildBrandCard(theme),
            const SizedBox(height: 22),
            _sectionLabel(theme, '版本与更新'),
            const SizedBox(height: 10),
            _AboutCard(
              children: [
                _AboutRow(
                  icon: M3EIcons.info_outline_rounded,
                  title: '当前版本',
                  value: Text(
                    _versionLabel,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                _AboutRow(
                  icon: M3EIcons.system_update_alt_rounded,
                  title: '检查应用更新',
                  subtitle: '从 GitHub 检查正式版',
                  value: _updateValue(theme, controller),
                  trailing: controller.isChecking
                      ? null
                      : Icon(
                          M3EIcons.chevron_right_rounded,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                  onTap: controller.isChecking ? null : _checkForUpdates,
                ),
                _AboutRow(
                  icon: M3EIcons.autorenew_rounded,
                  title: '自动检查更新',
                  subtitle: '启动后和回到前台时自动检查（每小时最多一次）',
                  trailing: AppSwitch(
                    value: settings.autoCheckUpdates,
                    onChanged: store == null
                        ? null
                        : (value) => unawaited(
                            store.update(
                              settings.copyWith(autoCheckUpdates: value),
                            ),
                          ),
                  ),
                ),
                if (controller.downloadedFile != null &&
                    !controller.isDownloading)
                  _AboutRow(
                    icon: M3EIcons.install_mobile_rounded,
                    title: '安装已下载的更新',
                    subtitle: controller.downloadedFile!.uri.pathSegments.last,
                    trailing: Icon(
                      M3EIcons.chevron_right_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () =>
                        unawaited(showUpdateDialog(context, controller)),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            _sectionLabel(theme, '项目与支持'),
            const SizedBox(height: 10),
            _AboutCard(
              children: [
                _AboutRow(
                  icon: M3EIcons.code_rounded,
                  title: '项目主页',
                  subtitle: UpdateConfig.repository,
                  trailing: Icon(
                    M3EIcons.open_in_new_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(
                    _openUrl('https://github.com/${UpdateConfig.repository}'),
                  ),
                ),
                _AboutRow(
                  icon: M3EIcons.bug_report_outlined,
                  title: '问题反馈',
                  subtitle: '在 GitHub 报告客户端问题',
                  trailing: Icon(
                    M3EIcons.open_in_new_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(
                    _openUrl(
                      'https://github.com/${UpdateConfig.repository}/issues',
                    ),
                  ),
                ),
                _AboutRow(
                  icon: M3EIcons.article_outlined,
                  title: '发行说明',
                  subtitle: '查看 GitHub 发行版与更新说明',
                  trailing: Icon(
                    M3EIcons.open_in_new_rounded,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(
                    _openUrl(
                      'https://github.com/${UpdateConfig.repository}/releases',
                    ),
                  ),
                ),
                _AboutRow(
                  icon: M3EIcons.description_outlined,
                  title: '开源许可',
                  subtitle: '查看使用的第三方组件许可',
                  trailing: Icon(
                    M3EIcons.chevron_right_rounded,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  onTap: _showLicenses,
                ),
              ],
            ),
            const SizedBox(height: 28),
            _buildFooter(theme),
          ],
        );
      },
    );
  }

  Widget _buildBrandCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              'assets/icon/app_icon.png',
              width: 64,
              height: 64,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AniLink Player',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '版本 $_versionLabel',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '面向自建 AniLinkService / NAS 媒体库的 Flutter 客户端。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _updateValue(ThemeData theme, UpdateController controller) {
    if (controller.isChecking) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: AppProgressIndicator.circular(strokeWidth: 2),
      );
    }
    if (controller.checkPhase == UpdateCheckPhase.failed) {
      return Text(
        '检查失败',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        ),
      );
    }
    final latest = controller.latest;
    if (latest != null) {
      final skipped = controller.isSkipped;
      return _UpdateBadge(
        label: skipped ? '已跳过 v${latest.version}' : '发现 v${latest.version}',
        muted: skipped,
      );
    }
    if (controller.checkPhase == UpdateCheckPhase.upToDate) {
      return Text(
        '已是最新',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildFooter(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Column(
      children: [
        Opacity(
          opacity: 0.55,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/icon/app_icon.png',
              width: 30,
              height: 30,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Flutter + media_kit (libmpv) · 支持弹幕、ASS 字幕与多服务器',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '内容与账号权限由所连接的 AniLink 服务提供。',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(ThemeData theme, String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _UpdateBadge extends StatelessWidget {
  const _UpdateBadge({required this.label, this.muted = false});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = muted
        ? scheme.surfaceContainerHighest
        : scheme.primaryContainer;
    final foreground = muted
        ? scheme.onSurfaceVariant
        : scheme.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!muted) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 18,
                endIndent: 18,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      child: Row(
        children: [
          Icon(icon, size: 24, color: scheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (value != null) ...[const SizedBox(width: 10), value!],
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}
