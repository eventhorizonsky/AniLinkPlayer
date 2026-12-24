import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/settings_store.dart';
import '../design/app_controls.dart';
import '../design/app_dialog.dart';
import '../design/app_menu.dart';
import '../models/paged.dart';
import '../models/user_profile.dart';
import '../theme.dart' show AppThemeMode;
import '../widgets/login_sheet.dart';
import '../widgets/skeleton.dart';
import 'about_settings_page.dart';
import 'downloads_page.dart';
import 'follows_page.dart';
import 'history_page.dart';
import 'message_center_page.dart';
import 'my_danmaku_page.dart';
import 'settings_page.dart';
import 'theme_settings_page.dart';

/// 「我的」页。
///
/// 布局参考 novelia 的个人页：
/// 账号卡（角色、用户名、账号操作、头像、账号权限）→ 两张主功能卡
/// （观看历史 / 下载管理）→ 三宫格快捷入口 → 偏好与数据 → 帮助与关于。
/// 宽屏（≥840dp）自动切成左右两栏，避免卡片被拉成很宽的一条。
class ProfileOverviewPage extends StatefulWidget {
  const ProfileOverviewPage({super.key});

  @override
  State<ProfileOverviewPage> createState() => _ProfileOverviewPageState();
}

class _ProfileOverviewPageState extends State<ProfileOverviewPage> {
  UserInfo? _user;
  ProfileStats _stats = const ProfileStats();
  bool _loading = true;
  bool _permissionsExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);

    final scope = AppScope.of(context);
    final api = scope.api;

    // 五项并发、各自兜底：任意一项失败不该让整页空白。
    final results = await Future.wait<Object?>([
      api.fetchCurrentUser().then<Object?>(
        (value) => value,
        onError: (Object _) => null,
      ),
      api
          .fetchFollows(status: 'active', pageSize: 1)
          .then<Object?>((value) => value, onError: (Object _) => null),
      api
          .fetchPlayHistory(pageSize: 1)
          .then<Object?>((value) => value, onError: (Object _) => null),
      api
          .fetchMyDanmakuRecords(pageSize: 1)
          .then<Object?>((value) => value, onError: (Object _) => null),
      api.fetchUnreadCount().then<Object?>(
        (value) => value,
        onError: (Object _) => null,
      ),
    ]);
    if (!mounted) return;

    int? count(Object? value) => value is Paged<Object?> ? value.total : null;

    setState(() {
      _user = results[0] as UserInfo?;
      _stats = ProfileStats(
        follows: count(results[1]),
        history: count(results[2]),
        danmaku: count(results[3]),
        unread: results[4] is int ? results[4] as int : null,
      );
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = AppScope.of(context);
    final auth = scope.auth;
    final settings = scope.settings.value;

    return Scaffold(
      appBar: AppTopBar(
        titleText: '我的',
        // 本页是底部导航的一个 Tab，不是被 push 出来的子页。
        automaticallyImplyLeading: false,
        actions: [
          AppIconButton(
            variant: M3EIconButtonVariant.standard,
            onPressed: () => unawaited(_openSettings()),
            icon: const Icon(M3EIcons.tune_rounded),
            tooltip: '设置',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: auth,
        builder: (context, state, _) {
          return AppRefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(
                bottom: 32 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (_loading)
                  const ProfileSkeleton()
                else
                  _buildDashboard(theme, state.isLoggedIn, settings),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDashboard(ThemeData theme, bool loggedIn, AppSettings settings) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        final account = _buildAccountCard(theme, loggedIn);
        final reading = _buildReadingCards(theme);
        final shortcuts = _buildShortcuts(theme);
        final preferences = _buildPreferences(theme, settings);
        final about = _buildAboutCard(theme);
        final content = wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        account,
                        const SizedBox(height: 16),
                        reading,
                        const SizedBox(height: 16),
                        shortcuts,
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      children: [
                        preferences,
                        const SizedBox(height: 16),
                        about,
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  account,
                  const SizedBox(height: 16),
                  reading,
                  const SizedBox(height: 16),
                  shortcuts,
                  const SizedBox(height: 20),
                  preferences,
                  const SizedBox(height: 16),
                  about,
                ],
              );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: content,
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 账号卡
  // ---------------------------------------------------------------------------

  Widget _buildAccountCard(ThemeData theme, bool loggedIn) {
    final scheme = theme.colorScheme;
    final user = _user;
    final name = user?.username ?? (loggedIn ? '已登录用户' : '未登录');
    final role = user?.roleLabel ?? (loggedIn ? '已登录' : '阅读账户');
    final subtitle =
        user?.email ?? (loggedIn ? '已登录 AniLink 账号' : '登录后可同步追番与播放记录');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (loggedIn) ...[
                    _buildAccountMenu(),
                    const SizedBox(height: 2),
                  ],
                  _buildAvatar(theme, user),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!loggedIn)
            SizedBox(
              width: double.infinity,
              child: AppButton.tonal(
                onPressed: () => unawaited(_login()),
                child: const Text('登录 / 注册'),
              ),
            )
          else
            _buildPermissions(theme, user),
        ],
      ),
    );
  }

  Widget _buildAccountMenu() {
    return Builder(
      builder: (anchorContext) => AppIconButton(
        variant: M3EIconButtonVariant.standard,
        onPressed: () async {
          final action = await showAppMenuAt<String>(
            context: context,
            anchorContext: anchorContext,
            items: const [
              AppMenuItem<String>(
                value: 'logout',
                label: '退出登录',
                icon: M3EIcons.logout_rounded,
                destructive: true,
              ),
            ],
          );
          if (action == 'logout' && mounted) unawaited(_logout());
        },
        icon: const Icon(M3EIcons.more_horiz_rounded, size: 24),
        tooltip: '账号操作',
      ),
    );
  }

  Widget _buildAvatar(ThemeData theme, UserInfo? user) {
    final scheme = theme.colorScheme;
    return Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Text(
        user?.initial ?? '用',
        style: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }

  Widget _buildPermissions(ThemeData theme, UserInfo? user) {
    final scheme = theme.colorScheme;
    final active = user?.isActive != false;
    final bangumiBound = user?.bangumiBound == true;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _permissionsExpanded = !_permissionsExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    M3EIcons.verified_user_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '账号权限',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: _permissionsExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      M3EIcons.expand_more_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: _permissionsExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      children: [
                        Divider(
                          height: 1,
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 10),
                        _permissionRow(
                          theme,
                          label: '账号状态',
                          value: active ? '正常' : '受限',
                          available: active,
                        ),
                        const SizedBox(height: 8),
                        _permissionRow(
                          theme,
                          label: 'Bangumi 绑定',
                          value: bangumiBound ? '已绑定' : '未绑定',
                          available: bangumiBound,
                        ),
                        const SizedBox(height: 8),
                        _permissionRow(
                          theme,
                          label: '追番同步',
                          value: '可用',
                          available: true,
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _permissionRow(
    ThemeData theme, {
    required String label,
    required String value,
    required bool available,
  }) {
    final scheme = theme.colorScheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Icon(
          available
              ? M3EIcons.check_circle_rounded
              : M3EIcons.lock_outline_rounded,
          size: 18,
          color: available ? scheme.primary : scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: theme.textTheme.labelMedium?.copyWith(
            color: available ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 两张主功能卡
  // ---------------------------------------------------------------------------

  Widget _buildReadingCards(ThemeData theme) {
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final history = _featureCard(
          title: '观看历史',
          subtitle: '最近观看记录',
          icon: M3EIcons.history_rounded,
          background: scheme.primary,
          foreground: scheme.onPrimary,
          radius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(48),
            bottomRight: Radius.circular(28),
            bottomLeft: Radius.circular(28),
          ),
          onTap: () => unawaited(_openPage((_) => const HistoryPage())),
        );
        final downloads = _featureCard(
          title: '下载管理',
          subtitle: '下载与离线内容',
          icon: M3EIcons.download_rounded,
          background: scheme.secondaryContainer,
          foreground: scheme.onSecondaryContainer,
          radius: BorderRadius.circular(28),
          onTap: () => unawaited(_openPage((_) => const DownloadsPage())),
        );
        if (constraints.maxWidth < 300) {
          return Column(
            children: [history, const SizedBox(height: 12), downloads],
          );
        }
        return Row(
          children: [
            Expanded(flex: 112, child: history),
            const SizedBox(width: 12),
            Expanded(flex: 100, child: downloads),
          ],
        );
      },
    );
  }

  Widget _featureCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color background,
    required Color foreground,
    required BorderRadius radius,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 168,
      child: Material(
        color: background,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 28, color: foreground),
                    const Spacer(),
                    Icon(
                      M3EIcons.arrow_forward_rounded,
                      size: 20,
                      color: foreground,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: foreground.withValues(alpha: 0.82),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 三宫格快捷入口
  // ---------------------------------------------------------------------------

  Widget _buildShortcuts(ThemeData theme) {
    final scheme = theme.colorScheme;
    final items = <(IconData, String, String, WidgetBuilder)>[
      (
        M3EIcons.bookmark_rounded,
        '我的追番',
        _countLabel(_stats.follows, '部追番'),
        (_) => const FollowsPage(),
      ),
      (
        M3EIcons.comment_rounded,
        '我的弹幕',
        _countLabel(_stats.danmaku, '条'),
        (_) => const MyDanmakuPage(),
      ),
      (
        M3EIcons.notifications_rounded,
        '消息中心',
        _countLabel(_stats.unread, '条未读'),
        (_) => const MessageCenterPage(),
      ),
    ];
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Row(
          children: [
            for (final item in items)
              Expanded(
                child: _shortcutTile(
                  theme,
                  icon: item.$1,
                  title: item.$2,
                  detail: item.$3,
                  onTap: () => unawaited(_openPage(item.$4)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shortcutTile(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String detail,
    required VoidCallback onTap,
  }) {
    final scheme = theme.colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: scheme.primary),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _countLabel(int? value, String unit) =>
      '${value ?? '--'} $unit';

  // ---------------------------------------------------------------------------
  // 偏好与数据 / 帮助与关于
  // ---------------------------------------------------------------------------

  Widget _buildPreferences(ThemeData theme, AppSettings settings) {
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            '偏好与数据',
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Material(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _preferenceRow(
                theme,
                icon: M3EIcons.tune_rounded,
                title: '设置',
                subtitle: '播放、外观与下载',
                onTap: () => unawaited(_openSettings()),
              ),
              Divider(
                height: 1,
                indent: 18,
                endIndent: 18,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
              _preferenceRow(
                theme,
                icon: M3EIcons.palette_rounded,
                title: '主题与色彩',
                subtitle:
                    '${settings.accent.label} · ${_modeLabel(settings.themeMode)}',
                onTap: () => unawaited(_openTheme()),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAboutCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: _preferenceRow(
        theme,
        icon: M3EIcons.info_outline_rounded,
        title: '帮助与关于',
        subtitle: '版本、更新与开源许可',
        onTap: () => unawaited(_openAbout()),
      ),
    );
  }

  Widget _preferenceRow(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 24, color: scheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              M3EIcons.chevron_right_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  static String _modeLabel(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => '浅色',
    AppThemeMode.dark => '深色',
    AppThemeMode.system => '自动',
  };

  // ---------------------------------------------------------------------------
  // 导航
  // ---------------------------------------------------------------------------

  Future<void> _openPage(WidgetBuilder builder) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    if (mounted) unawaited(_load());
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
    if (mounted) setState(() {});
  }

  Future<void> _openTheme() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ThemeSettingsPage()));
    if (mounted) setState(() {});
  }

  Future<void> _openAbout() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AboutPage()));
    if (mounted) setState(() {});
  }

  Future<void> _login() async {
    await showLoginSheet(context);
    if (mounted) unawaited(_load());
  }

  Future<void> _logout() async {
    final confirmed = await showAppConfirm(
      context,
      title: '退出登录',
      message: '退出后追番、播放记录与弹幕需要重新登录才能同步。',
      confirmLabel: '退出',
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await AppScope.of(context).auth.logout();
    if (mounted) {
      setState(() => _permissionsExpanded = false);
      unawaited(_load());
    }
  }
}
