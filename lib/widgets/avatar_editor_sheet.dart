import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/anilink_api.dart';
import '../design/app_controls.dart';
import '../design/app_dialog.dart';
import '../design/app_snackbar.dart';
import '../models/user_profile.dart';
import 'user_avatar.dart';

/// 修改头像面板：支持 Bangumi 头像、QQ 头像、本地上传与恢复默认。
///
/// 与网页端 `Profile › Binding.vue` 的头像卡片保持同一组能力与限制：
/// 图片不超过 2MB，支持 JPG / PNG / WebP / GIF。
class AvatarEditorSheet extends StatefulWidget {
  const AvatarEditorSheet({
    super.key,
    required this.user,
    required this.onUserChanged,
  });

  final UserInfo user;
  final ValueChanged<UserInfo> onUserChanged;

  @override
  State<AvatarEditorSheet> createState() => _AvatarEditorSheetState();
}

class _AvatarEditorSheetState extends State<AvatarEditorSheet> {
  static const int _maxAvatarBytes = 2 * 1024 * 1024;
  static final RegExp _qqPattern = RegExp(r'^[1-9]\d{4,11}$');

  late UserInfo _user = widget.user;
  late final TextEditingController _qqController = TextEditingController(
    text: widget.user.qqNumber ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _qqController.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    showAppSnackBar(context, message: message);
  }

  Future<void> _runAvatarAction(
    Future<UserInfo?> Function() action,
    String fallbackMessage,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await action();
      if (updated == null) {
        throw const AniLinkApiException('服务端未返回新的头像信息');
      }
      if (!mounted) return;
      setState(() => _user = updated);
      widget.onUserChanged(updated);
      _toast('头像已更新');
    } on AniLinkApiException catch (error) {
      _toast(error.message);
    } on Object {
      _toast(fallbackMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useBangumiAvatar() async {
    if (!_user.bangumiBound) {
      _toast('请先绑定 Bangumi 账号');
      return;
    }
    await _runAvatarAction(
      () => AppScope.of(context).api.setAvatarFromBangumi(),
      '获取 Bangumi 头像失败，请稍后重试',
    );
  }

  Future<void> _useQqAvatar() async {
    final qq = _qqController.text.trim();
    if (!_qqPattern.hasMatch(qq)) {
      _toast('请输入 5-12 位且不以 0 开头的 QQ 号');
      return;
    }
    await _runAvatarAction(
      () => AppScope.of(context).api.setAvatarFromQq(qq),
      '设置 QQ 头像失败，请稍后重试',
    );
  }

  Future<void> _pickAndUpload() async {
    if (_busy) return;
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'gif'],
      );
      if (files.isEmpty || !mounted) return;
      final file = files.single;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _toast('无法读取所选图片');
        return;
      }
      if (bytes.length > _maxAvatarBytes) {
        _toast('头像图片不能超过 2MB');
        return;
      }
      if (!mounted) return;
      await _runAvatarAction(
        () =>
            AppScope.of(context).api
                .uploadAvatar(bytes: bytes, filename: file.name),
        '头像上传失败，请稍后重试',
      );
    } on Object {
      _toast('无法读取所选图片');
    }
  }

  Future<void> _resetAvatar() async {
    if (_busy) return;
    final confirmed = await showAppConfirm(
      context,
      title: '恢复默认头像',
      message: '确定要移除当前头像并恢复为用户名首字母头像吗？',
      confirmLabel: '恢复默认',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _runAvatarAction(
      () => AppScope.of(context).api.resetAvatar(),
      '恢复默认头像失败，请稍后重试',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasAvatar = (_user.avatarUrl ?? '').trim().isNotEmpty;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '修改头像',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                M3EIconButton(
                  variant: M3EIconButtonVariant.standard,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(M3EIcons.close_rounded, size: 20),
                  tooltip: '关闭',
                ),
              ],
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 6, bottom: 10),
                child: AppProgressIndicator.linear(strokeWidth: 2.5),
              )
            else
              const SizedBox(height: 12),
            Row(
              children: [
                UserAvatarView(
                  url: _user.avatarUrl,
                  initial: _user.initial,
                  size: 88,
                  radius: 28,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _user.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _user.avatarSourceLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            AppButton.icon(
              style: M3EButtonStyle.tonal,
              onPressed: _busy || !_user.bangumiBound
                  ? null
                  : () => _useBangumiAvatar(),
              icon: const Icon(M3EIcons.account_circle_rounded, size: 19),
              label: Text(
                _user.bangumiBound ? '使用 Bangumi 头像' : '绑定 Bangumi 后可使用其头像',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppButton.icon(
                    style: M3EButtonStyle.outlined,
                    onPressed: _busy ? null : _pickAndUpload,
                    icon: const Icon(M3EIcons.upload_rounded, size: 18),
                    label: const Text('上传图片'),
                  ),
                ),
                if (hasAvatar) ...[
                  const SizedBox(width: 10),
                  AppButton.icon(
                    style: M3EButtonStyle.text,
                    onPressed: _busy ? null : _resetAvatar,
                    icon: const Icon(M3EIcons.restore_rounded, size: 18),
                    label: const Text('恢复默认'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '上传支持 JPG、PNG、WebP、GIF，大小不超过 2MB。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            Divider(color: theme.dividerColor),
            const SizedBox(height: 12),
            Text(
              '使用 QQ 头像',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _qqController,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    maxLength: 12,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _useQqAvatar(),
                    decoration: const InputDecoration(
                      hintText: '输入 QQ 号',
                      counterText: '',
                      prefixIcon: Icon(
                        M3EIcons.account_circle_rounded,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: AppButton(
                    onPressed: _busy ? null : () => _useQqAvatar(),
                    child: const Text('使用 QQ 头像'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'QQ 头像使用 QQ 官方头像直链；若无法显示，会自动回退为用户名首字母。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
