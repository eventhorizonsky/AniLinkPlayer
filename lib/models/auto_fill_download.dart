import 'json_value.dart';

/// 番剧详情页的「自动补全下载」进度项。
///
/// 对应后端 `GET /api/animes/{animeId}/auto-fill-downloads`：
/// 自动补全追番任务在后台下载缺失剧集时，详情页据此展示一个查看进度的入口。
class AutoFillDownload {
  const AutoFillDownload({
    required this.id,
    this.targetId,
    this.animeId,
    required this.title,
    this.subgroupName,
    this.status,
    this.downloadStatus,
    this.progressPercent = 0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.speedText,
    this.plannedEpisodes = const [],
    this.downloadTaskId,
    this.createdAt,
    this.updatedAt,
    this.progressUpdatedAt,
  });

  final int? id;
  final int? targetId;
  final int? animeId;
  final String title;
  final String? subgroupName;
  final String? status;
  final String? downloadStatus;
  final double progressPercent;
  final int downloadedBytes;
  final int totalBytes;
  final String? speedText;
  final List<int> plannedEpisodes;
  final int? downloadTaskId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? progressUpdatedAt;

  double get progressRatio => (progressPercent / 100).clamp(0.0, 1.0);

  String get statusLabel => switch (status) {
    'PENDING' => '排队中',
    'DOWNLOADING' => '下载中',
    'WAITING_MATCH' => '等待入库匹配',
    _ => status ?? '下载中',
  };

  /// 「补齐 第1集、第2集、第3集」
  String? get plannedLabel {
    if (plannedEpisodes.isEmpty) return null;
    return '补齐 ${plannedEpisodes.map((e) => '第$e集').join('、')}';
  }

  static AutoFillDownload? fromJson(Map<String, dynamic> json) {
    final title = asString(json['title']);
    if (title == null) return null;
    return AutoFillDownload(
      id: asInt(json['id']),
      targetId: asInt(json['targetId']),
      animeId: asInt(json['animeId']),
      title: title,
      subgroupName: asString(json['subgroupName']),
      status: asString(json['status']),
      downloadStatus: asString(json['downloadStatus']),
      progressPercent: (json['progressPercent'] as num?)?.toDouble() ?? 0,
      downloadedBytes: asInt(json['downloadedBytes']) ?? 0,
      totalBytes: asInt(json['totalBytes']) ?? 0,
      speedText: asString(json['speedText']),
      plannedEpisodes: [
        for (final item
            in (json['plannedEpisodes'] is List)
                ? json['plannedEpisodes'] as List
                : const [])
          if (asInt(item) != null) asInt(item)!,
      ],
      downloadTaskId: asInt(json['downloadTaskId']),
      createdAt: asDateTime(json['createdAt']),
      updatedAt: asDateTime(json['updatedAt']),
      progressUpdatedAt: asDateTime(json['progressUpdatedAt']),
    );
  }
}
