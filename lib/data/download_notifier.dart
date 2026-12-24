import 'dart:async';

import 'download_manager.dart';
import 'system_channel.dart';

/// 把 [DownloadManager] 的任务状态映射到 Android 前台服务通知。
///
/// 为什么需要：Android 12+ 会把退到后台的普通进程降级为 cached 进程，
/// 网络请求和定时器随时可能被冻结；下载中心的进度条也就停在半路、回来
/// 一看还是「未缓存」。挂一条常驻通知让系统知道「用户仍在等这件事」，
/// 进程保持前台优先级，同时用户在通知栏也能看到进度。
class DownloadNotifier {
  DownloadManager? _manager;
  bool _started = false;
  String? _lastTitle;
  String? _lastText;
  DateTime _lastSentAt = DateTime.fromMillisecondsSinceEpoch(0);

  void bind(DownloadManager manager) {
    if (identical(_manager, manager)) return;
    _manager?.jobs.removeListener(_onJobsChanged);
    _manager = manager;
    manager.jobs.addListener(_onJobsChanged);
    _onJobsChanged();
  }

  void _onJobsChanged() {
    final manager = _manager;
    if (manager == null) return;
    DownloadJob? job;
    for (final candidate in manager.jobs.value.values) {
      if (!candidate.cancelled && candidate.failed == null) {
        job = candidate;
        break;
      }
    }

    if (job == null) {
      _stop();
      return;
    }

    final total = job.total <= 0 ? 1 : job.total;
    final hasBytes = job.currentTotalBytes > 0;
    final ratio = hasBytes
        ? (job.currentBytes / job.currentTotalBytes).clamp(0.0, 1.0)
        : (job.done / total).clamp(0.0, 1.0);
    final percent = (ratio * 100).floor();
    final label = job.currentLabel ?? '';
    final text = hasBytes
        ? '${job.done}/$total 集 · 正在缓存 $label · $percent%'
        : '${job.done}/$total 集 · 正在缓存 $label';
    final title = 'AniLink 正在缓存 · ${job.animeTitle}';

    final now = DateTime.now();
    final changed = title != _lastTitle || text != _lastText;
    final elapsed = now.difference(_lastSentAt);
    if (_started && !changed) return;
    if (_started && elapsed < const Duration(milliseconds: 500)) return;

    final first = !_started;
    _started = true;
    _lastTitle = title;
    _lastText = text;
    _lastSentAt = now;
    unawaited(
      SystemChannel.updateDownloadNotification(
        title: title,
        text: text,
        progress: percent,
        max: 100,
        first: first,
      ),
    );
  }

  void _stop() {
    if (!_started) return;
    _started = false;
    _lastTitle = null;
    _lastText = null;
    unawaited(SystemChannel.stopDownloadNotification());
  }

  void dispose() {
    _manager?.jobs.removeListener(_onJobsChanged);
    _manager = null;
    _stop();
  }
}
