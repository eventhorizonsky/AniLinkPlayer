import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../design/app_controls.dart';

import '../app_scope.dart';
import '../data/server_store.dart';
import '../utils/breakpoints.dart';
import '../widgets/animated_tab_stack.dart';
import '../widgets/update_launch_check.dart';
import 'downloads_page.dart';
import 'follows_page.dart';
import 'home_page.dart';
import 'profile_page.dart';

/// 进入服务器后的主框架。
///
/// ## 导航形态的判定
///
/// 采用 Material 3 window size class：
/// * compact（<600dp）：Material 3 Expressive 底部导航；
/// * medium 及以上（≥600dp）：侧边 rail；
/// * 840dp 以上内容区可进入双栏（设置、播放页等自行按 `useTwoPane` 判断）。
///
/// 断点只在 [windowSizeOf] / [shouldUseNavigationRail] 维护，不在页面里
/// 另写 720/840 等阈值。
///
/// 「发现」不占导航位，从首页右上角进入——它属于「内容检索」而不是日常入口。
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.serverId, this.initialIndex = 0});

  static const String routeName = '/main';

  final String? serverId;
  final int initialIndex;

  /// 请求把导航切到首页。
  ///
  /// 用静态回调而不是 InheritedWidget：调用方是**任意深度的二级页**，
  /// 它们和主框架之间隔着若干 route，找不到共同的祖先 context。
  static void Function()? _homeTabRequest;

  static void requestHomeTab() => _homeTabRequest?.call();

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;
  ServerStore? _servers;

  static const List<_Destination> _destinations = [
    _Destination(
      icon: M3EIcons.home_outlined,
      selectedIcon: M3EIcons.home_rounded,
      label: '首页',
    ),
    _Destination(
      icon: M3EIcons.bookmark_border_rounded,
      selectedIcon: M3EIcons.bookmark_rounded,
      label: '追番',
    ),
    _Destination(
      icon: M3EIcons.download_for_offline_outlined,
      selectedIcon: M3EIcons.download_for_offline_rounded,
      label: '下载',
    ),
    _Destination(
      icon: M3EIcons.person_outline_rounded,
      selectedIcon: M3EIcons.person_rounded,
      label: '我的',
    ),
  ];

  @override
  void initState() {
    super.initState();
    MainShell._homeTabRequest = _goHome;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final servers = AppScope.of(context).servers;
    if (_servers != servers) {
      _servers?.removeListener(_onServerChanged);
      _servers = servers;
      servers.addListener(_onServerChanged);
    }
  }

  void _onServerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _servers?.removeListener(_onServerChanged);
    if (MainShell._homeTabRequest == _goHome) {
      MainShell._homeTabRequest = null;
    }
    super.dispose();
  }

  void _goHome() {
    if (!mounted || _index == 0) return;
    setState(() => _index = 0);
  }

  @override
  Widget build(BuildContext context) {
    // 判定用的是**最短边**与**可用宽度**，不是「当前宽度」。
    // 手机横屏时当前宽度可能 900dp，但最短边只有 400dp——
    // 那种情况放侧栏会让内容只剩一条缝。
    // 与服务器页 / 设置页共用同一套导航形态判定，避免跨页翻转。
    final useRail = shouldUseNavigationRail(context);

    final body = Stack(
      children: [
        KeyedSubtree(
          key: ValueKey(_servers?.startupServer?.id ?? 'none'),
          child: AnimatedTabStack(
            index: _index,
            children: [
              HomePage(serverId: widget.serverId),
              const FollowsPage(embedded: true),
              const DownloadsPage(embedded: true),
              const ProfileOverviewPage(),
            ],
          ),
        ),
        const UpdateLaunchCheck(),
      ],
    );

    if (!useRail) {
      return _buildBottomNavigation(context, body);
    }
    return _buildRail(context, body);
  }

  // ---------------------------------------------------------------------------
  // 底栏 / 浮动栏
  // ---------------------------------------------------------------------------

  Widget _buildBottomNavigation(BuildContext context, Widget body) {
    final bar = AppBottomNavigation(
      selectedIndex: _index,
      onDestinationSelected: (value) => setState(() => _index = value),
      destinations: [
        for (final destination in _destinations)
          AppNavDestination(
            icon: destination.icon,
            selectedIcon: destination.selectedIcon,
            label: destination.label,
          ),
      ],
    );

    return Scaffold(body: body, bottomNavigationBar: bar);
  }

  // ---------------------------------------------------------------------------
  // 侧栏
  // ---------------------------------------------------------------------------

  Widget _buildRail(BuildContext context, Widget body) {
    final rail = AppNavigationRail(
      selectedIndex: _index,
      onDestinationSelected: (value) => setState(() => _index = value),
      destinations: [
        for (final destination in _destinations)
          AppNavDestination(
            icon: destination.icon,
            selectedIcon: destination.selectedIcon,
            label: destination.label,
          ),
      ],
    );
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          rail,
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Destination {
  const _Destination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// 一个把「宽屏内容居中」包在页面根部的轻量壳。
class WidePageBody extends StatelessWidget {
  const WidePageBody({super.key, required this.child, this.maxWidth});

  final Widget child;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return ContentWidthLimiter(maxWidth: maxWidth, child: child);
  }
}
