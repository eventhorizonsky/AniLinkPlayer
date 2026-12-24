import '../models/anime_detail.dart';

/// 与网页端 `usePlayProgress` 保持一致：播放到 80% 即视为本集看完。
const double playbackCompletedRatio = 0.8;

/// 当前播放位置是否已经达到「看完」阈值。
bool isPlaybackCompleted(Duration position, Duration duration) {
  if (duration <= Duration.zero) return false;
  return position.inMilliseconds / duration.inMilliseconds >=
      playbackCompletedRatio;
}

/// 判断 Bangumi 剧集号是否属于正片。
///
/// 与网页端 `getEpisodeType` 一致：只有纯数字的 `episodeNumber`
/// 才算正片；`S1`（特典）、`C1`（主题曲）等都不参与 Bangumi
/// 剧集「看过」同步。
bool isBangumiMainEpisodeNumber(String value) =>
    RegExp(r'^\d+$').hasMatch(value.trim());

/// 计算当前集在 Bangumi 正片序列中的 1-based 位置。
///
/// 不能直接把剧集标题或 `episodeNumber` 标签当作集数：
/// * 某些季的 `episodeNumber` 从 11 开始，但 Bangumi 的剧集接口
///   按正片位置（1、2、3…）接收；
/// * 本地媒体库的 `episodeTitle` 可能被 Bangumi 的剧情标题覆盖，
///   原标题里的「第 N 话」已经丢失。
///
/// 因此按网页端 `mainEpisodePosition` 的规则：过滤出纯数字正片，
/// 按数字排序，再用弹幕库 `episodeId` 找到当前集并返回其位置。
/// 特典、主题曲或找不到对应正片时返回 null。
int? bangumiMainEpisodePosition({
  required String? episodeId,
  required List<RemoteEpisode> episodes,
}) {
  final normalizedId = episodeId?.trim();
  if (normalizedId == null || normalizedId.isEmpty) return null;

  final mains =
      [
        for (final episode in episodes)
          if (isBangumiMainEpisodeNumber(episode.episodeNumber)) episode,
      ]..sort(
        (a, b) =>
            int.parse(a.episodeNumber.trim())
                .compareTo(int.parse(b.episodeNumber.trim())),
      );

  for (var index = 0; index < mains.length; index++) {
    final candidate = mains[index].episodeId.trim();
    if (candidate.isNotEmpty && candidate == normalizedId) {
      return index + 1;
    }
  }
  return null;
}
