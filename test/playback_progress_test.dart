import 'dart:convert';

import 'package:anilink_player_demo/data/anilink_api.dart';
import 'package:anilink_player_demo/data/progress_reporter.dart';
import 'package:anilink_player_demo/models/anime_detail.dart';
import 'package:anilink_player_demo/models/episode_item.dart';
import 'package:anilink_player_demo/utils/playback_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('播放完成阈值', () {
    test('达到 80% 即视为看完', () {
      expect(
        isPlaybackCompleted(
          const Duration(seconds: 79, milliseconds: 900),
          const Duration(seconds: 100),
        ),
        isFalse,
      );
      expect(
        isPlaybackCompleted(
          const Duration(seconds: 80),
          const Duration(seconds: 100),
        ),
        isTrue,
      );
      expect(isPlaybackCompleted(Duration.zero, Duration.zero), isFalse);
    });
  });

  group('Bangumi 正片位置', () {
    test('按正片排序位置计算，不把原始集号直接当位置', () {
      const remote = [
        RemoteEpisode(episodeId: '102', episodeNumber: '12', title: '十二'),
        RemoteEpisode(episodeId: '100', episodeNumber: '11', title: '十一'),
        RemoteEpisode(episodeId: '200', episodeNumber: 'S1', title: '特典'),
        RemoteEpisode(episodeId: '201', episodeNumber: 'C1', title: '主题曲'),
      ];

      expect(bangumiMainEpisodePosition(episodeId: '100', episodes: remote), 1);
      expect(bangumiMainEpisodePosition(episodeId: '102', episodes: remote), 2);
      expect(
        bangumiMainEpisodePosition(episodeId: '200', episodes: remote),
        isNull,
      );
      expect(
        bangumiMainEpisodePosition(episodeId: '999', episodes: remote),
        isNull,
      );
    });

    test('raw-json 的 episodeId 可解析', () {
      final episode = RemoteEpisode.fromJson({
        'episodeId': 100,
        'episodeNumber': '11',
        'episodeTitle': '十一',
        'airDate': '2024-01-01',
      });

      expect(episode.episodeId, '100');
      expect(episode.episodeNumber, '11');
    });
  });

  group('Bangumi 剧集信息', () {
    test('标题被覆盖后仍按 episodeId 匹配', () {
      const episodes = [
        EpisodeItem(
          id: '1',
          animeId: '42',
          episodeTitle: '第1话',
          episodeId: 100,
        ),
      ];
      const remote = [
        RemoteEpisode(episodeId: '100', episodeNumber: '11', title: '第一话标题'),
      ];

      final merged = EpisodeItem.withBangumiInfo(episodes, remote);

      expect(merged.single.episodeTitle, '第一话标题');
    });
  });

  group('Bangumi 看过同步', () {
    const completed = PendingProgress(
      videoId: '101',
      videoName: '第1话',
      progressSeconds: 80,
      durationSeconds: 100,
      isCompleted: true,
      capturedAt: 1000,
      bangumiAnimeId: 42,
      episodeNumber: '1',
    );

    http.Response okResponse() => http.Response(
      jsonEncode({'code': 200, 'msg': 'ok', 'data': 'ok'}),
      200,
      headers: {'content-type': 'application/json'},
    );

    test('达到阈值后立即请求 episode-watched，且同一集不重复同步', () async {
      SharedPreferences.setMockInitialValues({});
      final syncRequests = <http.Request>[];
      var progressRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/episode-watched')) {
          syncRequests.add(request);
        } else if (request.url.path.endsWith('/play-history/progress')) {
          progressRequests++;
        }
        return okResponse();
      });
      final api = AniLinkApi(baseUrl: 'http://example.invalid', client: client);
      addTearDown(api.dispose);
      final reporter = ProgressReporter(api: api);
      await reporter.setServer('server-a');

      await reporter.report(completed, offline: false);

      expect(syncRequests, hasLength(1));
      expect(syncRequests.single.method, 'POST');
      expect(syncRequests.single.url.queryParameters, {
        'animeId': '42',
        'episodeNumber': '1',
      });
      expect(progressRequests, 1);

      await reporter.report(
        completed.copyWith(capturedAt: 2000),
        offline: false,
      );

      expect(syncRequests, hasLength(1));
      expect(progressRequests, 2);
    });

    test('同步失败时保留队列，联网补报时重试', () async {
      SharedPreferences.setMockInitialValues({});
      var failSync = true;
      var syncAttempts = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/episode-watched')) {
          syncAttempts++;
          if (failSync) return http.Response('{}', 500);
        }
        return okResponse();
      });
      final api = AniLinkApi(baseUrl: 'http://example.invalid', client: client);
      addTearDown(api.dispose);
      final reporter = ProgressReporter(api: api);
      await reporter.setServer('server-a');

      await reporter.report(completed, offline: false);
      expect(syncAttempts, 1);

      failSync = false;
      await reporter.flushPending();
      expect(syncAttempts, 2);

      await reporter.flushPending();
      expect(syncAttempts, 2);
    });

    test('离线看完先入队，恢复联网补报时发送同步', () async {
      SharedPreferences.setMockInitialValues({});
      final syncRequests = <http.Request>[];
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/episode-watched')) {
          syncRequests.add(request);
        }
        return okResponse();
      });
      final api = AniLinkApi(baseUrl: 'http://example.invalid', client: client);
      addTearDown(api.dispose);
      final reporter = ProgressReporter(api: api);
      await reporter.setServer('server-a');

      await reporter.report(completed, offline: true);
      expect(syncRequests, isEmpty);

      await reporter.flushPending();
      expect(syncRequests, hasLength(1));
    });
  });
}
