import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../design/app_controls.dart';
import '../design/app_dialog.dart';
import '../design/app_tappable.dart';

import 'package:material_3_expressive/material_3_expressive.dart';

import '../design/app_sheet.dart';
import '../design/app_snackbar.dart';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../data/anilink_api.dart';
import '../data/download_store.dart';
import '../data/settings_store.dart';
import '../models/anime_detail.dart';
import '../models/anime_item.dart';
import '../models/auto_fill_download.dart';
import '../models/bangumi_comment.dart';
import '../models/episode_item.dart';
import '../models/user_profile.dart';
import '../utils/breakpoints.dart';
import '../utils/motion.dart';
import '../widgets/blurred_backdrop.dart';
import '../widgets/bangumi_watched_loading_chip.dart';
import '../widgets/episode_picker_sheet.dart';
import '../widgets/remote_image.dart';
import '../widgets/tabs/comment_tab.dart';
import 'downloads_page.dart';
import 'player_page.dart';
import 'trending_board_page.dart';

/// 番剧详情页
///
/// ## 在线/离线双数据源
///
/// [animeId] 有在线`raw-json + episodes`
/// [offlineCache] 有直接用下载中心里缓存JSON 与本地剧集，
/// 一个网络请求都不发。两条路径最后都归纳成同一[AnimeDetail]
/// 与同一`List<EpisodeItem>`，所以下面的 UI 代码完全不分叉
///
/// ## 布局顺序
///
/// 1. **头部**：模糊封+ 海报 + 标题/评分/标签，右上角只有「在 Bangumi 打开」；
/// 2. **追番按钮 + 播放按钮**
/// 3. **分集 / 评论* Tab
/// 4. 选集（横向缩略图）→ 简标签 预告制作信息 相关作品 外部资料库
///
/// 评论区的分页滚加载与页面共用一条滚动轴：之前把评论区塞进固520dp
/// `SizedBox` 里，页面滚到底时「加载更多」被压在屏幕下沿之外
/// 用户必须把手指停在那个小框里使劲往上推才看得到
class AnimeDetailPage extends StatefulWidget {
  const AnimeDetailPage({
    super.key,
    this.animeId,
    this.bangumiSubjectId,
    this.fallbackTitle,
    this.heroTag,
    this.offlineCache,
    this.fallbackCache,
    this.fallbackCoverUrl,
    this.initialFollowStatus,
  }) : assert(
         animeId != null || bangumiSubjectId != null || offlineCache != null,
         'animeId / bangumiSubjectId / offlineCache 至少要有一个',
       );

  final int? animeId;
  final int? bangumiSubjectId;
  final String? fallbackTitle;

  /// 上一级卡片的封面地址
  ///
  /// ## 为什么详情页需要「上一级的封面
  ///
  /// 共享元素转场（Hero）要*两端同时存在**tag Hero 才能起飞
  /// 详情页的数据是异步拉的，首帧只有骨架——如果封面非要等接口返回
  /// 才画，转场就会退化成普通页面切换
  ///
  /// 用户在实际使用中看到的现象正是如此：**返回**时有封面飞到列表
  /// 进入时没有——因为返回那一刻详情页已经加载完了
  ///
  /// 所以把封面地址从列表项一起带进来，首帧就能画出真正的封面
  /// 标题同理（[fallbackTitle]）。数据到了以后无缝替换成完整信息
  final String? fallbackCoverUrl;

  /// 上一页封面所用的 Hero tag；为空表示不做共享元素转场
  final String? heroTag;

  /// 离线模式：下载中心里的缓存条目
  final CachedAnime? offlineCache;

  /// 在线打开，但**请求失败*用来兜底的缓存条目
  ///
  /// [offlineCache] 的区别是「先试网络」：播放页里点「查看完整详情
  /// 的用户可能正在线、也可能断着网，同一个入口不该要求调用方先判断
  /// 拿不到网络数据就自动退化成离线视图，而不是甩一个「详情加载失败」
  final CachedAnime? fallbackCache;

  /// 从追番列表进入时带入的当前追番状态，避免仅关联 Bangumi 的条目首帧显示成未追番。
  final FollowStatus? initialFollowStatus;

  @override
  State<AnimeDetailPage> createState() => _AnimeDetailPageState();
}

class _AnimeDetailPageState extends State<AnimeDetailPage> {
  AnimeDetail? _detail;
  List<EpisodeItem> _episodes = const [];
  PlayHistoryItem? _resume;
  bool _loading = true;
  String? _error;

  /// 内容区当Tab = 分集 = 评论
  int _sectionTab = 0;

  /// 详情页选集的展示方式：横向封面卡片 / 紧凑数字网格。
  _EpisodeViewMode _episodeViewMode = _EpisodeViewMode.cards;

  /// 评论分页状态
  List<BangumiComment> _comments = const [];
  int _commentTotal = 0;
  bool _commentHasMore = false;
  bool _commentsLoading = false;
  bool _commentsMoreLoading = false;
  bool _commentsLoaded = false;

  static const int _commentPageSize = 20;

  /// 追番状态（null = 未追番）
  FollowStatus? _followStatus;
  bool _followLoading = false;

  /// 自动补全追番任务（有任务时在详情页显示查看进度按钮）。
  List<AutoFillDownload> _autoFillDownloads = const [];
  Timer? _autoFillTimer;

  /// Bangumi 账号里标记「看过」的集数（1-based 正片集号）。
  Set<int> _bangumiWatchedNumbers = const {};
  bool _bangumiWatchedLoading = false;
  int _bangumiWatchedSeq = 0;

  /// 已缓存的下载条目（从下载中心进来时非空）
  CachedAnime? _cache;

  /// 页面滚动控制器：评论「加载更多」要靠它判断是否到底
  final ScrollController _scroll = ScrollController();

  /// 头部信息卡的实际高度：滚动到它离开视口后，顶部才浮出固定栏。
  final GlobalKey _headerKey = GlobalKey();

  /// 固定顶栏的显隐进度（0 = 完全隐藏，1 = 完全显示）。
  final ValueNotifier<double> _headerProgress = ValueNotifier<double>(0);

  bool get _bgmMode => widget.animeId == null && widget.offlineCache == null;

  /// 运行期是否已经退化成离线视图（网络失败后用了 [fallbackCache]）
  bool _fellBackToCache = false;

  bool get _offline => widget.offlineCache != null || _fellBackToCache;

  int? get _animeId =>
      widget.animeId ??
      widget.offlineCache?.animeId ??
      int.tryParse(_detail?.animeId ?? '');

  /// 手势/点击共用的切 Tab 入口
  void _goSection(int index) {
    if (index < 0 || index > 1) return;
    if (index == _sectionTab) return;
    setState(() => _sectionTab = index);
    // 两个 Tab 共用同一条滚动轴，评论加载中的内容高度可能远小于分集页。
    // 不主动回顶时，滚动位置会被新内容钳回顶部，但固定顶栏的显隐进度
    // 还停在 1，于是固定栏和页内 Tab 同时出现。切 Tab 时统一回顶并收起
    // 固定栏，既避免双 Tab，也让新 Tab 从头部开始展示。
    _headerProgress.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _updatePinnedHeader();
    });
    if (index == 1) unawaited(_loadComments());
  }

  @override
  void initState() {
    super.initState();
    _cache = widget.offlineCache;
    _followStatus = widget.initialFollowStatus == FollowStatus.dropped
        ? null
        : widget.initialFollowStatus;
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _autoFillTimer?.cancel();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _headerProgress.dispose();
    super.dispose();
  }

  void _onScroll() {
    _updatePinnedHeader();
    // 评论区在2 Tab 时也要能「滚到底加载下一页」
    if (_sectionTab != 1) return;
    if (!_commentHasMore || _commentsMoreLoading) return;
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels + 500 < position.maxScrollExtent) return;
    unawaited(_loadMoreComments());
  }

  void _updatePinnedHeader() {
    if (!_scroll.hasClients || !mounted) return;
    final render = _headerKey.currentContext?.findRenderObject();
    final headerHeight = render is RenderBox ? render.size.height : 360.0;
    final topInset = MediaQuery.paddingOf(context).top;
    final pinnedHeight = topInset + AppTopBarSpec.height + (_offline ? 0 : 48);
    final start = (headerHeight - pinnedHeight).clamp(0.0, double.infinity);
    final next = ((_scroll.offset - start) / 56).clamp(0.0, 1.0).toDouble();
    if ((next - _headerProgress.value).abs() > 0.01) {
      _headerProgress.value = next;
    }
  }

  Future<void> _load() async {
    if (!mounted) return;

    // 有兜底缓存就先画出来
    //
    // 断网时请求不会立刻失败（Wi-Fi 连着但路由不通要等满超时），
    // 这期间页面不能一直空着——用户手上明明有这部番的 9 集缓存
    final fallback = widget.fallbackCache;
    if (fallback != null && _cache == null) {
      _fellBackToCache = true;
      _cache = fallback;
      final preview = fallback.toAnimeDetail() ?? _detailFromCache(fallback);
      setState(() {
        _detail = preview;
        _episodes = _episodesFromCache(fallback);
        _loading = false;
        _error = null;
      });
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    // 离线：直接从缓存重建，不发任何请求
    final cached = _cache;
    if (widget.offlineCache != null && cached != null) {
      final detail = cached.toAnimeDetail() ?? _detailFromCache(cached);
      setState(() {
        _detail = detail;
        _episodes = _episodesFromCache(cached);
        _loading = false;
      });
      return;
    }

    final scope = AppScope.of(context);
    final api = scope.api;
    final animeId = widget.animeId;
    final subjectId = widget.bangumiSubjectId;

    final results = await Future.wait<Object?>([
      animeId != null
          ? api
                .fetchAnimeDetail(animeId)
                .then<Object?>((value) => value, onError: (Object _) => null)
          : api
                .fetchBangumiSubjectDetail(subjectId!)
                .then<Object?>((value) => value, onError: (Object _) => null),
      animeId != null
          ? api
                .fetchEpisodes(animeId)
                .then<Object?>(
                  (value) => value,
                  onError: (Object _) => const <EpisodeItem>[],
                )
          : Future<Object?>.value(const <EpisodeItem>[]),
      // 续播进度（需要登录，失败就当没有）
      animeId != null && scope.auth.value.isLoggedIn
          ? api
                .fetchResumeFor(animeId)
                .then<Object?>((value) => value, onError: (Object _) => null)
          : Future<Object?>.value(null),
      // 追番状态（需登录）：有本地 animeId 时按 animeId 查，仅关联 Bangumi 时按 subjectId 查
      scope.auth.value.isLoggedIn
          ? (animeId != null
                    ? api.fetchFollowStatus(animeId)
                    : subjectId != null
                    ? api.fetchFollowStatusBySubject(subjectId)
                    : Future<FollowStatus?>.value(null))
                .then<Object?>((value) => value, onError: (Object _) => null)
          : Future<Object?>.value(null),
    ]);
    if (!mounted) return;

    var detail = results[0] as AnimeDetail?;
    var episodes = results[1] as List<EpisodeItem>;

    if (detail != null) {
      // 这次网络通了：退出离线视图（预告片、评论区重新可用）
      _fellBackToCache = false;
    } else if (fallback != null) {
      // 网络失败但本地有缓存 退化成离线视图，而不是一个「加载失败」空页
      //
      // 这条路径覆盖的是「从下载中心点进播放页、再点查看完整详情」：
      // 用户手上明明9 集缓存的番剧，断网后点进详情却什么都不显示，
      // 是比「少几个在线模块」糟糕得多的体验
      _fellBackToCache = true;
      _cache = fallback;
      detail = fallback.toAnimeDetail() ?? _detailFromCache(fallback);
      if (episodes.isEmpty) episodes = _episodesFromCache(fallback);
    }

    setState(() {
      _detail = detail;
      _episodes = episodes;
      _resume = results[2] as PlayHistoryItem?;
      // 追番是二元状态：历史遗留的「抛弃」记录视同未追番。
      final rawFollow = results[3] as FollowStatus?;
      if (rawFollow != null) {
        _followStatus = rawFollow == FollowStatus.dropped ? null : rawFollow;
      } else if (animeId != null || widget.initialFollowStatus == null) {
        _followStatus = null;
      }
      _loading = false;
      if (detail == null) _error = '详情加载失败';
    });

    final localAnimeId = _animeId;
    if (localAnimeId != null && !_offline) {
      unawaited(_loadAutoFillDownloads(localAnimeId));
      if (scope.auth.value.isLoggedIn) {
        unawaited(_loadBangumiWatched(localAnimeId));
      }
    }
  }

  Future<void> _loadAutoFillDownloads(int animeId) async {
    _autoFillTimer?.cancel();
    final items = await AppScope.of(context).api
        .fetchAutoFillDownloads(animeId);
    if (!mounted) return;
    setState(() => _autoFillDownloads = items);
    if (items.isNotEmpty) {
      _autoFillTimer = Timer(const Duration(seconds: 8), () {
        if (!mounted) return;
        unawaited(_loadAutoFillDownloads(animeId));
      });
    }
  }

  Future<void> _loadBangumiWatched(int animeId) async {
    final seq = ++_bangumiWatchedSeq;
    if (mounted) setState(() => _bangumiWatchedLoading = true);
    try {
      final watched = await AppScope.of(context).api
          .fetchAnimeWatchedEpisodes(animeId);
      if (!mounted || seq != _bangumiWatchedSeq || watched == null) return;
      if (watched.length == _bangumiWatchedNumbers.length &&
          watched.containsAll(_bangumiWatchedNumbers)) {
        return;
      }
      setState(() => _bangumiWatchedNumbers = watched);
    } finally {
      if (mounted && seq == _bangumiWatchedSeq) {
        setState(() => _bangumiWatchedLoading = false);
      }
    }
  }

  /// 用缓存里的剧集表重建 [EpisodeItem] 列表
  List<EpisodeItem> _episodesFromCache(CachedAnime cache) => [
    for (final episode in cache.episodes)
      episode.toEpisodeItem(
        animeId: '${cache.animeId}',
        animeTitle: cache.title,
      ),
  ];

  /// 从缓存条目兜底构[AnimeDetail]（`detail.json` 丢失时）
  AnimeDetail _detailFromCache(CachedAnime cache) {
    return AnimeDetail(
      animeId: '${cache.animeId}',
      title: cache.title,
      typeDescription: cache.typeDescription,
      summary: cache.summary,
      imageUrl: cache.coverUrl,
      rating: cache.rating,
      metadata: cache.metadata,
      tags: [for (final tag in cache.tags) AnimeTag(name: tag, count: 0)],
      titles: [
        AnimeTitle(language: '主标题', title: cache.title),
        if (cache.subtitle != null)
          AnimeTitle(language: '别名', title: cache.subtitle!),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 追番（写操作
  // ---------------------------------------------------------------------------

  /// 单点：二元切换。未追 → 追番（默认「在看」）；已追 → 直接取消追番。
  ///
  /// 长按才进入状态弹窗（想看 / 在看 / 看过 / 搁置）。
  Future<void> _toggleFollow() async {
    final animeId = _animeId;
    if (animeId == null || _followLoading) return;

    final scope = AppScope.of(context);
    if (!scope.auth.value.isLoggedIn) {
      _toast('请先登录后再追番');
      return;
    }

    if (_followStatus == null) {
      await _followWithStatus(FollowStatus.watching);
      return;
    }

    setState(() => _followLoading = true);
    final ok = await scope.api.unfollowAnime(animeId);
    if (!mounted) return;
    setState(() {
      _followLoading = false;
      if (ok) _followStatus = null;
    });
    _toast(ok ? '已取消追番' : '取消追番失败，请稍后重试');
  }

  /// 以指定状态追番（未追番时的长按选择，或已追番时长按改状态）。
  Future<void> _followWithStatus(FollowStatus picked) async {
    final animeId = _animeId;
    if (animeId == null || picked == FollowStatus.dropped) return;
    final scope = AppScope.of(context);
    setState(() => _followLoading = true);
    final result = await scope.api.followAnime(
      animeId: animeId,
      status: picked,
      animeTitle: _detail?.primaryTitle ?? widget.fallbackTitle,
      imageUrl: _detail?.imageUrl,
      bangumiSubjectId: _subjectId,
    );
    if (!mounted) return;
    setState(() {
      _followLoading = false;
      if (result.success) _followStatus = picked;
    });
    if (!result.success) {
      _toast(result.error ?? '追番失败，请稍后重试');
      return;
    }
    if (result.autoFillTriggered) {
      // 后端已为这部番启动自动补全。和网页端一致，用一次明确的提示框
      // 取代普通成功 Toast，避免用户错过「后台正在补全」这一信息。
      unawaited(_loadAutoFillDownloads(animeId));
      await showAppNotice(
        context,
        title: '已为你启动资源补全',
        message: result.autoFillMessage ?? '检测到当前资源有缺漏，后台已开始自动补全缺失剧集。',
        icon: M3EIcons.cloud_download_rounded,
      );
      return;
    }
    _toast('已加入「${picked.label}」');
  }

  /// 长按追番按钮：打开状态弹窗。
  Future<void> _changeFollowStatus() async {
    final animeId = _animeId;
    if (animeId == null || _followLoading) return;

    final scope = AppScope.of(context);
    if (!scope.auth.value.isLoggedIn) {
      _toast('请先登录后再追番');
      return;
    }

    final current = _followStatus;
    final picked = await _pickFollowStatus(current: current);
    if (picked == null || !mounted) return;

    // 弹窗里的「取消追番」用 dropped 作为哨兵值（它不在可选状态列表里）。
    if (picked == FollowStatus.dropped) {
      if (current == null) return;
      setState(() => _followLoading = true);
      final ok = await scope.api.unfollowAnime(animeId);
      if (!mounted) return;
      setState(() {
        _followLoading = false;
        if (ok) _followStatus = null;
      });
      _toast(ok ? '已取消追番' : '取消追番失败，请稍后重试');
      return;
    }
    if (picked == current) return;
    await _followWithStatus(picked);
  }

  /// 状态弹窗：只想看 / 在看 / 看过 / 搁置（「抛弃」不再作为标签，
  /// 取消追番就是取消追番，由 [FollowStatus.dropped] 哨兵表示）。
  Future<FollowStatus?> _pickFollowStatus({
    required FollowStatus? current,
  }) async {
    const selectable = [
      FollowStatus.wish,
      FollowStatus.watching,
      FollowStatus.watched,
      FollowStatus.onHold,
    ];
    return showAppSheet<FollowStatus>(
      context: context,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    Text(
                      '追番状态',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (current != null)
                      AppButton.icon(
                        style: M3EButtonStyle.text,
                        size: M3EButtonSize.xs,
                        onPressed: () =>
                            Navigator.of(sheetContext)
                                .pop(FollowStatus.dropped),
                        icon: const Icon(M3EIcons.close_rounded, size: 16),
                        label: const Text('取消追番'),
                        decoration: M3EButtonDecoration(
                          foregroundColor: WidgetStatePropertyAll(
                            theme.colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final status in selectable)
                AppListItem(
                  leading: Icon(
                    status == current
                        ? M3EIcons.radio_button_checked_rounded
                        : M3EIcons.radio_button_unchecked_rounded,
                    color: status == current
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  headline: status.label,
                  onTap: () => Navigator.of(sheetContext).pop(status),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 下载
  // ---------------------------------------------------------------------------

  /// 缓存选集：弹窗勾选集数，按偏好每集取一个片源
  ///
  /// ## 为什么不再是「缓存整季」一刀
  ///
  /// 番剧 124 集、每300 MB 起。用户经常只想补最近几集，或者先
  /// 一集看画质。整季一把梭 = 一4 GB 起步，反悔还得去下载中心逐集取消
  ///
  /// 默认全选：绝大多数情况用户就是要整季，这该是默认值而不是每次勾 12 个框
  ///
  /// 多片源不再「取第一个」（那是按服务端返回顺序瞎猜），改为
  /// **下载偏好**挑：最高清晰度 / 优先 1080p / 最小体+ 编码偏好
  Future<void> _downloadAll() async {
    final animeId = _animeId;
    if (animeId == null) return;
    if (_episodes.isEmpty) {
      _toast('这部番剧还没有可下载的剧集');
      return;
    }

    final scope = AppScope.of(context);
    final cachedEpisodes = scope.downloads.byId(animeId)?.episodes ?? const [];
    final cachedNumbers = <int>{
      for (final episode in cachedEpisodes)
        if (episode.hasVideo)
          if (AniLinkApi.episodeNumberFrom(episode.episodeTitle) != null)
            AniLinkApi.episodeNumberFrom(episode.episodeTitle)!,
    };
    final cachedIds = <String>{
      for (final episode in cachedEpisodes)
        if (episode.hasVideo) episode.videoId,
    };

    final preference = scope.settings.value.download;
    final selected = await showEpisodePickerSheet(
      context,
      preference: preference,
      options: [
        for (final group in _groups)
          EpisodePickOption(
            number: group.number,
            title: (group.title ?? '').isEmpty
                ? '第 ${group.number} 话'
                : group.title!,
            versions: group.items,
            cachedNumbers: cachedNumbers,
            cachedVideoIds: cachedIds,
          ),
      ],
    );
    if (selected == null || selected.isEmpty || !mounted) return;

    final title = _detail?.primaryTitle ?? widget.fallbackTitle ?? '番剧';
    unawaited(
      scope.downloadManager.cacheSelection(
        animeId: animeId,
        animeTitle: title,
        detail: _detail,
        allEpisodes: _episodes,
        selectedNumbers: selected,
        preference: preference,
      ),
    );

    if (!mounted) return;
    showAppSnackBar(
      context,
      message: '已加入下载队列（${selected.length} 集），可在「下载中心」查看进度',
      actionLabel: '去看看',
      onAction: () {
        if (!mounted) return;
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DownloadsPage()),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 评论（分页）
  // ---------------------------------------------------------------------------

  Future<void> _loadComments({bool force = false}) async {
    if (_commentsLoading) return;
    if (_commentsLoaded && !force) return;

    final subjectId = _subjectId;
    if (subjectId == null) return;

    setState(() {
      _commentsLoading = true;
      if (force) {
        _comments = const [];
        _commentTotal = 0;
        _commentHasMore = true;
        _commentsLoaded = false;
      }
    });

    final page = await AppScope.of(context).api.fetchSubjectCommentsPage(
      subjectId,
      limit: _commentPageSize,
      offset: 0,
    );
    if (!mounted) return;
    setState(() {
      _comments = page.items;
      _commentTotal = page.total;
      _commentHasMore = page.hasMore;
      _commentsLoading = false;
      _commentsLoaded = true;
    });
  }

  Future<void> _loadMoreComments() async {
    if (_commentsMoreLoading || !_commentHasMore) return;
    final subjectId = _subjectId;
    if (subjectId == null) return;

    setState(() => _commentsMoreLoading = true);
    final page = await AppScope.of(context).api.fetchSubjectCommentsPage(
      subjectId,
      limit: _commentPageSize,
      offset: _comments.length,
    );
    if (!mounted) return;
    setState(() {
      final seen = _comments.map((c) => c.id).toSet();
      _comments = [
        ..._comments,
        ...page.items.where((c) => !seen.contains(c.id)),
      ];
      _commentTotal = page.total;
      _commentHasMore = page.hasMore && page.items.isNotEmpty;
      _commentsMoreLoading = false;
    });
  }

  // ---------------------------------------------------------------------------
  // 播放
  // ---------------------------------------------------------------------------

  Future<void> _playFromStart() async {
    final target = _firstPlayable();
    if (target == null) {
      _toast('这部番剧在本地媒体库里还没有可播放的剧集');
      return;
    }
    await _openPlayer(target);
  }

  /// 悬浮按钮的播放入口：自动选好剧集，不弹版本/选集面板。
  ///
  /// 当前剧集以服务端续播记录的 videoId 为准；若它没有可用进度（未看过、
  /// 接近开头或已经看完），仍然播这一集，但从头开始。没有续播记录时
  /// 自动选第一集可播剧集。离线模式只选已经缓存了视频的剧集。
  Future<void> _continuePlay() async {
    final target = _continueTarget();
    if (target == null) {
      _toast('这部番剧在本地媒体库里还没有可播放的剧集');
      return;
    }
    await _openPlayer(target, startAt: _resumeFor(target));
  }

  EpisodeItem? _continueTarget() {
    final resume = _resume;
    final resumeId = resume?.videoId;
    if (resumeId != null) {
      for (final episode in _episodes) {
        if (episode.id != resumeId) continue;
        if (!_offline || _isCachedEpisode(episode)) return episode;
        break;
      }
    }
    return _firstPlayable();
  }

  bool _isCachedEpisode(EpisodeItem episode) {
    final cached = _cache;
    if (cached == null) return false;
    return cached.episodes.any(
      (entry) => entry.videoId == episode.id && entry.hasVideo,
    );
  }

  /// 离线模式下第一 = 第一个真的下下来了视频的剧集
  EpisodeItem? _firstPlayable() {
    if (_episodes.isEmpty) return null;
    if (!_offline) return _episodes.first;
    for (final episode in _episodes) {
      if (_isCachedEpisode(episode)) return episode;
    }
    return null;
  }

  Future<void> _openPlayer(EpisodeItem episode, {Duration? startAt}) async {
    final item = _toAnimeItem(episode);
    if (item == null) return;

    final cached = _offline
        ? _cache?.episodes.firstWhere(
            (e) => e.videoId == episode.id,
            orElse: () => const CachedEpisode(videoId: '', episodeTitle: ''),
          )
        : null;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerPage(
          item: item,
          startAt: startAt,
          offlineCache: _offline ? _cache : null,
          // 离线播放：把本地路径交给播放器，它就不会再去请求流地址
          localVideoPath: cached?.hasVideo == true ? cached!.videoPath : null,
          localDanmakuPath: cached?.danmakuPath,
          localSubtitlePaths: cached?.subtitlePaths ?? const [],
        ),
      ),
    );
    if (mounted && !_offline) unawaited(_load());
  }

  AnimeItem? _toAnimeItem(EpisodeItem episode) {
    final detail = _detail;
    final animeId = _animeId;
    return AnimeItem(
      id: episode.id,
      name: episode.fileName ?? episode.episodeTitle,
      animeId: animeId,
      animeTitle: detail?.primaryTitle ?? episode.animeTitle,
      episodeTitle: episode.episodeTitle,
      episodeId: episode.episodeId,
      duration: episode.duration,
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    showAppSnackBar(context, message: message);
  }

  /// Bamgumi / 外部资料库打开链接
  ///
  /// 之前这里只弹了个 SnackBar URL 打印出来——等于「链接点了无效」
  /// 现在真的交给系统浏览器（`url_launcher`），失败时提示原因
  Future<void> _openExternal(String? url, {String? label}) async {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) return;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      _toast('链接格式不正确');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _toast('没有可打开该链接的应用');
    } on Object catch (error) {
      _toast('打开链接失败：$error');
    }
  }

  String? get _subjectId {
    final url = _detail?.bangumiUrl;
    if (url == null) return null;
    final match = RegExp(r'/subject/(\d+)').firstMatch(url);
    return match?.group(1);
  }

  bool get _hasComments => _subjectId != null && !_offline;

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // 详情页不AppBar：头部信息卡自己带返回按钮，页面顶部
    // 通栏的模糊封面，加一AppBar 会把它劈成两半
    //
    // 状态栏样式必须显式给「浅色图标」：头部是一张压了暗遮罩的模糊封
    // （见 `forceDarkScrim`），浅色主题下如果沿用系统默认的深色图标
    // 时间/电量会直接消失在暗背景里。高斯模糊一直铺到屏幕最顶端
    // 正是为了让状态栏区域也属于这张图，而不是一条色带
    final theme = Theme.of(context);
    final continueTarget = !_loading && _detail != null
        ? _continueTarget()
        : null;
    final settings = AppScope.of(context).settings.value;
    final showWatchedLoading =
        _bangumiWatchedLoading &&
        settings.showBangumiWatchedLoading &&
        !_loading &&
        _error == null;
    final scaffold = Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: _loading
                // 加载*不是**纯骨架：不画头部的话，Hero 在这一帧就不存在，
                // 从列表进来的共享元素转场会直接失效
                ? _buildLoadingShell(context)
                : _error != null && _detail == null
                ? _buildError(context)
                : AppRefreshIndicator(
                    onRefresh: _load,
                    child: _buildContent(context),
                  ),
          ),
          if (showWatchedLoading)
            Positioned(
              left: 16,
              bottom: 16 + MediaQuery.paddingOf(context).bottom,
              child: const BangumiWatchedLoadingChip(),
            ),
        ],
      ),
      floatingActionButton: continueTarget == null
          ? null
          : _buildContinueFab(context, continueTarget),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
    return ValueListenableBuilder<double>(
      valueListenable: _headerProgress,
      child: scaffold,
      builder: (context, pinned, child) {
        // 头部模糊封面是暗底，始终用浅色状态栏图标；固定栏浮上来后
        // 浅色主题下变成浅底，需要切回深色图标，否则时间电量会消失。
        final darkIcons = pinned > 0.5 && theme.brightness == Brightness.light;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: darkIcons
                ? Brightness.dark
                : Brightness.light,
            statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
          ),
          child: child!,
        );
      },
    );
  }

  Widget _buildContinueFab(BuildContext context, EpisodeItem target) {
    final hasResume = _resumeFor(target) != null;
    final label = hasResume ? '继续播放' : (_offline ? '离线播放' : '开始观看');
    return M3ETooltip(
      message: hasResume ? '继续播放当前剧集' : '从头开始播放',
      child: AppExtendedFab(
        label: label,
        onPressed: () => unawaited(_continuePlay()),
        icon: const Icon(M3EIcons.play_arrow_rounded, size: 22),
        size: M3EExtendedFabSize.small,
        color: M3EFabColor.primary,
        elevation: 4,
      ),
    );
  }

  /// 加载中的首屏：用上一级带来的封面与标题先把头部画出来
  ///
  /// 两件事同时发生：
  /// 1. **Hero 就位** —转场有终点，封面会从列表「长」到详情页头部；
  /// 2. **标题立即可读** —用户点进来的瞬间就知道点对了，不必等接口
  ///
  /// 下面的选集/简介位置留给骨架条，等数据到了原地替换
  Widget _buildLoadingShell(BuildContext context) {
    final theme = Theme.of(context);
    final cover = widget.fallbackCoverUrl;
    final title = widget.fallbackTitle;
    final topInset = MediaQuery.paddingOf(context).top;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Stack(
          children: [
            Positioned.fill(
              child: BlurredBackdrop(
                imageUrl: cover,
                blur: 1.0,
                forceDarkScrim: true,
                fadeBottom: false,
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTopActions(theme),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildPoster(cover),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 6),
                            Text(
                              title ?? '',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 19,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                shadows: [
                                  Shadow(color: Colors.black54, blurRadius: 8),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            const _HeaderSkeletonLine(width: 120),
                            const SizedBox(height: 8),
                            const _HeaderSkeletonLine(width: 88),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: AppProgressIndicator.circular(
              strokeWidth: 2.2,
              showTrack: false,
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    final detail = _detail!;
    final theme = Theme.of(context);
    final cover = detail.imageUrl;
    final settings = AppScope.of(context).settings.value;
    final size = windowSizeOf(context);

    // ---- 平板双栏 ----
    //
    // 840dp 起左右分栏：左栏固定放「海+ 信息 + 播放/追番」，
    // 右栏放「选集 + 简+ 标签 + …」
    //
    // 为什么这样分：详情页的信息是**两层**的——上层是「这部番是什么
    // （海报、标题、评分、简介），下层是「我要看哪一集」。手机上只能
    // 上下堆叠，滚到选集时上面的信息就看不见了；平板上左右并排，
    // 用户可以一边看简介一边挑集，两件事互不遮挡
    //
    // 左栏单独可滚（长简长标签列表不会溢出），右栏独立滚
    // 评论分页仍然[_scroll] 驱动——它绑在右栏上
    if (size.useTwoPane) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: (MediaQuery.sizeOf(context).width * 0.36).clamp(
              340.0,
              460.0,
            ),
            child: _buildLeftPane(theme, detail, cover),
          ),
          AppDivider(
            axis: M3EDividerAxis.vertical,
            thickness: 1,
            color: theme.dividerColor,
          ),
          Expanded(
            child: _swipeableSection(
              CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // 右栏是独立滚动区，没AppBar 帮它避让状态栏
                  // 这里手动补一段顶部留白，否则 Tab 会压在时电量上
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: MediaQuery.paddingOf(context).top + 10,
                    ),
                  ),
                  ..._contentSlivers(theme, detail, settings),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Stack(
      children: [
        _swipeableSection(
          CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // 头部（模糊背+ 海报 + 信息）与操作按钮（播追番*共用同一
              // 背景**：分成两sliver 时，背景会在头部底边被硬切一刀
              // 看起来像画了根分割线。合并后渐隐在按钮行下面自然淡出
              SliverToBoxAdapter(
                child: _buildHeaderStack(theme, detail, cover),
              ),
              ..._contentSlivers(theme, detail, settings),
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _buildPinnedHeader(theme, detail),
        ),
      ],
    );
  }

  /// 顶部的返/ 首页 / Bangumi 按钮行
  ///
  /// 单栏头部与平板左栏用的是同一行，抽出来避免两处各写一遍—
  /// 加载中的首屏也要它，三处的按钮顺序和圆钮尺寸必须一致，
  /// 否则「加载中」和「加载完」之间会看到按钮跳一下
  Widget _buildTopActions(ThemeData theme, {Color color = Colors.white}) {
    final bangumiUrl = _detail?.bangumiUrl;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _topIcon(
          M3EIcons.arrow_back_rounded,
          '返回',
          () => Navigator.of(context).maybePop(),
          color: color,
        ),
        _topIcon(
          M3EIcons.home_outlined,
          '回到首页',
          () => popToHome(context),
          color: color,
        ),
        const Spacer(),
        if (_offline)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _offlineBadge(theme),
          ),
        if (bangumiUrl != null && !_offline)
          _topIcon(
            M3EIcons.open_in_new_rounded,
            '在 Bangumi 打开',
            () => unawaited(_openExternal(bangumiUrl, label: 'Bangumi')),
            color: color,
          ),
      ],
    );
  }

  /// 下滑后浮在页面顶部的固定栏：标题 + 分段 Tab + 磨砂玻璃底。
  ///
  /// 不占用滚动流高度：它叠在内容之上，随着头部离开视口淡入；滚回顶部
  /// 时淡出。这样首屏仍然只有模糊封面 + 海报 + 信息，不会多出一条空栏。
  Widget _buildPinnedHeader(ThemeData theme, AnimeDetail detail) {
    final topInset = MediaQuery.paddingOf(context).top;
    final tabHeight = _offline ? 0.0 : 48.0;
    return ValueListenableBuilder<double>(
      valueListenable: _headerProgress,
      builder: (context, progress, _) {
        if (progress <= 0.001) return const SizedBox.shrink();
        final scheme = theme.colorScheme;
        return IgnorePointer(
          ignoring: progress < 0.5,
          child: Opacity(
            opacity: progress,
            child: ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.84),
                    border: Border(
                      bottom: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  child: SizedBox(
                    height: topInset + AppTopBarSpec.height + tabHeight,
                    child: Column(
                      children: [
                        SizedBox(height: topInset),
                        SizedBox(
                          height: AppTopBarSpec.height,
                          child: _buildPinnedAppBar(theme, detail),
                        ),
                        if (!_offline)
                          SizedBox(
                            height: 48,
                            child: _buildSectionTabs(pinned: true),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPinnedAppBar(ThemeData theme, AnimeDetail detail) {
    final scheme = theme.colorScheme;
    final bangumiUrl = _detail?.bangumiUrl;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          _topIcon(
            M3EIcons.arrow_back_rounded,
            '返回',
            () => Navigator.of(context).maybePop(),
            color: scheme.onSurface,
          ),
          _topIcon(
            M3EIcons.home_outlined,
            '回到首页',
            () => popToHome(context),
            color: scheme.onSurface,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              detail.primaryTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTopBarSpec.titleStyle(theme),
            ),
          ),
          if (bangumiUrl != null && !_offline)
            _topIcon(
              M3EIcons.open_in_new_rounded,
              '在 Bangumi 打开',
              () => unawaited(_openExternal(bangumiUrl, label: 'Bangumi')),
              color: scheme.onSurface,
            ),
        ],
      ),
    );
  }

  ///
  /// [GestureDetector] 的横向拖拽而不`TabBarView`：这一页的内容
  /// 一`CustomScrollView`（分+ 简+ 标签 + 制作信息全在同一
  /// 滚动流里），`TabBarView` 就得把整条流拆成两个独立滚动区，
  /// 评论区的「滚到底加载更多」也会跟着碎掉
  ///
  /// 横向手势与纵向滚动天然不冲突（方向不同），所以这样包一层是安全的：
  /// 往下滚不受影响，往左滑才切 Tab
  Widget _swipeableSection(Widget child) {
    if (_offline) return child;
    return GestureDetector(
      // 只认「滑出去」不认「按住移动」：阈值要够高
      // 手指横向划着看海报时不会误切 Tab
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 260) return;
        // 往左滑（负速度）→ 下一Tab
        _goSection(velocity < 0 ? _sectionTab + 1 : _sectionTab - 1);
      },
      child: child,
    );
  }

  /// 内容sliver（双栏时只放右栏，单栏时接在头部之后）
  List<Widget> _contentSlivers(
    ThemeData theme,
    AnimeDetail detail,
    AppSettings settings,
  ) {
    return [
      SliverToBoxAdapter(child: _buildSectionTabs()),
      if (_sectionTab == 0) ...[
        if (_autoFillDownloads.isNotEmpty)
          SliverToBoxAdapter(child: _buildAutoFillButton(theme)),
        if (_episodes.isNotEmpty)
          SliverToBoxAdapter(child: _buildEpisodeStrip(theme))
        else
          SliverToBoxAdapter(child: _buildNoEpisodes(theme)),
        if (detail.summary != null)
          SliverToBoxAdapter(child: _buildSummary(theme, detail)),
        if (detail.tags.isNotEmpty)
          SliverToBoxAdapter(child: _buildTags(theme, detail)),
        // 预告片与相关作品**只在在线时展*
        //
        // 它们的缩略图与点击目标都在服务端：离线时缩略图全是灰色占位，
        // 点开是一个打不开的外链或一个加载不出来的详情页。留一
        // 「看得见、用不了」的灰块，比不展示更糟
        if (!_offline && detail.trailers.isNotEmpty)
          SliverToBoxAdapter(child: _buildTrailers(theme, detail)),
        if (detail.metadata.isNotEmpty)
          SliverToBoxAdapter(child: _buildMetadata(theme, detail)),
        if (!_offline && detail.relateds.isNotEmpty)
          SliverToBoxAdapter(child: _buildRelated(theme, detail)),
        if (detail.onlineDatabases.isNotEmpty)
          SliverToBoxAdapter(child: _buildExternalLinks(theme, detail)),
      ] else
        // 评论区直接铺进页面的滚动流（不再套固定高度的框）
        // 「加载更多」按钮才能真正滚到屏幕里
        SliverToBoxAdapter(child: _buildComments(theme)),
      SliverToBoxAdapter(
        child: SizedBox(height: _continueTarget() != null ? 104 : 32),
      ),
    ];
  }

  /// 平板左栏：模糊背+ 海报 + 信息 + 操作按钮，独立滚动
  ///
  /// 顶部的返首页/Bangumi 按钮**留在这一栏里**而不是做成全局 AppBar
  /// 双栏时它们属于「这一部番的操作」，跟左栏内容一起滚走更自然
  /// 也让右栏保持通栏（选集/评论需要宽度）
  Widget _buildLeftPane(ThemeData theme, AnimeDetail detail, String? cover) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        Positioned.fill(
          child: BlurredBackdrop(
            imageUrl: cover,
            blur: 1.0,
            // 左栏是「图上压白字」，需要暗底
            forceDarkScrim: true,
            // 左栏是通高的侧栏，内容在它内部独立滚动
            // 不需要向页面背景色渐隐——渐隐会在栏底留一条浅色边
            // 看起来像栏被截断了
            fadeBottom: false,
          ),
        ),
        Column(
          children: [
            // 工具按钮行
            Padding(
              padding: EdgeInsets.fromLTRB(4, topInset + 4, 4, 0),
              child: _buildTopActions(theme),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 海报放大一些：左栏比手机宽16dp 会显得小气
                    _buildPoster(cover, width: 150, height: 225),
                    const SizedBox(height: 14),
                    _buildInfo(theme, detail),
                    const SizedBox(height: 16),
                    _buildActionRow(theme),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---- 头部 ----

  /// 头部整块：模糊背+ 信息+ 操作按钮*共用一层背*
  ///
  /// ## 为什么合成一Stack，而不是两sliver 各画各的
  ///
  /// 之前`_buildHero`（自BlurredBackdrop）与 `_buildActionRow`
  /// 两个 sliver。背景层只覆盖信息卡那一块，到按钮行*突然结束**
  /// 在明亮的封面底色上形成一条齐整的横向色差边——用户会以为
  /// 画了`Divider`
  ///
  /// 现在背景铺满「信息卡 + 按钮行」的整个高度，渐隐在按钮下方
  /// 才收尾，与页面背景同色，看不出边界
  Widget _buildHeaderStack(ThemeData theme, AnimeDetail detail, String? cover) {
    final topInset = MediaQuery.of(context).padding.top;

    return Stack(
      key: _headerKey,
      children: [
        Positioned.fill(
          child: BlurredBackdrop(
            imageUrl: cover,
            // 1.0 而不是之前的 28/30：sigma 由容器短边算出（见组件注释）
            blur: 1.0,
            // 头部压的*白字**（标评分/连载信息），必须压在暗底上
            // 不强制的话浅色主题会压白，白字直接消失
            forceDarkScrim: true,
          ),
        ),

        // 内容列：信息操作按钮。Padding 让按钮行与信息卡之间
        // 保持原间距，但两者都压在同一个背景上
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 50, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPoster(cover),
                  const SizedBox(width: 14),
                  Expanded(child: _buildInfo(theme, detail)),
                ],
              ),
            ),
            _buildActionRow(theme),
            // 底部留白：让渐隐平尾"部分有空间展开
            // 否则按钮行紧贴背景边缘，又会出现一条硬边
            const SizedBox(height: 8),
          ],
        ),

        // 工具按钮：返/ 回首/ Bangumi 打开
        // 分享按钮已移除（用户明确不要）
        Positioned(
          top: topInset + 4,
          left: 4,
          right: 4,
          child: _buildTopActions(theme),
        ),
      ],
    );
  }

  Widget _offlineBadge(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            M3EIcons.download_done_rounded,
            size: 12,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 4),
          Text(
            '离线',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoster(
    String? cover, {
    double width = 116,
    double height = 174,
  }) {
    final poster = ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            cover == null
                ? ColoredBox(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                  )
                : RemoteImage(url: cover, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x44000000)],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final tag = widget.heroTag;
    if (tag == null || _offline) return poster;
    return Hero(tag: tag, child: poster);
  }

  Widget _buildInfo(ThemeData theme, AnimeDetail detail) {
    final season = detail.metaValue('放送开始');
    final totalEpisodes = detail.metaValue('话数');
    final progress = _episodes.isNotEmpty && totalEpisodes != null
        ? '连载中 ${_groups.length.toString().padLeft(2, '0')} · 共 $totalEpisodes 话'
        : (totalEpisodes != null ? '共 $totalEpisodes 话' : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          detail.primaryTitle,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 19,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
          ),
        ),
        const SizedBox(height: 9),
        if (season != null)
          Container(
            margin: const EdgeInsets.only(bottom: 7),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.30),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
            ),
            child: Text(
              season,
              style: const TextStyle(fontSize: 11.5, color: Colors.white),
            ),
          ),
        if (progress != null)
          Text(
            progress,
            style: TextStyle(
              fontSize: 11.5,
              color: Colors.white.withValues(alpha: 0.86),
              shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
            ),
          ),
        if (detail.typeDescription != null) ...[
          const SizedBox(height: 5),
          Text(
            detail.typeDescription!,
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.70),
              shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
            ),
          ),
        ],
        const SizedBox(height: 11),
        _buildRatingRow(theme, detail),
      ],
    );
  }

  Widget _buildRatingRow(ThemeData theme, AnimeDetail detail) {
    final rating = detail.rating;
    if (rating == null || rating <= 0) {
      return Text(
        '暂无评分',
        style: TextStyle(
          fontSize: 12,
          color: Colors.white.withValues(alpha: 0.62),
          shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
        ),
      );
    }

    final stars = rating / 2;
    final votes = detail.metaValue('评分人数');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(
            fontSize: 26,
            height: 1,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary,
            // 头部压在暗色模糊封面上，浅色柔光阴影比黑色硬阴影更干净。
            shadows: [
              Shadow(
                color: Colors.white.withValues(alpha: 0.55),
                blurRadius: 10,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(
                      stars >= i
                          ? M3EIcons.star_rounded
                          : (stars >= i - 0.5
                                ? M3EIcons.star_half_rounded
                                : M3EIcons.star_border_rounded),
                      size: 14,
                      color: const Color(0xFFFBBF24),
                    ),
                ],
              ),
              if (votes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '$votes 人评分',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white70,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 顶部工具按钮：只画图标本身，不再套深色圆底（参考图四）。
  Widget _topIcon(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    Color color = Colors.white,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: AppIconButton(
        variant: M3EIconButtonVariant.standard,
        onPressed: onTap,
        icon: Icon(icon, size: AppTopBarSpec.iconSize, color: color),
        tooltip: tooltip,
        decoration: M3EIconButtonDecoration(
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          foregroundColor: WidgetStatePropertyAll(color),
        ),
      ),
    );
  }

  // ---- 追番 + 播放 ----

  Widget _buildActionRow(ThemeData theme) {
    final target = _continueTarget();
    final hasResume = target != null && _resumeFor(target) != null;
    final follow = _followStatus;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (hasResume && !_offline) ...[
                AppButton.outlined(
                  onPressed: () => unawaited(_playFromStart()),
                  decoration: M3EButtonDecoration(
                    minimumSize: const Size(0, 44),
                    // 压在模糊封面背景上，用半透明 + 白字保证可读性
                    foregroundColor: const WidgetStatePropertyAll(Colors.white),
                    backgroundColor: WidgetStatePropertyAll(
                      Colors.black.withValues(alpha: 0.30),
                    ),
                    side: WidgetStatePropertyAll(
                      BorderSide(color: Colors.white.withValues(alpha: 0.34)),
                    ),
                  ),
                  child: const Text('从头', style: TextStyle(fontSize: 13)),
                ),
                const SizedBox(width: 8),
              ],
              // 播放主入口已移到右下角悬浮按钮；这里只保留追番/下载入口
              Expanded(
                child: _offline
                    ? AppButton.icon(
                        style: M3EButtonStyle.outlined,
                        onPressed: () => unawaited(
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const DownloadsPage(),
                            ),
                          ),
                        ),
                        icon: const Icon(M3EIcons.folder_rounded, size: 18),
                        label: const Text(
                          '下载中心',
                          style: TextStyle(fontSize: 13),
                        ),
                        decoration: M3EButtonDecoration(
                          minimumSize: const Size(0, 44),
                          foregroundColor: const WidgetStatePropertyAll(
                            Colors.white,
                          ),
                          backgroundColor: WidgetStatePropertyAll(
                            Colors.black.withValues(alpha: 0.30),
                          ),
                          side: WidgetStatePropertyAll(
                            BorderSide(
                              color: Colors.white.withValues(alpha: 0.34),
                            ),
                          ),
                        ),
                      )
                    : _followButton(theme, follow),
              ),
            ],
          ),
          if (!_offline)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text(
                '长按追番 / 取消追番可修改追番详细状态',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.78),
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _followButton(ThemeData theme, FollowStatus? status) {
    final active = status != null;
    return SizedBox(
      height: 44,
      child: AppButton.icon(
        style: M3EButtonStyle.outlined,
        onPressed: _followLoading ? null : () => unawaited(_toggleFollow()),
        // 长按进入状态弹窗；单点仍是二元切换。
        onLongPress: _followLoading
            ? null
            : () => unawaited(_changeFollowStatus()),
        icon: _followLoading
            ? const SizedBox(
                width: 15,
                height: 15,
                child: AppProgressIndicator.circular(
                  strokeWidth: 1.8,
                  showTrack: false,
                ),
              )
            : Icon(
                active
                    ? M3EIcons.bookmark_rounded
                    : M3EIcons.bookmark_outline_rounded,
                size: 18,
              ),
        // 二元状态：只显示「追番」/「取消追番」，不再把状态当作标签。
        label: Text(
          active ? '取消追番' : '追番',
          style: const TextStyle(fontSize: 13),
        ),
        decoration: M3EButtonDecoration(
          // 压在同一层模糊背景上，用主题+ 半透明底保证可见性
          foregroundColor: WidgetStatePropertyAll(
            active ? theme.colorScheme.primary : Colors.white,
          ),
          backgroundColor: WidgetStatePropertyAll(
            active
                ? theme.colorScheme.primary.withValues(alpha: 0.14)
                : Colors.black.withValues(alpha: 0.30),
          ),
          side: WidgetStatePropertyAll(
            BorderSide(
              color: active
                  ? theme.colorScheme.primary
                  : Colors.white.withValues(alpha: 0.34),
              width: active ? 1.4 : 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(0, 44),
        ),
      ),
    );
  }

  // ---- 选集（横向缩略图----

  /// 自动补全下载入口：只有后端确实存在进行中的自动补全任务时才显示。
  Widget _buildAutoFillButton(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AppButton.icon(
          style: M3EButtonStyle.tonal,
          onPressed: () => unawaited(_showAutoFillDialog()),
          icon: const Icon(M3EIcons.cloud_download_rounded, size: 18),
          label: Text('自动补全下载中 · ${_autoFillDownloads.length} 项 · 查看进度'),
        ),
      ),
    );
  }

  Future<void> _showAutoFillDialog() async {
    final animeId = _animeId;
    if (animeId == null) return;
    final api = AppScope.of(context).api;
    await showAppCustomDialog<void>(
      context: context,
      title: '自动补全进度',
      content: _AutoFillProgressDialog(
        animeId: animeId,
        initialItems: _autoFillDownloads,
        api: api,
      ),
      actions: [
        Builder(
          builder: (dialogContext) => AppButton.text(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ),
      ],
    );
    if (mounted) unawaited(_loadAutoFillDownloads(animeId));
  }

  Widget _buildEpisodeStrip(ThemeData theme) {
    final groups = _groups;
    final cover = _detail?.imageUrl;
    final scope = AppScope.of(context);
    final manager = scope.downloadManager;

    return ListenableBuilder(
      // 订阅缓存索引与下载活动集：下完一正在下一集，
      // 选集卡片上的角标要立刻跟着变
      listenable: Listenable.merge([
        scope.downloads,
        manager.activeVideoIds,
        manager.jobs,
      ]),
      builder: (context, _) {
        final cachedIds = _offline
            ? (_cache?.episodes
                      .where((e) => e.hasVideo)
                      .map((e) => e.videoId)
                      .toSet() ??
                  const <String>{})
            : ((_animeId == null
                      ? null
                      : scope.downloads
                            .byId(_animeId!)
                            ?.episodes
                            .where((e) => e.hasVideo)
                            .map((e) => e.videoId)
                            .toSet()) ??
                  const <String>{});

        // 已缓存集数按**剧集**统计，不是按视频文件
        // 一集有多个片源时，按文件数算会得出「已缓存 11/9」这种荒谬数字
        final cachedGroups = groups
            .where((g) => g.items.any((e) => cachedIds.contains(e.id)))
            .length;

        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                child: Row(
                  children: [
                    Icon(
                      M3EIcons.grid_view_rounded,
                      size: 17,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '选集',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (cachedGroups > 0)
                      Text(
                        '已缓存 $cachedGroups/${groups.length}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    const Spacer(),
                    _buildEpisodeViewToggle(theme),
                    const SizedBox(width: 4),
                    Text(
                      '共 ${groups.length} 集',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (!_offline)
                      AppIconButton(
                        variant: M3EIconButtonVariant.standard,
                        onPressed: () => unawaited(_downloadAll()),
                        icon: const Icon(M3EIcons.download_rounded, size: 19),
                        tooltip: '缓存整部番剧',
                      ),
                  ],
                ),
              ),
              if (_episodeViewMode == _EpisodeViewMode.cards)
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: groups.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      final downloaded = group.items.any(
                        (e) => cachedIds.contains(e.id),
                      );
                      final downloading = group.items.any(
                        (e) => manager.isEpisodeDownloading(e.id),
                      );
                      return _EpisodeCard(
                        group: group,
                        cover: cover,
                        watched: _bangumiWatchedNumbers.contains(group.number),
                        current:
                            _currentEpisodeId != null &&
                            group.items.any((e) => e.id == _currentEpisodeId),
                        downloaded: downloaded,
                        downloading: downloading,
                        onTap: () => unawaited(_onEpisodeTap(group)),
                        // 长按单集下载：不用点进版本选择面板再找按钮
                        // 也不占卡片上宝贵的视觉空间
                        onLongPress: _offline || downloaded
                            ? null
                            : () => unawaited(_downloadGroup(group)),
                      );
                    },
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 62,
                          mainAxisExtent: 54,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: groups.length,
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      final downloaded = group.items.any(
                        (e) => cachedIds.contains(e.id),
                      );
                      final downloading = group.items.any(
                        (e) => manager.isEpisodeDownloading(e.id),
                      );
                      return _EpisodeGridTile(
                        group: group,
                        watched: _bangumiWatchedNumbers.contains(group.number),
                        current:
                            _currentEpisodeId != null &&
                            group.items.any((e) => e.id == _currentEpisodeId),
                        downloaded: downloaded,
                        downloading: downloading,
                        onTap: () => unawaited(_onEpisodeTap(group)),
                        onLongPress: _offline || downloaded
                            ? null
                            : () => unawaited(_downloadGroup(group)),
                      );
                    },
                  ),
                ),
              if (!_offline)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                  child: Text(
                    '长按某一集可单独缓存（含该集弹幕与字幕）',
                    style: TextStyle(
                      fontSize: 10,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEpisodeViewToggle(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildEpisodeViewButton(
            theme,
            icon: M3EIcons.view_carousel_rounded,
            tooltip: '卡片视图',
            selected: _episodeViewMode == _EpisodeViewMode.cards,
            onTap: () =>
                setState(() => _episodeViewMode = _EpisodeViewMode.cards),
          ),
          _buildEpisodeViewButton(
            theme,
            icon: M3EIcons.grid_view_rounded,
            tooltip: '网格视图',
            selected: _episodeViewMode == _EpisodeViewMode.grid,
            onTap: () =>
                setState(() => _episodeViewMode = _EpisodeViewMode.grid),
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodeViewButton(
    ThemeData theme, {
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = theme.colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 30,
              height: 28,
              child: Icon(
                icon,
                size: 17,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 只缓存某一集（连同它的弹幕与字幕）
  ///
  /// 一集有多个版本时，先让用户选版本——不同版本体积差别可能几倍
  Future<void> _downloadGroup(_EpisodeGroup group) async {
    final animeId = _animeId;
    if (animeId == null) return;

    final EpisodeItem episode;
    if (group.items.length == 1) {
      episode = group.items.first;
    } else {
      final picked = await _pickVersion(group);
      if (picked == null || !mounted) return;
      episode = picked;
    }

    final scope = AppScope.of(context);
    unawaited(
      scope.downloadManager.cacheEpisode(
        animeId: animeId,
        animeTitle: _detail?.primaryTitle ?? widget.fallbackTitle ?? '番剧',
        episode: episode,
        detail: _detail,
      ),
    );
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: '第 ${group.number} 话已加入下载队列',
      duration: const Duration(milliseconds: 1600),
    );
  }

  // ---- 标签 ----

  Widget _buildTags(ThemeData theme, AnimeDetail detail) {
    return _sectionBlock(
      theme,
      title: '标签',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in detail.tags.take(20))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Text(
                  tag.count > 0 ? '${tag.name} ${tag.count}' : tag.name,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---- Tab ----

  /// Tab 指示器用**下划*（Material secondary 样式），不用胶囊
  ///
  /// 上一版是一26×2.5 的小矩形悬在文字下方正中，既不像 Tab 也不
  /// Chip。Material 规范里文本型 Tab 的指示器是「与标签文字等宽、贴底
  /// 2dp 高」的下划线，这里照这个做
  Widget _buildSectionTabs({bool pinned = false}) {
    // 离线时评论区不可用，只剩一Tab，MD3 TabBar 在单 Tab
    // 既没有切换意义也占高度——直接不画
    if (_offline) return const SizedBox.shrink();

    return Padding(
      padding: pinned ? EdgeInsets.zero : const EdgeInsets.fromLTRB(4, 4, 4, 0),
      // 两个 Tab 均分宽度（AppTabs 默认 fill）；内容由 [_sectionTab] 驱动，
      // 与下面的自定义滚动流共用一条滚动轴。
      child: AppTabs(
        tabs: const [
          AppTab(label: '分集'),
          AppTab(label: '评论区'),
        ],
        selectedIndex: _sectionTab,
        onTabSelected: _goSection,
      ),
    );
  }

  // ---- 分集 ----

  /// 按真实集数聚合：同一集有多个规格080p/720p）时合成一行
  ///
  /// ## 集名Bangumi 的剧集表为准
  ///
  /// 服务`episodes` 表里`episodeTitle` *媒体文件匹配到的弹幕库集*
  /// 质量和完整度参差不齐：实测同一部番里，1 集可能只有「第1话
  /// 三个字，2 集却是「第2驹絽现身！！／七大不可思议与深夜委託／
  /// 救世主小绽」——卡片上就是「第1话」和一大串标题混排，看起来像取错了
  ///
  /// `raw-json` 里的 `bangumi.episodes` Bangumi 整理过的剧集表，
  /// 每集都有规范标题（网页端 `EpisodeListSection` 用的就是它）
  /// 所以这里以它为主，本地文件名为辅
  List<_EpisodeGroup> get _groups {
    // Bangumi 剧集表：集号 标题 / 播出日期
    final remoteTitles = <String, String>{};
    final remoteDates = <String, String>{};
    for (final episode in _detail?.episodes ?? const <RemoteEpisode>[]) {
      final number = episode.episodeNumber.trim();
      if (number.isEmpty) continue;
      final title = episode.title.trim();
      if (title.isNotEmpty) remoteTitles[number] = title;
      final air = episode.airDate;
      if (air != null) {
        remoteDates[number] = '${air.month}/${air.day}';
      }
    }

    final map = <int, List<EpisodeItem>>{};
    for (final episode in _episodes) {
      final number = AniLinkApi.episodeNumberFrom(episode.episodeTitle) ?? 0;
      map.putIfAbsent(number, () => []).add(episode);
    }
    final numbers = map.keys.toList()..sort();

    final groups = <_EpisodeGroup>[];
    for (final number in numbers) {
      final items = map[number]!;
      // 优先 Bangumi 标题；没有就退回本地文件名的集名
      final raw = remoteTitles['$number'] ?? items.first.episodeTitle;
      // 「第2驹絽现身！！」→「驹絽现身！！」
      // 卡片上已经用大字显示集号了，标题里再带一次「第N话」是重复信息
      // 只有集号没有标题时（「第1话」），剥完是空串，卡片会自己
      // 回落成「第 N 话」，两集就都是同一个格式了
      groups.add(
        _EpisodeGroup(
          number: number,
          items: items,
          title: _stripEpisodePrefix(raw),
          airDate: remoteDates['$number'],
        ),
      );
    }
    return groups;
  }

  /// 「第2驹絽现身！！」→「驹絽现身！！」；没有前缀就原样返回
  static String _stripEpisodePrefix(String title) {
    final stripped = title.replaceFirst(RegExp(r'^第\s*\d+\s*[话話集]\s*'), '');
    return stripped.trim();
  }

  String? get _currentEpisodeId => _resume?.videoId;

  Future<void> _onEpisodeTap(_EpisodeGroup group) async {
    if (group.items.length == 1) {
      await _openPlayer(
        group.items.first,
        startAt: _resumeFor(group.items.first),
      );
      return;
    }

    final picked = await _pickVersion(group);
    if (picked != null) {
      await _openPlayer(picked, startAt: _resumeFor(picked));
    }
  }

  /// 一集有多个视频文件时，让用户选一个版本
  ///
  /// 抽成独立方法是因为它现在有两个调用方：播放（点卡片）
  /// 单集下载（长按卡片）。两处要的是同一个面板
  Future<EpisodeItem?> _pickVersion(_EpisodeGroup group) {
    return showAppSheet<EpisodeItem>(
      context: context,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '选择版本 · 第 ${group.number} 话',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '同一集有 ${group.items.length} 个视频文件',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              for (final item in group.items)
                AppListItem(
                  leading: Icon(
                    M3EIcons.movie_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  headline: item.fileName ?? item.episodeTitle,
                  supportingText: _versionDetail(item),
                  onTap: () => Navigator.of(sheetContext).pop(item),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// 这一集是否有可续播的播放历史；没有则返回 null（从头开始）。
  Duration? _resumeFor(EpisodeItem episode) {
    final resume = _resume;
    if (resume == null || resume.videoId != episode.id) return null;
    if (resume.progressSeconds <= 5) return null;
    final total = resume.durationSeconds;
    if (total > 0 && resume.progressSeconds >= total - 8) return null;
    return Duration(seconds: resume.progressSeconds);
  }

  String? _versionDetail(EpisodeItem item) {
    final parts = <String>[];
    if (item.width != null && item.height != null) {
      parts.add('${item.width}x${item.height}');
    }
    if (item.videoCodec != null) parts.add(item.videoCodec!.toUpperCase());
    return parts.isEmpty ? null : parts.join(' · ');
  }

  // ---- 评论 ----

  Widget _buildComments(ThemeData theme) {
    if (!_hasComments) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(
          _offline ? '离线模式下不展示在线评论' : '该番剧没有关联 Bangumi 条目',
          style: TextStyle(
            fontSize: 12.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    // 交给外层滚动：评论列表跟着页面一起滚，不再套固定高度
    // `shrinkWrap` 让它在页面里自然撑开，避免「页面滚 + 内层滚」两层滚动条
    return CommentTab(
      comments: _comments,
      mode: CommentMode.subject,
      loading: _commentsLoading,
      hasMore: _commentHasMore,
      loadingMore: _commentsMoreLoading,
      total: _commentTotal,
      onLoadMore: () => unawaited(_loadMoreComments()),
      onRefresh: () => unawaited(_loadComments(force: true)),
      embedded: true,
    );
  }

  // ---- 其余信息----

  Widget _buildNoEpisodes(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Text(
        _bgmMode ? '该条目尚未收录片源' : '这部番剧在本地媒体库里暂无剧集',
        style: TextStyle(
          fontSize: 12.5,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildSummary(ThemeData theme, AnimeDetail detail) {
    return _sectionBlock(
      theme,
      title: '简介',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _ExpandableText(text: detail.summary!),
      ),
    );
  }

  Widget _buildTrailers(ThemeData theme, AnimeDetail detail) {
    return _sectionBlock(
      theme,
      title: '预告片',
      child: SizedBox(
        height: 128,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: detail.trailers.length,
          separatorBuilder: (_, _) => const SizedBox(width: 9),
          itemBuilder: (context, index) {
            final trailer = detail.trailers[index];
            return GestureDetector(
              // 预告片点开是真的跳转（之前它只是个不可点的 Image）
              onTap: () => unawaited(_openExternal(trailer.url)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  width: 176,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RemoteImage(url: trailer.imageUrl),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00000000), Color(0xCC000000)],
                            ),
                          ),
                          child: Text(
                            trailer.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const Center(
                        child: Icon(
                          M3EIcons.play_circle_fill_rounded,
                          size: 30,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMetadata(ThemeData theme, AnimeDetail detail) {
    const skip = ['中文名', '话数', '别名', '放送开始'];
    final rows = <Widget>[];
    for (final entry in detail.metadata) {
      final index = entry.indexOf(':');
      if (index <= 0) continue;
      final key = entry.substring(0, index).trim();
      final value = entry.substring(index + 1).trim();
      if (value.isEmpty) continue;
      if (skip.any((prefix) => key.startsWith(prefix))) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 74,
                child: Text(
                  key,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(fontSize: 12, height: 1.45),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    return _sectionBlock(
      theme,
      title: '制作信息',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rows,
        ),
      ),
    );
  }

  Widget _buildRelated(ThemeData theme, AnimeDetail detail) {
    return _sectionBlock(
      theme,
      title: '相关作品',
      child: SizedBox(
        height: 122,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: detail.relateds.length,
          separatorBuilder: (_, _) => const SizedBox(width: 9),
          itemBuilder: (context, index) {
            final related = detail.relateds[index];
            final id = int.tryParse(related.animeId);
            final rawTitle = related.title?.trim();
            final label = (rawTitle != null && rawTitle.isNotEmpty)
                ? rawTitle
                : related.relation;
            return Semantics(
              button: id != null,
              label: label,
              child: M3ETooltip(
                message: label,
                child: GestureDetector(
                  onTap: id == null
                      ? null
                      : () => unawaited(
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => AnimeDetailPage(animeId: id),
                            ),
                          ),
                        ),
                  child: SizedBox(
                    width: 68,
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 56,
                            height: 74,
                            child: RemoteImage(url: related.imageUrl),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.2,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 外部资料库：**可点**，走系统浏览器
  ///
  /// 上一版把 URL 忽略掉、只弹了SnackBar 把地址念一遍——用户点
  /// 「Bangumi / MAL / AniDB」什么都不会发生，看起来就是坏的
  Widget _buildExternalLinks(ThemeData theme, AnimeDetail detail) {
    return _sectionBlock(
      theme,
      title: '外部资料库',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final link in detail.onlineDatabases)
              AppTappable(
                borderRadius: BorderRadius.circular(7),
                onTap: () =>
                    unawaited(_openExternal(link.url, label: link.name)),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        link.name,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        M3EIcons.open_in_new_rounded,
                        size: 11,
                        color: theme.colorScheme.primary.withValues(alpha: 0.8),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionBlock(
    ThemeData theme, {
    required String title,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  // ---- 错误 ----

  Widget _buildError(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                M3EIcons.error_outline_rounded,
                size: 46,
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.6,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _error ?? '加载失败',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              AppButton.tonal(
                onPressed: () => unawaited(_load()),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一集（可能含多个视频文件）的聚合视图
class _EpisodeGroup {
  _EpisodeGroup({
    required this.number,
    required this.items,
    this.title,
    this.airDate,
  });

  final int number;
  final List<EpisodeItem> items;

  /// 集名（优Bangumi 剧集表）
  final String? title;

  /// 播出日期 `M/D`
  final String? airDate;
}

enum _EpisodeViewMode { cards, grid }

/// 选集网格里的紧凑数字按钮（对齐 Bangumi 详情页的小方块章节样式）。
class _EpisodeGridTile extends StatelessWidget {
  const _EpisodeGridTile({
    required this.group,
    required this.current,
    required this.onTap,
    this.downloaded = false,
    this.downloading = false,
    this.watched = false,
    this.onLongPress,
  });

  final _EpisodeGroup group;
  final bool current;
  final bool downloaded;
  final bool downloading;
  final bool watched;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final multiple = group.items.length > 1;
    final title = (group.title ?? '').trim();
    final semantic = [
      '第 ${group.number} 话',
      if (title.isNotEmpty) title,
      if (current) '正在播放',
      if (watched) '看过',
      if (downloaded) '已缓存',
      if (downloading) '下载中',
      if (multiple) '${group.items.length} 个版本',
    ].join('，');
    final indicatorColor = current
        ? scheme.onPrimary.withValues(alpha: 0.82)
        : watched
        ? scheme.tertiary
        : downloading
        ? scheme.secondary
        : downloaded
        ? scheme.primary
        : Colors.transparent;

    return Tooltip(
      message: title.isEmpty
          ? '第 ${group.number} 话'
          : '第 ${group.number} 话 · $title',
      child: Semantics(
        button: true,
        selected: current,
        label: semantic,
        child: Material(
          color: current ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 7),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${group.number}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: current ? scheme.onPrimary : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                if (multiple)
                  Positioned(
                    top: 4,
                    right: 5,
                    child: Text(
                      '×${group.items.length}',
                      style: TextStyle(
                        fontSize: 8.5,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: current
                            ? scheme.onPrimary.withValues(alpha: 0.82)
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                Positioned(
                  left: 7,
                  right: 7,
                  bottom: 5,
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      color: indicatorColor,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 加载中的头部占位条（标题下方的元信息位置）
///
/// 用半透明白而不是主题色：它压在模糊封面上，主题色在浅色封面
/// 会糊成一团看不清的色块
class _HeaderSkeletonLine extends StatelessWidget {
  const _HeaderSkeletonLine({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: SizedBox(width: width, height: 11),
    );
  }
}

/// 可展开/收起的长文本（简介）
class _ExpandableText extends StatefulWidget {
  const _ExpandableText({required this.text});

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final collapsible = widget.text.length > 220;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.enter,
          alignment: Alignment.topCenter,
          child: Text(
            _normalize(widget.text),
            maxLines: _expanded || !collapsible ? null : 5,
            overflow: _expanded || !collapsible
                ? TextOverflow.clip
                : TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.72,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (collapsible)
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton.text(
              size: M3EButtonSize.xs,
              onPressed: () => setState(() => _expanded = !_expanded),
              decoration: const M3EButtonDecoration(
                padding: EdgeInsets.symmetric(horizontal: 2),
                minimumSize: Size(0, 30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _expanded ? '收起' : '展开全部',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Icon(
                    _expanded
                        ? M3EIcons.expand_less_rounded
                        : M3EIcons.expand_more_rounded,
                    size: 17,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String _normalize(String raw) {
    var text = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"');
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return text.trim();
  }
}

/// 选集卡片（横向滚动条里的一格）
class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({
    required this.group,
    required this.cover,
    required this.current,
    required this.onTap,
    this.downloaded = false,
    this.downloading = false,
    this.watched = false,
    this.onLongPress,
  });

  final _EpisodeGroup group;
  final String? cover;
  final bool current;

  /// 这一集已缓存到本地
  final bool downloaded;

  /// 这一集正在下载
  final bool downloading;

  /// 当前绑定 Bangumi 账号已把这一集标记为「看过」
  final bool watched;

  final VoidCallback onTap;

  /// 长按：单独缓存这一集
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = group.title;
    final multiple = group.items.length > 1;

    return TapScale(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RemoteImage(url: cover, fit: BoxFit.cover),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xCC000000), Color(0x99000000)],
                        ),
                      ),
                    ),
                    Center(
                      child: Text(
                        group.number.toString().padLeft(2, '0'),
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: current
                              ? theme.colorScheme.primary
                              : Colors.white.withValues(alpha: 0.92),
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                    if (current)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: theme.colorScheme.primary,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    if (multiple)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${group.items.length}',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    if (watched)
                      Positioned(
                        left: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.tertiaryContainer,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '看过',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ),
                      ),
                    // 右下角状态：下载中（转圈 已缓存（对勾）
                    if (downloading)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: SizedBox(
                          width: 13,
                          height: 13,
                          child: AppProgressIndicator.circular(
                            strokeWidth: 1.8,
                            color: theme.colorScheme.primary,
                            showTrack: false,
                          ),
                        ),
                      )
                    else if (downloaded)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Icon(
                          M3EIcons.download_done_rounded,
                          size: 14,
                          color: theme.colorScheme.primary,
                          shadows: const [
                            Shadow(color: Colors.black, blurRadius: 4),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              // 没有集名时回落成「第 N 话」：这样既保证每张卡都有标题
              // 也和剥掉前缀的那些卡保持同一种格式
              title == null || title.isEmpty ? '第 ${group.number} 话' : title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.2,
                color: current
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 自动补全下载进度弹窗：打开期间每 3 秒刷新一次，任务完成时提示并停止轮询。
class _AutoFillProgressDialog extends StatefulWidget {
  const _AutoFillProgressDialog({
    required this.animeId,
    required this.initialItems,
    required this.api,
  });

  final int animeId;
  final List<AutoFillDownload> initialItems;
  final AniLinkApi api;

  @override
  State<_AutoFillProgressDialog> createState() =>
      _AutoFillProgressDialogState();
}

class _AutoFillProgressDialogState extends State<_AutoFillProgressDialog> {
  late List<AutoFillDownload> _items = widget.initialItems;
  Timer? _timer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    final items = await widget.api.fetchAutoFillDownloads(widget.animeId);
    _refreshing = false;
    if (!mounted) return;
    setState(() => _items = items);
    if (items.isEmpty) _timer?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.maxFinite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: _items.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    '自动补全任务已完成',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 18),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.statusLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: AppProgressIndicator.linear(
                          value: item.progressRatio,
                          color: theme.colorScheme.primary,
                          trackColor: theme.colorScheme.surfaceContainerHighest,
                          strokeWidth: 6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 3,
                        children:
                            [
                              Text('${item.progressPercent.round()}%'),
                              Text(
                                '${_formatAutoFillBytes(item.downloadedBytes)} / '
                                '${item.totalBytes > 0 ? _formatAutoFillBytes(item.totalBytes) : '-'}',
                              ),
                              if (item.speedText != null &&
                                  item.speedText!.isNotEmpty)
                                Text(item.speedText!),
                              if (item.subgroupName != null &&
                                  item.subgroupName!.isNotEmpty)
                                Text(item.subgroupName!),
                              if (item.plannedLabel != null)
                                Text(item.plannedLabel!),
                            ].map((child) {
                              return DefaultTextStyle.merge(
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                child: child,
                              );
                            }).toList(),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

String _formatAutoFillBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 100 || unit == 0 ? 0 : 1)} ${units[unit]}';
}
