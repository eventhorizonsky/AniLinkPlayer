import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anilink_player_demo/utils/image_source.dart';

void main() {
  group('resolveImageUrl', () {
    setUp(() => imageBaseUrl = 'http://192.168.1.10:8081');

    test('prefixes relative API image URLs with server base', () {
      expect(
        resolveImageUrl(
          '/api/images/bgm?u=https%3A%2F%2Flain.bgm.tv%2Fpic.jpg',
        ),
        'http://192.168.1.10:8081/api/images/bgm?u=https%3A%2F%2Flain.bgm.tv%2Fpic.jpg',
      );
    });

    test('keeps local file paths untouched', () {
      const local =
          '/data/user/0/xyz.ezsky.anilink/files/anilink_downloads/9/cover.jpg';
      expect(resolveImageUrl(local), local);
      expect(isLocalImageSource(resolveImageUrl(local)), isTrue);
    });

    test('routes Bangumi image hosts through the server bgm proxy', () {
      const url = 'https://lain.bgm.tv/pic/cover/l/1.jpg';
      expect(
        resolveImageUrl(url),
        'http://192.168.1.10:8081/api/images/bgm'
        '?u=https%3A%2F%2Flain.bgm.tv%2Fpic%2Fcover%2Fl%2F1.jpg',
      );
      // 评论头像也是同一类地址（带查询参数），同样要走代理。
      const avatar =
          'https://lain.bgm.tv/r/100/pic/user/l/000/56/05/560575_4QMx1.jpg'
          '?r=1796986237&hd=1';
      expect(
        resolveImageUrl(avatar),
        'http://192.168.1.10:8081/api/images/bgm'
        '?u=https%3A%2F%2Flain.bgm.tv%2Fr%2F100%2Fpic%2Fuser%2Fl%2F000%2F56%2F05%2F560575_4QMx1.jpg%3Fr%3D1796986237%26hd%3D1',
      );
    });

    test('keeps non-Bangumi absolute URLs untouched', () {
      const url = 'https://assets.anixplayer.net/image/poster/medium/1.jpg';
      expect(resolveImageUrl(url), url);
    });

    test('imageProviderFor treats relative API URL as network image', () {
      final provider = imageProviderFor(
        '/api/images/bgm?u=https%3A%2F%2Flain.bgm.tv%2Fpic.jpg',
      );
      expect(provider, isA<NetworkImage>());
    });

    test('imageProviderFor still treats local path as file image', () {
      final provider = imageProviderFor(
        '/data/user/0/xyz.ezsky.anilink/files/cover.jpg',
      );
      expect(provider, isA<FileImage>());
    });

    test('relative API image URL is not a local file path', () {
      expect(
        isLocalImageSource('/api/images/bgm?u=https%3A%2F%2Flain.bgm.tv%2Fa'),
        isFalse,
      );
    });
  });
}
