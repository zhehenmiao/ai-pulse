import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_update_service.dart';

class UpdateState {
  final String currentVersion;
  final int currentBuild;
  final bool checking;
  final bool downloading;
  final double downloadProgress;
  final int downloadedBytes;
  final int totalBytes;
  final String? downloadedApkPath;
  final ReleaseUpdateInfo? latestRelease;
  final bool autoCheckEnabled;
  final bool useChinaMirror;
  final String? ignoredVersion;
  final DateTime? lastCheckedAt;
  final String? statusMessage;
  final String? errorMessage;

  const UpdateState({
    this.currentVersion = '2.2.0',
    this.currentBuild = 3,
    this.checking = false,
    this.downloading = false,
    this.downloadProgress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.downloadedApkPath,
    this.latestRelease,
    this.autoCheckEnabled = true,
    this.useChinaMirror = true,
    this.ignoredVersion,
    this.lastCheckedAt,
    this.statusMessage,
    this.errorMessage,
  });

  bool get hasNewerVersion {
    final rel = latestRelease;
    if (rel == null || rel.version.isEmpty) return false;
    return AppUpdateService.compareSemver(currentVersion, rel.version) < 0;
  }

  bool get shouldShowBadge {
    if (!hasNewerVersion) return false;
    final rel = latestRelease;
    if (rel == null) return false;
    return ignoredVersion != rel.version;
  }

  UpdateState copyWith({
    String? currentVersion,
    int? currentBuild,
    bool? checking,
    bool? downloading,
    double? downloadProgress,
    int? downloadedBytes,
    int? totalBytes,
    String? downloadedApkPath,
    bool clearDownloadedApk = false,
    ReleaseUpdateInfo? latestRelease,
    bool? autoCheckEnabled,
    bool? useChinaMirror,
    String? ignoredVersion,
    bool clearIgnored = false,
    DateTime? lastCheckedAt,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) =>
      UpdateState(
        currentVersion: currentVersion ?? this.currentVersion,
        currentBuild: currentBuild ?? this.currentBuild,
        checking: checking ?? this.checking,
        downloading: downloading ?? this.downloading,
        downloadProgress: downloadProgress ?? this.downloadProgress,
        downloadedBytes: downloadedBytes ?? this.downloadedBytes,
        totalBytes: totalBytes ?? this.totalBytes,
        downloadedApkPath: clearDownloadedApk
            ? null
            : (downloadedApkPath ?? this.downloadedApkPath),
        latestRelease: latestRelease ?? this.latestRelease,
        autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
        useChinaMirror: useChinaMirror ?? this.useChinaMirror,
        ignoredVersion:
            clearIgnored ? null : (ignoredVersion ?? this.ignoredVersion),
        lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
        statusMessage:
            clearStatus ? null : (statusMessage ?? this.statusMessage),
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class UpdateController extends StateNotifier<UpdateState> {
  static const _storageKey = 'ai_pulse_update_prefs_v1';

  final AppUpdateService _service;
  CancelToken? _cancelToken;
  Timer? _startupTimer;
  bool _startupCheckDone = false;

  UpdateController({AppUpdateService? service})
      : _service = service ?? AppUpdateService(),
        super(const UpdateState()) {
    _init();
  }

  @override
  void dispose() {
    _startupTimer?.cancel();
    _cancelToken?.cancel('disposed');
    super.dispose();
  }

  Future<void> _init() async {
    final ver = await _service.getInstalledVersion();
    state = state.copyWith(
      currentVersion: ver.versionName,
      currentBuild: ver.versionCode,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        state = state.copyWith(
          autoCheckEnabled: json['autoCheckEnabled'] as bool? ?? true,
          useChinaMirror: json['useChinaMirror'] as bool? ?? true,
          ignoredVersion: json['ignoredVersion'] as String?,
          lastCheckedAt: json['lastCheckedAt'] != null
              ? DateTime.tryParse(json['lastCheckedAt'] as String)
              : null,
        );
      }
    } catch (_) {}
  }

  Future<void> _savePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'autoCheckEnabled': state.autoCheckEnabled,
          'useChinaMirror': state.useChinaMirror,
          'ignoredVersion': state.ignoredVersion,
          'lastCheckedAt': state.lastCheckedAt?.toIso8601String(),
        }),
      );
    } catch (_) {}
  }

  Future<void> checkOnStartupIfNeeded() async {
    if (_startupCheckDone) return;
    _startupCheckDone = true;
    _startupTimer?.cancel();
    _startupTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted || !state.autoCheckEnabled) return;
      final last = state.lastCheckedAt;
      if (last != null && DateTime.now().difference(last).inHours < 20) {
        return;
      }
      checkForUpdate(manual: false);
    });
  }

  Future<bool> checkForUpdate({bool manual = true}) async {
    if (state.checking) return false;
    state = state.copyWith(
      checking: true,
      clearError: true,
      statusMessage: manual ? '正在连接 GitHub 检查最新版本...' : null,
    );
    try {
      final rel = await _service.fetchLatestRelease(
        preferMirror: state.useChinaMirror,
      );
      final now = DateTime.now();
      final isNewer =
          AppUpdateService.compareSemver(state.currentVersion, rel.version) < 0;
      state = state.copyWith(
        checking: false,
        latestRelease: rel,
        lastCheckedAt: now,
        clearDownloadedApk: state.latestRelease?.version != rel.version,
        statusMessage: isNewer
            ? '发现新版本 v${rel.version}！'
            : (manual ? '当前已是最新版本（v${state.currentVersion}）' : null),
      );
      await _savePrefs();
      return isNewer;
    } catch (e) {
      state = state.copyWith(
        checking: false,
        errorMessage: manual ? e.toString().replaceFirst('Exception: ', '') : null,
        clearStatus: true,
      );
      return false;
    }
  }

  Future<bool> downloadLatestApk() async {
    final rel = state.latestRelease;
    if (rel == null || state.downloading) return false;
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(
      downloading: true,
      downloadProgress: 0.0,
      downloadedBytes: 0,
      totalBytes: rel.apkSizeBytes,
      clearError: true,
      statusMessage: '正在下载 BluePulse v${rel.version}...',
    );

    try {
      final path = await _service.downloadApk(
        release: rel,
        useChinaMirror: state.useChinaMirror,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          final pct = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          state = state.copyWith(
            downloadedBytes: received,
            totalBytes: total,
            downloadProgress: pct,
          );
        },
      );
      state = state.copyWith(
        downloading: false,
        downloadProgress: 1.0,
        downloadedApkPath: path,
        statusMessage: '安装包已就绪，点击即可原位升级（保留全部学习数据）',
      );
      return true;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        state = state.copyWith(
          downloading: false,
          statusMessage: '已取消下载',
        );
      } else {
        state = state.copyWith(
          downloading: false,
          errorMessage: '下载失败，可尝试切换加速线路或用浏览器打开下载页',
        );
      }
      return false;
    } catch (e) {
      state = state.copyWith(
        downloading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  void cancelDownload() {
    _cancelToken?.cancel('user_cancelled');
    _cancelToken = null;
  }

  Future<ApkInstallResult> installDownloadedApk() async {
    final path = state.downloadedApkPath;
    if (path == null || path.isEmpty) {
      return const ApkInstallResult(
        started: false,
        needsPermission: false,
        error: '请先下载安装包',
      );
    }
    final res = await _service.installApk(path);
    if (!res.started && res.error != null) {
      state = state.copyWith(errorMessage: res.error);
    } else if (res.started) {
      state = state.copyWith(clearError: true, statusMessage: '已拉起系统安装器');
    }
    return res;
  }

  Future<void> openReleaseInBrowser() async {
    final url = state.latestRelease?.htmlUrl ?? AppUpdateService.releasesPageUrl;
    await _service.openExternalUrl(url);
  }

  Future<void> ignoreLatestVersion() async {
    final ver = state.latestRelease?.version;
    if (ver == null) return;
    state = state.copyWith(ignoredVersion: ver);
    await _savePrefs();
  }

  Future<void> setAutoCheckEnabled(bool enabled) async {
    state = state.copyWith(autoCheckEnabled: enabled);
    await _savePrefs();
  }

  Future<void> setUseChinaMirror(bool enabled) async {
    state = state.copyWith(useChinaMirror: enabled);
    await _savePrefs();
  }
}

final updateProvider = StateNotifierProvider<UpdateController, UpdateState>(
  (ref) => UpdateController(),
);
