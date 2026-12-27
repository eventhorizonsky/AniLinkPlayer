import 'dart:async';

import 'package:flutter/material.dart' as legacy;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/system_channel.dart';
import '../data/update_controller.dart';
import '../design/app_controls.dart';

/// 更新提示/下载进度弹窗。
///
/// 参考 novelia 的更新流程：先展示版本说明与「不再显示此版本」，点
/// 「下载更新」后原地切换为下载进度；下载完成后可「立即安装」或稍后。
/// 下载本身由 [UpdateController] 持有，关掉弹窗不会中断。
Future<void> showUpdateDialog(
  BuildContext context,
  UpdateController controller,
) async {
  if (controller.latest == null) return;
  await M3EDialog.show<void>(
    context,
    dialog: AnimatedBuilder(
      animation: controller,
      builder: (dialogContext, _) => _UpdateDialogBody(controller: controller),
    ),
  );
}

class _UpdateDialogBody extends StatelessWidget {
  const _UpdateDialogBody({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final info = controller.latest;
    if (info == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final task = controller.taskPhase;
    final title = switch (task) {
      UpdateTaskPhase.downloading => '正在下载安装包',
      UpdateTaskPhase.ready => '下载完成',
      UpdateTaskPhase.installing => '正在安装更新',
      UpdateTaskPhase.failed => '更新未完成',
      UpdateTaskPhase.idle => '发现新版本 v${info.version}',
    };
    final asset = info.asset;
    final facts = [
      '当前版本 v${controller.currentVersion}',
      if (asset != null && asset.size > 0) '安装包 ${_formatBytes(asset.size)}',
    ].join(' · ');

    return M3EDialog(
      title: title,
      icon: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.asset(
          'assets/icon/app_icon.png',
          width: 64,
          height: 64,
          fit: BoxFit.cover,
        ),
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            facts,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (asset != null && asset.name.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              asset.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (task == UpdateTaskPhase.downloading) ...[
            const SizedBox(height: 18),
            AppProgressIndicator.linear(value: controller.progress),
            const SizedBox(height: 10),
            Text(
              controller.total > 0
                  ? '${((controller.progress ?? 0) * 100).round()}% · '
                        '${_formatBytes(controller.received)} / '
                        '${_formatBytes(controller.total)}'
                  : '正在下载 ${_formatBytes(controller.received)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (controller.sourceLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                '来源：${controller.sourceLabel}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ] else if (task == UpdateTaskPhase.ready) ...[
            const SizedBox(height: 14),
            Text(
              '安装包已校验，选择“稍后”会保留安装包。',
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            if (controller.installMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                controller.installMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ] else if (task == UpdateTaskPhase.failed) ...[
            const SizedBox(height: 14),
            Text(
              controller.errorMessage ?? '下载更新失败',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.error,
                height: 1.45,
              ),
            ),
          ] else if (task == UpdateTaskPhase.installing) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: AppProgressIndicator.circular(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text('正在调起系统安装器…', style: theme.textTheme.bodyMedium),
              ],
            ),
          ] else ...[
            const SizedBox(height: 14),
            if (SystemChannel.isIOS || asset == null) ...[
              Text(
                SystemChannel.isIOS
                    ? 'iOS 安装包未签名，请从发布页下载并自行签名安装。'
                    : '当前平台没有可下载的安装包，可在发布页手动下载。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
            ],
            _buildReleaseNotes(context, info.notes.trim()),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: AppButton.text(
                  onPressed: () {
                    unawaited(controller.skipCurrent());
                    Navigator.of(context).maybePop();
                  },
                  child: const Text('不再显示此版本'),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: _buildActions(context),
    );
  }

  Widget _buildReleaseNotes(BuildContext context, String notes) {
    if (notes.isEmpty) {
      return Text('暂无更新说明', style: Theme.of(context).textTheme.bodySmall);
    }
    final theme = Theme.of(context);
    // flutter_markdown_plus 仍依赖旧版 ThemeData；只在 Markdown 子树内
    // 建一个本地桥接主题，页面其余控件保持 material_ui。
    final typography = legacy.Typography.material2021();
    final legacyTheme = legacy.ThemeData(
      useMaterial3: true,
      brightness: theme.brightness,
      colorSchemeSeed: theme.colorScheme.primary,
      textTheme: theme.brightness == Brightness.dark
          ? typography.white
          : typography.black,
    );
    // 不调用 MarkdownStyleSheet.fromTheme：它要求桥接主题的每个
    // textTheme 字号都非空，material_ui 主题桥接后会触发断言。
    final markdownStyle = MarkdownStyleSheet(
      p: theme.textTheme.bodySmall?.copyWith(height: 1.5),
      h1: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      h2: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      h3: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      listBullet: theme.textTheme.bodySmall?.copyWith(height: 1.5),
      blockSpacing: 8,
    );
    return legacy.Theme(
      data: legacyTheme,
      child: MarkdownBody(
        data: notes,
        selectable: true,
        styleSheet: markdownStyle,
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    final task = controller.taskPhase;
    final asset = controller.latest?.asset;
    switch (task) {
      case UpdateTaskPhase.idle:
        return [
          AppButton.text(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('稍后'),
          ),
          if (SystemChannel.isIOS || asset == null)
            AppButton.filled(
              onPressed: () => unawaited(_openReleasePage(context)),
              child: const Text('打开发布页'),
            )
          else
            AppButton.filled(
              onPressed: () => unawaited(controller.download()),
              child: const Text('下载更新'),
            ),
        ];
      case UpdateTaskPhase.downloading:
        return [
          AppButton.text(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('后台下载'),
          ),
        ];
      case UpdateTaskPhase.ready:
        return [
          AppButton.text(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('稍后'),
          ),
          AppButton.filled(
            onPressed: () => unawaited(_install(context)),
            child: const Text('立即安装'),
          ),
        ];
      case UpdateTaskPhase.failed:
        return [
          AppButton.text(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('关闭'),
          ),
          AppButton.filled(
            onPressed: () => unawaited(controller.download()),
            child: const Text('重试'),
          ),
        ];
      case UpdateTaskPhase.installing:
        return [AppButton.text(onPressed: null, child: const Text('正在安装…'))];
    }
  }

  Future<void> _install(BuildContext dialogContext) async {
    final opened = await controller.install();
    if (!opened || !dialogContext.mounted) return;
    Navigator.of(dialogContext).maybePop();
  }

  Future<void> _openReleasePage(BuildContext context) async {
    final url = controller.latest?.releaseUrl ?? '';
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '$bytes B';
  }
}
