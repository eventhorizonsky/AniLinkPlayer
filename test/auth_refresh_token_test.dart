import 'dart:convert';

import 'package:anilink_player_demo/data/anilink_api.dart';
import 'package:anilink_player_demo/data/auth_manager.dart';
import 'package:anilink_player_demo/data/credential_store.dart';
import 'package:anilink_player_demo/data/server_profile.dart';
import 'package:anilink_player_demo/data/server_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 支持 refresh token 的假后端。
class RefreshFakeServer {
  RefreshFakeServer({this.refreshSucceeds = true});

  bool refreshSucceeds;
  int loginCalls = 0;
  int refreshCalls = 0;
  int logoutCalls = 0;
  int tokenSeq = 0;

  MockClient get client => MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/api/auth/login')) {
      loginCalls++;
      tokenSeq++;
      return _json({
        'code': 200,
        'msg': '登录成功',
        'data': {
          'tokenName': 'ani-link-token',
          'tokenValue': 'access-$tokenSeq',
          'refreshToken': 'refresh-$tokenSeq',
        },
      });
    }
    if (path.endsWith('/api/auth/refresh')) {
      refreshCalls++;
      if (!refreshSucceeds) {
        return _json({'code': 401, 'msg': 'Refresh Token 已过期', 'data': null});
      }
      tokenSeq++;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return _json({
        'code': 200,
        'msg': '刷新成功',
        'data': {
          'tokenName': 'ani-link-token',
          'tokenValue': 'access-$tokenSeq',
          'refreshToken': body['refreshToken'],
        },
      });
    }
    if (path.endsWith('/api/auth/logout')) {
      logoutCalls++;
      return _json({'code': 200, 'msg': '已退出登录', 'data': 'ok'});
    }
    return http.Response('{}', 404);
  });

  http.Response _json(Map<String, dynamic> body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json'},
  );
}

Future<AuthManager> buildAuth(
  RefreshFakeServer server, {
  required InMemorySecretBackend backend,
  String? savedPassword,
}) async {
  SharedPreferences.setMockInitialValues({});
  final servers = await ServerStore.load();
  await servers.upsert(
    const ServerProfile(
      id: 's1',
      name: '测试服',
      host: '127.0.0.1',
      port: 8085,
      username: 'alice',
    ),
  );
  if (savedPassword != null) {
    await backend.write('pwd_s1', savedPassword);
  }
  final credentials = CredentialStore(backend: backend);
  final auth = AuthManager(servers: servers, credentials: credentials);
  auth.apiFactory = (baseUrl, tokenProvider) => AniLinkApi(
    baseUrl: baseUrl,
    client: server.client,
    tokenProvider: tokenProvider,
  );
  return auth;
}

void main() {
  group('Refresh Token 自动续签', () {
    test('登录保存 refresh token，401 时用 refresh 换新 access token', () async {
      final server = RefreshFakeServer();
      final backend = InMemorySecretBackend();
      final auth = await buildAuth(server, backend: backend);

      // remember=false：不保存密码，只能依赖 refresh token。
      await auth.login(account: 'alice', password: 'secret', remember: false);
      expect(auth.value.token, 'access-1');
      expect(backend.values['refresh_s1'], 'refresh-1');

      final renewed = await auth.handleUnauthorized();

      expect(renewed, 'access-2');
      expect(auth.value.token, 'access-2');
      expect(auth.value.status, AuthStatus.authenticated);
      expect(server.loginCalls, 1, reason: '不应重新提交账号密码');
      expect(server.refreshCalls, 1);
    });

    test('refresh token 明确失效时退回已保存密码登录', () async {
      final server = RefreshFakeServer(refreshSucceeds: false);
      final backend = InMemorySecretBackend();
      final auth = await buildAuth(server, backend: backend);

      await auth.login(account: 'alice', password: 'secret', remember: true);
      expect(server.loginCalls, 1);

      final renewed = await auth.handleUnauthorized();

      expect(renewed, isNotNull);
      expect(server.refreshCalls, 1);
      expect(server.loginCalls, 2, reason: 'refresh 失效后应使用保存的密码回退登录');
      expect(auth.value.status, AuthStatus.authenticated);
    });

    test('并发 401 只发一次 refresh 请求', () async {
      final server = RefreshFakeServer();
      final backend = InMemorySecretBackend();
      final auth = await buildAuth(server, backend: backend);
      await auth.login(account: 'alice', password: 'secret', remember: false);

      final results = await Future.wait([
        auth.handleUnauthorized(),
        auth.handleUnauthorized(),
        auth.handleUnauthorized(),
      ]);

      expect(server.refreshCalls, 1);
      expect(results.where((t) => t != null), hasLength(3));
      expect(results.toSet(), hasLength(1));
    });

    test('登出时通知服务端撤销并清理本地 refresh token', () async {
      final server = RefreshFakeServer();
      final backend = InMemorySecretBackend();
      final auth = await buildAuth(server, backend: backend);
      await auth.login(account: 'alice', password: 'secret', remember: true);

      await auth.logout();

      expect(auth.value.isLoggedIn, isFalse);
      expect(backend.values['token_s1'], isNull);
      expect(backend.values['refresh_s1'], isNull);
      // 撤销请求尽力异步发出，给微任务一个调度机会。
      await Future<void>.delayed(Duration.zero);
      expect(server.logoutCalls, 1);
    });
  });
}
