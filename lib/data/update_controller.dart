import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'update_service.dart';

/// 一次更新检查的阶段。
enum UpdateCheckPhase { idle, checking, upToDate, available, failed }

/// 更新包下载/安装的阶段。
enum UpdateTaskPhase { idle, downloading, ready, installing, failed }

/// 全应用共享的更新状态。
///
/// 检查、下载与安装都不绑定在某个页面上：关掉弹窗或从「关于」返回后，
/// 下载仍继续；重新进入关于页还能看到进度并继续安装。
class UpdateController extends ChangeNotifier {
  UpdateController({
    Future<UpdateInfo?> Function(String currentVersion)? checker,
    DateTime Function()? now,
  }) : _checker =
           checker ??
           ((version) =>
               UpdateService.checkForUpdates(currentVersion: version)),
       _now = now ?? DateTime.now;

  static const String _skippedVersionKey = 'update_skipped_version';
  static const String _lastAutoCheckKey = 'update_last_auto_check_ms';
  static const String _lastAutoCheckVersionKey =
      'update_last_auto_check_version';

  /// 自动检查的节流窗口：启动/回到前台时每小时最多自动查一次。
  /// 每次升级到新版本后节流自动重置，避免旧版本的检查时间挡住新版本的提示。
  static const Duration autoCheckInterval = Duration(hours: 1);

  final Future<UpdateInfo?> Function(String currentVersion) _checker;
  final DateTime Function() _now;

  bool _initialized = false;
  Future<void>? _initializing;

  String currentVersion = '0.0.0';
  UpdateInfo? latest;
  UpdateCheckPhase checkPhase = UpdateCheckPhase.idle;
  UpdateTaskPhase taskPhase = UpdateTaskPhase.idle;
  int received = 0;
  int total = 0;
  String? errorMessage;
  String? sourceLabel;
  String? installMessage;
  File? downloadedFile;
  String? skippedVersion;
  DateTime? lastAutoCheckAt;

  bool get hasUpdate => latest != null;
  bool get isChecking => checkPhase == UpdateCheckPhase.checking;
  bool get isDownloading => taskPhase == UpdateTaskPhase.downloading;
  bool get isInstalling => taskPhase == UpdateTaskPhase.installing;
  bool get isBusy => isChecking || isDownloading || isInstalling;
  bool get isSkipped => latest != null && latest!.version == skippedVersion;

  double? get progress =>
      total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;

  /// 读取版本号、被跳过的版本和上次自动检查时间。多次调用只执行一次。
  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializing ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      currentVersion = await UpdateService.currentVersion();
    } on Object {
      // 测试环境或插件不可用时保留兜底版本。
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      skippedVersion = prefs.getString(_skippedVersionKey);
      // 旧版本留下的时间戳没有版本标记，或标记与当前版本不同：
      // 都视为尚未检查，让升级后的首次启动可以立即检查更新。
      if (prefs.getString(_lastAutoCheckVersionKey) == currentVersion) {
        final millis = prefs.getInt(_lastAutoCheckKey);
        if (millis != null) {
          lastAutoCheckAt = DateTime.fromMillisecondsSinceEpoch(millis);
        }
      }
    } on Object {
      // 偏好不可用时仍允许本次会话检查更新。
    }
    _initialized = true;
    _initializing = null;
    notifyListeners();
  }

  /// 手动检查：无论是否跳过过该版本，都重新查询并返回结果。
  Future<UpdateInfo?> checkForUpdates() async {
    await initialize();
    if (isChecking) return latest;
    checkPhase = UpdateCheckPhase.checking;
    errorMessage = null;
    notifyListeners();
    try {
      final info = await _checker(currentVersion);
      if (info == null) {
        latest = null;
        checkPhase = UpdateCheckPhase.upToDate;
        _resetTask();
      } else {
        if (latest?.version != info.version) _resetTask();
        latest = info;
        checkPhase = UpdateCheckPhase.available;
      }
    } on Object catch (error) {
      checkPhase = UpdateCheckPhase.failed;
      errorMessage = error.toString();
    }
    notifyListeners();
    return checkPhase == UpdateCheckPhase.available ? latest : null;
  }

  /// 启动/回到前台时的自动检查：受每小时节流、自动检查开关与「跳过此版本」约束。
  Future<bool> autoCheckIfDue({required bool enabled}) async {
    await initialize();
    if (!enabled || isBusy) return false;
    final now = _now();
    final last = lastAutoCheckAt;
    if (last != null && now.difference(last) < autoCheckInterval) return false;
    await checkForUpdates();
    // 请求失败（断网、限流、超时）不消耗今天的自动检查机会，
    // 否则一次启动时的网络抖动会让自动更新整整一天不再尝试。
    if (checkPhase == UpdateCheckPhase.failed) return false;
    lastAutoCheckAt = now;
    unawaited(_persistLastAutoCheck(now));
    return checkPhase == UpdateCheckPhase.available &&
        latest != null &&
        !isSkipped;
  }

  Future<void> _persistLastAutoCheck(DateTime time) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastAutoCheckKey, time.millisecondsSinceEpoch);
      await prefs.setString(_lastAutoCheckVersionKey, currentVersion);
    } on Object {
      // 节流时间写不进去最多导致下次启动再查一次。
    }
  }

  /// 不再自动提示当前版本；手动检查仍会显示。
  Future<void> skipCurrent() async {
    final info = latest;
    if (info == null) return;
    skippedVersion = info.version;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_skippedVersionKey, info.version);
    } on Object {
      // 至少当前会话内不再提示。
    }
    notifyListeners();
  }

  /// 下载当前更新包。弹窗关闭后仍继续，进度通过 [notifyListeners] 广播。
  Future<void> download() async {
    final info = latest;
    final asset = info?.asset;
    if (info == null || asset == null) {
      taskPhase = UpdateTaskPhase.failed;
      errorMessage = '当前版本没有可下载的安装包';
      notifyListeners();
      return;
    }
    if (isDownloading || isInstalling) return;
    taskPhase = UpdateTaskPhase.downloading;
    received = 0;
    total = asset.size;
    errorMessage = null;
    sourceLabel = null;
    installMessage = null;
    notifyListeners();
    try {
      final file = await UpdateService.downloadUpdate(
        info,
        onSourceChanged: (label) {
          sourceLabel = label;
          notifyListeners();
        },
        onProgress: (nextReceived, nextTotal) {
          received = nextReceived;
          total = nextTotal > 0 ? nextTotal : nextReceived;
          notifyListeners();
        },
      );
      downloadedFile = file;
      taskPhase = UpdateTaskPhase.ready;
      notifyListeners();
    } on Object catch (error) {
      taskPhase = UpdateTaskPhase.failed;
      errorMessage = error.toString();
      notifyListeners();
    }
  }

  /// 调起系统安装器。返回是否成功调起；失败原因保存在 [installMessage]。
  Future<bool> install() async {
    final file = downloadedFile;
    if (file == null || isInstalling) return false;
    taskPhase = UpdateTaskPhase.installing;
    installMessage = null;
    notifyListeners();
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final opened = await UpdateService.installDownloaded(
      file,
      android: android,
    );
    taskPhase = UpdateTaskPhase.ready;
    installMessage = opened
        ? (android ? '已调起系统安装器，请按提示完成更新' : '已打开更新包：${file.path}')
        : (android
              ? '已下载到 ${file.path}。请在系统设置中允许「安装未知应用」后重试安装。'
              : '更新包已下载到 ${file.path}');
    notifyListeners();
    return opened;
  }

  void _resetTask() {
    taskPhase = UpdateTaskPhase.idle;
    received = 0;
    total = 0;
    sourceLabel = null;
    installMessage = null;
    downloadedFile = null;
  }
}
