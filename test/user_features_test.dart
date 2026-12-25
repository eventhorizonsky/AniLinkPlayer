import 'dart:convert';
import 'dart:typed_data';

import 'package:anilink_player_demo/data/anilink_api.dart';
import 'package:anilink_player_demo/data/settings_store.dart';
import 'package:anilink_player_demo/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('用户资料模型', () {
    test('高级用户角色与头像字段能够解析', () {
      final user = UserInfo.fromJson({
        'id': '7',
        'username': 'alice',
        'roleCodeList': ['advanced-user'],
        'avatarUrl': '/api/user/avatar/7?v=123',
        'avatarSource': 'upload',
        'qqNumber': '12345678',
      });

      expect(user, isNotNull);
      expect(user!.roleLabel, '高级用户');
      expect(user.avatarSourceLabel, '自定义上传');
      expect(user.avatarUrl, '/api/user/avatar/7?v=123');
      expect(user.qqNumber, '12345678');
    });

    test('管理员与超级管理员仍然优先于高级用户', () {
      expect(
        const UserInfo(
          id: '1',
          username: 'a',
          roleCodes: ['advanced-user', 'admin'],
        ).roleLabel,
        '管理员',
      );
      expect(
        const UserInfo(
          id: '1',
          username: 'a',
          roleCodes: ['advanced-user', 'super-admin'],
        ).roleLabel,
        '超级管理员',
      );
    });

    test('Bangumi 绑定状态解析资料头像与主页', () {
      final status = BangumiBindingStatus.fromJson({
        'bound': true,
        'tokenValid': true,
        'tokenExpired': false,
        'bangumiUserId': 42,
        'bangumiUsername': 'alice',
        'bangumiNickname': 'Alice',
        'statusMessage': 'Bangumi Token 有效',
        'profile': {
          'avatar': {'large': 'https://lain.bgm.tv/pic/user/l/42.jpg'},
          'url': 'https://bgm.tv/user/alice',
        },
      });

      expect(status, isNotNull);
      expect(status!.bound, isTrue);
      expect(status.displayName, 'Alice');
      expect(status.bangumiUserId, '42');
      expect(status.avatarUrl, 'https://lain.bgm.tv/pic/user/l/42.jpg');
      expect(status.profileUrl, 'https://bgm.tv/user/alice');
    });

    test('Bangumi 收藏摘要兼容 snake_case 的 ep_status', () {
      final info = BangumiCollectionInfo.fromJson({
        'ep_status': 7,
        'type': 3,
        'rate': 8,
      });
      expect(info, isNotNull);
      expect(info!.epStatus, 7);
      expect(info.type, 3);
      expect(info.rate, 8);
    });
  });

  group('用户功能接口', () {
    test('追番响应解析自动补全提示', () async {
      late Map<String, dynamic> sent;
      final api = AniLinkApi(
        baseUrl: 'http://example.test',
        tokenProvider: () => 'token',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/follows');
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'code': 200,
              'data': {
                'autoFillTriggered': true,
                'autoFillMessage': '检测到当前资源有缺漏，后台已开始自动补全缺失剧集。',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await api.followAnime(
        animeId: 1001,
        status: FollowStatus.watching,
        animeTitle: '测试番剧',
      );

      expect(sent['animeId'], 1001);
      expect(sent['status'], 'watching');
      expect(result.success, isTrue);
      expect(result.autoFillTriggered, isTrue);
      expect(result.autoFillMessage, contains('自动补全'));
      api.dispose();
    });

    test('上传头像使用 multipart 的 file 字段并返回新用户信息', () async {
      final api = AniLinkApi(
        baseUrl: 'http://example.test',
        tokenProvider: () => 'token-abc',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/user/avatar/upload');
          expect(request.headers['ani-link-token'], 'token-abc');
          expect(
            request.headers['content-type'],
            startsWith('multipart/form-data;'),
          );
          final body = latin1.decode(request.bodyBytes);
          expect(body, contains('name="file"'));
          expect(body, contains('filename="avatar.png"'));
          return http.Response(
            jsonEncode({
              'code': 200,
              'msg': '头像上传成功',
              'data': {
                'id': '7',
                'username': 'alice',
                'avatarUrl': '/api/user/avatar/7?v=1',
                'avatarSource': 'upload',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final updated = await api.uploadAvatar(
        bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
        filename: 'avatar.png',
      );

      expect(updated, isNotNull);
      expect(updated!.avatarSource, 'upload');
      expect(updated.avatarUrl, '/api/user/avatar/7?v=1');
      api.dispose();
    });

    test('上传头像在本地拦截超过 2MB 的图片', () async {
      var requests = 0;
      final api = AniLinkApi(
        baseUrl: 'http://example.test',
        client: MockClient((request) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        api.uploadAvatar(
          bytes: Uint8List(2 * 1024 * 1024 + 1),
          filename: 'avatar.jpg',
        ),
        throwsA(
          isA<AniLinkApiException>().having(
            (error) => error.message,
            'message',
            contains('2MB'),
          ),
        ),
      );
      expect(requests, 0);
      api.dispose();
    });

    test('绑定接口发送 accessToken 并解析绑定结果', () async {
      final api = AniLinkApi(
        baseUrl: 'http://example.test',
        tokenProvider: () => 'token',
        client: MockClient((request) async {
          expect(request.url.path, '/api/bangumi/account/bind');
          expect(jsonDecode(request.body)['accessToken'], 'bgm-token');
          return http.Response(
            jsonEncode({
              'code': 200,
              'data': {
                'bound': true,
                'tokenValid': true,
                'bangumiUsername': 'alice',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final status = await api.bindBangumiAccount(' bgm-token ');
      expect(status.bound, isTrue);
      expect(status.bangumiUsername, 'alice');
      api.dispose();
    });

    test('快速收藏摘要接口读取 ep_status，未收藏视为 0 集', () async {
      final api = AniLinkApi(
        baseUrl: 'http://example.test',
        tokenProvider: () => 'token',
        client: MockClient((request) async {
          if (request.url.path.contains('/subjects/1001/')) {
            return http.Response(
              jsonEncode({
                'code': 200,
                'data': {'ep_status': 5, 'type': 3},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'code': 404, 'msg': '当前未记录 Bangumi 收藏'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final collection = await api.fetchBangumiCollection(1001);
      expect(collection?.epStatus, 5);
      final empty = await api.fetchBangumiCollection(1002);
      expect(empty?.epStatus, 0);
      api.dispose();
    });

    test('仅关联 Bangumi 的详情页可按 subjectId 查询追番状态', () async {
      final api = AniLinkApi(
        baseUrl: 'http://example.test',
        tokenProvider: () => 'token',
        client: MockClient((request) async {
          expect(request.url.path, '/api/follows/bangumi/274234');
          return http.Response(
            jsonEncode({
              'code': 200,
              'data': {'status': 'watched'},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final status = await api.fetchFollowStatusBySubject(274234);
      expect(status, FollowStatus.watched);
      api.dispose();
    });
  });

  group('设置持久化', () {
    test('Bangumi 已看加载提示默认开启并可关闭', () async {
      SharedPreferences.setMockInitialValues({});
      final store = await SettingsStore.load();
      addTearDown(store.dispose);

      expect(store.value.showBangumiWatchedLoading, isTrue);
      await store.update(
        store.value.copyWith(showBangumiWatchedLoading: false),
      );
      expect(store.value.showBangumiWatchedLoading, isFalse);

      final reloaded = await SettingsStore.load();
      addTearDown(reloaded.dispose);
      expect(reloaded.value.showBangumiWatchedLoading, isFalse);
    });
  });
}
