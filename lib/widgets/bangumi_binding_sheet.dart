import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../data/anilink_api.dart';
import '../design/app_controls.dart';
import '../design/app_dialog.dart';
import '../design/app_snackbar.dart';
import '../models/user_profile.dart';
import 'user_avatar.dart';

/// Bangumi 官方 Access Token 创建入口（与网页端 `Binding.vue` 一致）。
const String bangumiAccessTokenUrl = 'https://next.bgm.tv/demo/access-token';

/// Bangumi 绑定面板：查看状态、使用 Access Token 绑定、解除绑定与网页版引导。
class BangumiBindingSheet extends StatefulWidget {
  const BangumiBindingSheet({
    super.key,
    required this.initialStatus,
    this.onChanged,
  });

  final BangumiBindingStatus? initialStatus;
  final ValueChanged<BangumiBindingStatus>? onChanged;

  @override
  State<BangumiBindingSheet> createState() => _BangumiBindingSheetState();
}

class _BangumiBindingSheetState extends State<BangumiBindingSheet> {
  BangumiBindingStatus? _status;
  bool _loading = false;
  bool _busy = false;
  bool _verifying = false;
  bool _obscureToken = true;
  late final TextEditingController _tokenController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    if (_status == null) _loading = true;
    // 始终异步刷新一次本地持久化状态：只读数据库，不访问 Bangumi，
    // 不会阻塞弹窗首帧；实时 Token 校验只在用户点按钮时触发。
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    showAppSnackBar(context, message: message);
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (_status == null) setState(() => _loading = true);
    try {
      final status = await AppScope.of(context).api.fetchBangumiBindingStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } on AniLinkApiException catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (_status == null) _toast(error.message);
    } on Object {
      if (!mounted) return;
      setState(() => _loading = false);
      if (_status == null) _toast('获取 Bangumi 绑定状态失败，请稍后重试');
    }
  }

  /// 用户主动点击「验证 Token 有效期」：实时调用 Bangumi，只更新状态。
  Future<void> _verify() async {
    if (_verifying || _busy) return;
    setState(() => _verifying = true);
    try {
      final status = await AppScope.of(context).api.verifyBangumiToken();
      if (!mounted) return;
      setState(() {
        _status = status;
        _verifying = false;
      });
      if (status.tokenValid) {
        _toast('Bangumi Token 有效');
      } else if (status.tokenExpired) {
        _toast('Bangumi Token 已过期或无效');
      } else {
        _toast(status.statusMessage ?? '暂时无法验证 Bangumi Token 状态');
      }
    } on AniLinkApiException catch (error) {
      if (!mounted) return;
      setState(() => _verifying = false);
      _toast(error.message);
    } on Object {
      if (!mounted) return;
      setState(() => _verifying = false);
      _toast('暂时无法验证 Bangumi Token 状态');
    }
  }

  Future<void> _bind() async {
    if (_busy) return;
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      _toast('请输入 Bangumi Access Token');
      return;
    }
    setState(() => _busy = true);
    try {
      final status = await AppScope.of(context).api.bindBangumiAccount(token);
      if (!mounted) return;
      _tokenController.clear();
      setState(() => _status = status);
      widget.onChanged?.call(status);
      _toast('Bangumi 账号绑定成功');
    } on AniLinkApiException catch (error) {
      _toast(error.message);
    } on Object {
      _toast('绑定失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unbind() async {
    if (_busy) return;
    final confirmed = await showAppConfirm(
      context,
      title: '解除 Bangumi 绑定',
      message: '确定要解除 Bangumi 账号绑定吗？解除后将无法同步 Bangumi 收藏与已看状态。',
      confirmLabel: '解除绑定',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await AppScope.of(context).api.unbindBangumiAccount();
      if (!mounted) return;
      const next = BangumiBindingStatus.empty;
      setState(() => _status = next);
      widget.onChanged?.call(next);
      _toast('已解除 Bangumi 绑定');
    } on AniLinkApiException catch (error) {
      _toast(error.message);
    } on Object {
      _toast('解除绑定失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _webBindingUrl {
    final site = AppScope.of(context).siteInfo.value;
    var base = site.siteUrl?.trim() ?? '';
    if (base.isEmpty) base = AppScope.of(context).api.baseUrl;
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return '$base/profile/binding';
  }

  Future<void> _openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      _toast('链接格式不正确');
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) _toast('没有可打开该链接的应用');
    } on Object {
      _toast('打开链接失败');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = _status;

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
                    'Bangumi 账号',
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
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(child: AppProgressIndicator.circular()),
              )
            else if (status?.bound == true)
              _buildBound(theme, scheme, status!)
            else
              _buildUnbound(theme, scheme),
            const SizedBox(height: 16),
            Divider(color: theme.dividerColor),
            const SizedBox(height: 10),
            AppButton.icon(
              style: M3EButtonStyle.outlined,
              onPressed: () => unawaited(_openUrl(_webBindingUrl)),
              icon: const Icon(M3EIcons.open_in_new_rounded, size: 18),
              label: const Text('在网页版中打开账号绑定'),
            ),
            const SizedBox(height: 6),
            Text(
              '网页版账号绑定页提供完整的绑定说明与入口。',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBound(
    ThemeData theme,
    ColorScheme scheme,
    BangumiBindingStatus status,
  ) {
    final idText = status.bangumiUserId == null
        ? ''
        : ' · UID ${status.bangumiUserId}';
    final statusText = _verifying
        ? '正在验证 Bangumi Token 有效期…'
        : (status.statusMessage ?? '');
    final tokenLabel = status.tokenExpired
        ? 'Token 已过期'
        : (status.tokenValid ? 'Token 有效' : '已绑定 · 待验证');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            UserAvatarView(
              url: status.avatarUrl,
              initial: status.displayName,
              size: 64,
              radius: 22,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '@${status.bangumiUsername ?? '-'}$idText',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: status.tokenExpired
                    ? scheme.errorContainer
                    : (status.tokenValid
                          ? scheme.tertiaryContainer
                          : scheme.surfaceContainerHighest),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                tokenLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: status.tokenExpired
                      ? scheme.onErrorContainer
                      : (status.tokenValid
                            ? scheme.onTertiaryContainer
                            : scheme.onSurfaceVariant),
                ),
              ),
            ),
          ],
        ),
        if (statusText.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              statusText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton.icon(
              style: M3EButtonStyle.tonal,
              onPressed: (_verifying || _busy)
                  ? null
                  : () => unawaited(_verify()),
              icon: Icon(
                _verifying
                    ? M3EIcons.hourglass_top_rounded
                    : M3EIcons.verified_rounded,
                size: 18,
              ),
              label: Text(_verifying ? '验证中…' : '验证 Token 有效期'),
            ),
            if ((status.profileUrl ?? '').isNotEmpty)
              AppButton.icon(
                style: M3EButtonStyle.tonal,
                onPressed: () => unawaited(_openUrl(status.profileUrl!)),
                icon: const Icon(M3EIcons.person_rounded, size: 18),
                label: const Text('查看 Bangumi 主页'),
              ),
            AppButton.icon(
              style: M3EButtonStyle.text,
              onPressed: _busy ? null : () => unawaited(_unbind()),
              icon: const Icon(M3EIcons.link_off_rounded, size: 18),
              label: const Text('解除绑定'),
              decoration: M3EButtonDecoration(
                foregroundColor: WidgetStatePropertyAll(scheme.error),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUnbound(ThemeData theme, ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '绑定 Bangumi 账号后，可同步追番收藏、评分、短评与已看状态。',
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _tokenController,
          enabled: !_busy,
          obscureText: _obscureToken,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _bind(),
          decoration: InputDecoration(
            labelText: 'Bangumi Access Token',
            hintText: '粘贴 Access Token',
            prefixIcon: const Icon(M3EIcons.key_rounded, size: 20),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _obscureToken = !_obscureToken),
              icon: Icon(
                _obscureToken
                    ? M3EIcons.visibility_rounded
                    : M3EIcons.visibility_off_rounded,
                size: 20,
              ),
              tooltip: _obscureToken ? '显示 Token' : '隐藏 Token',
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppButton.icon(
          onPressed: _busy ? null : () => unawaited(_bind()),
          icon: const Icon(M3EIcons.link_rounded, size: 18),
          label: Text(_busy ? '绑定中…' : '绑定 Bangumi'),
        ),
        const SizedBox(height: 12),
        AppButton.icon(
          style: M3EButtonStyle.text,
          onPressed: () => unawaited(_openUrl(bangumiAccessTokenUrl)),
          icon: const Icon(M3EIcons.open_in_new_rounded, size: 18),
          label: const Text('前往 Bangumi 创建 Access Token'),
        ),
        const SizedBox(height: 4),
        Text(
          '还没有 Token？点击上方引导链接，登录 Bangumi 后按页面提示生成，'
          '再粘贴到输入框即可完成绑定。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
