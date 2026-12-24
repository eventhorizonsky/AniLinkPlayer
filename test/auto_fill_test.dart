import 'package:anilink_player_demo/models/auto_fill_download.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('解析自动补全下载进度项', () {
    final item = AutoFillDownload.fromJson(const {
      'id': 12,
      'targetId': 3,
      'animeId': 19308,
      'title': '【合集】某番剧 [1080p]',
      'subgroupName': '桜都字幕组',
      'status': 'DOWNLOADING',
      'progressPercent': 37.5,
      'downloadedBytes': 1024 * 1024,
      'totalBytes': 1024 * 1024 * 8,
      'speedText': '↓ 1016 B/s / ↑ 67 B/s',
      'plannedEpisodes': [1, 2, 5],
    });

    expect(item, isNotNull);
    expect(item!.statusLabel, '下载中');
    expect(item.progressRatio, closeTo(0.375, 0.0001));
    expect(item.plannedLabel, '补齐 第1集、第2集、第5集');
    expect(item.subgroupName, '桜都字幕组');
    expect(item.speedText, '↓ 1016 B/s / ↑ 67 B/s');
  });

  test('自动补全状态中文映射与缺省', () {
    expect(
      AutoFillDownload.fromJson(const {'title': 'x', 'status': 'PENDING'})!
          .statusLabel,
      '排队中',
    );
    expect(
      AutoFillDownload.fromJson(const {
        'title': 'x',
        'status': 'WAITING_MATCH',
      })!.statusLabel,
      '等待入库匹配',
    );
    expect(AutoFillDownload.fromJson(const {'status': 'x'}), isNull);
  });
}
