import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppVersionInfo {
  final String versionName;
  final int versionCode;
  final String packageName;

  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
    required this.packageName,
  });
}

class ReleaseUpdateInfo {
  final String tagName;
  final String version;
  final String title;
  final String body;
  final String htmlUrl;
  final String? apkDownloadUrl;
  final String? apkFileName;
  final int apkSizeBytes;
  final String? expectedSha256;
  final DateTime? publishedAt;

  const ReleaseUpdateInfo({
    required this.tagName,
    required this.version,
    required this.title,
    required this.body,
    required this.htmlUrl,
    this.apkDownloadUrl,
    this.apkFileName,
    this.apkSizeBytes = 0,
    this.expectedSha256,
    this.publishedAt,
  });
}

class ApkInstallResult {
  final bool started;
  final bool needsPermission;
  final String? error;

  const ApkInstallResult({
    required this.started,
    required this.needsPermission,
    this.error,
  });
}

class AppUpdateService {
  static const repoOwner = 'zhehenmiao';
  static const repoName = 'blue-pulse';
  static const releasesPageUrl =
      'https://github.com/$repoOwner/$repoName/releases/latest';
  static const _latestApiUrl =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static const _mirrorPrefix = 'https://gh-proxy.com/';
  static const _channel = MethodChannel('ai_pulse/device');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final Dio _dio;

  AppUpdateService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/vnd.github+json',
                  'User-Agent': 'BluePulse-Android-Updater',
                },
              ),
            );

  /// Reads real installed version from Android PackageManager (falls back cleanly on Web/tests).
  Future<AppVersionInfo> getInstalledVersion() async {
    if (_isAndroid) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
        if (raw != null) {
          return AppVersionInfo(
            versionName: (raw['versionName'] as String?) ?? '2.2.0',
            versionCode: (raw['versionCode'] as num?)?.toInt() ?? 3,
            packageName: (raw['packageName'] as String?) ?? 'com.example.ai_pulse',
          );
        }
      } catch (_) {}
    }
    return const AppVersionInfo(
      versionName: '2.2.0',
      versionCode: 3,
      packageName: 'com.example.ai_pulse',
    );
  }

  /// Semantic version comparator: returns < 0 if a < b, 0 if equal, > 0 if a > b.
  static int compareSemver(String a, String b) {
    final pa = _parseSemverParts(a);
    final pb = _parseSemverParts(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static List<int> _parseSemverParts(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx >= 0) cleaned = cleaned.substring(0, plusIdx);
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx >= 0) cleaned = cleaned.substring(0, dashIdx);
    return cleaned
        .split('.')
        .map((seg) => int.tryParse(seg.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  static String normalizeVersion(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1);
    }
    final plusIdx = s.indexOf('+');
    if (plusIdx >= 0) s = s.substring(0, plusIdx);
    return s;
  }

  /// Picks the best Android APK asset from GitHub Release assets (prefers arm64).
  static Map<String, dynamic>? selectBestApkAsset(List<dynamic> assets) {
    final apks = assets
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .where((e) => ((e['name'] as String?) ?? '').toLowerCase().endsWith('.apk'))
        .toList();
    if (apks.isEmpty) return null;
    for (final a in apks) {
      final name = ((a['name'] as String?) ?? '').toLowerCase();
      if (name.contains('arm64') || name.contains('v8a')) {
        return a;
      }
    }
    return apks.first;
  }

  /// Extracts a 64-char SHA-256 hex digest from release notes if present.
  static String? extractSha256FromReleaseNotes(String body) {
    final match = RegExp(
      r'(?:sha-?256[^\da-fA-F]{0,16})?([0-9a-fA-F]{64})\b',
      caseSensitive: false,
    ).firstMatch(body);
    return match?.group(1)?.toUpperCase();
  }

  static String buildDownloadUrl(String rawUrl, {required bool useChinaMirror}) {
    final trimmed = rawUrl.trim();
    if (!useChinaMirror || trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith(_mirrorPrefix)) return trimmed;
    if (trimmed.startsWith('https://github.com/') ||
        trimmed.startsWith('https://objects.githubusercontent.com/')) {
      return '$_mirrorPrefix$trimmed';
    }
    return trimmed;
  }

  static ReleaseUpdateInfo parseReleaseJson(Map<String, dynamic> data) {
    final tag = (data['tag_name'] as String?)?.trim() ?? '';
    final name = (data['name'] as String?)?.trim() ?? tag;
    final body = (data['body'] as String?)?.trim() ?? '';
    final htmlUrl = (data['html_url'] as String?)?.trim() ?? releasesPageUrl;
    final assets = (data['assets'] as List?) ?? const [];
    final bestApk = selectBestApkAsset(assets);
    final publishedRaw = data['published_at'] as String?;

    return ReleaseUpdateInfo(
      tagName: tag,
      version: normalizeVersion(tag.isNotEmpty ? tag : name),
      title: name.isNotEmpty ? name : tag,
      body: body,
      htmlUrl: htmlUrl,
      apkDownloadUrl: bestApk?['browser_download_url'] as String?,
      apkFileName: bestApk?['name'] as String?,
      apkSizeBytes: (bestApk?['size'] as num?)?.toInt() ?? 0,
      expectedSha256: extractSha256FromReleaseNotes(body),
      publishedAt: publishedRaw != null ? DateTime.tryParse(publishedRaw) : null,
    );
  }

  /// Checks GitHub Releases API (with automatic mirror fallback for domestic networks).
  Future<ReleaseUpdateInfo> fetchLatestRelease({bool preferMirror = false}) async {
    final urls = preferMirror
        ? ['$_mirrorPrefix$_latestApiUrl', _latestApiUrl]
        : [_latestApiUrl, '$_mirrorPrefix$_latestApiUrl'];

    Object? lastErr;
    for (final url in urls) {
      try {
        final resp = await _dio.get<dynamic>(url);
        if (resp.statusCode == 200 && resp.data is Map) {
          return parseReleaseJson((resp.data as Map).cast<String, dynamic>());
        }
      } catch (e) {
        lastErr = e;
      }
    }
    throw Exception('无法连接 GitHub 检查更新（请检查网络或切换线路）：$lastErr');
  }

  Future<String> downloadApk({
    required ReleaseUpdateInfo release,
    required bool useChinaMirror,
    required CancelToken cancelToken,
    required void Function(int received, int total) onProgress,
  }) async {
    final rawUrl = release.apkDownloadUrl;
    if (rawUrl == null || rawUrl.isEmpty) {
      throw Exception('该 Release 未附带 Android APK 安装包');
    }
    if (!_isAndroid) {
      throw Exception('应用内安装仅支持 Android 客户端');
    }

    final cacheDir = await _channel.invokeMethod<String>('getUpdateCacheDir');
    if (cacheDir == null || cacheDir.isEmpty) {
      throw Exception('无法获取下载缓存目录');
    }
    final safeName = (release.apkFileName ?? 'BluePulse-v${release.version}.apk')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final destPath = '$cacheDir/$safeName';
    final tmpPath = '$destPath.part';

    final downloadUrl = buildDownloadUrl(rawUrl, useChinaMirror: useChinaMirror);
    final downloadDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(minutes: 5),
        followRedirects: true,
        maxRedirects: 8,
      ),
    );

    await downloadDio.download(
      downloadUrl,
      tmpPath,
      cancelToken: cancelToken,
      deleteOnError: true,
      onReceiveProgress: (received, total) {
        final effTotal = total > 0 ? total : release.apkSizeBytes;
        onProgress(received, effTotal);
      },
    );

    final tmpFile = File(tmpPath);
    if (!await tmpFile.exists() || await tmpFile.length() < 1024 * 100) {
      throw Exception('下载的安装包不完整，请重试或切换线路');
    }

    final destFile = File(destPath);
    if (await destFile.exists()) {
      await destFile.delete();
    }
    await tmpFile.rename(destPath);

    // Optional SHA-256 verification when published in release notes
    final expected = release.expectedSha256;
    if (expected != null && expected.length == 64) {
      final actual = await _channel.invokeMethod<String>(
        'computeFileSha256',
        {'path': destPath},
      );
      if (actual != null && actual.toUpperCase() != expected.toUpperCase()) {
        try {
          await destFile.delete();
        } catch (_) {}
        throw Exception('安装包 SHA-256 校验失败，已自动清理以保障安全，请重试');
      }
    }

    return destPath;
  }

  Future<ApkInstallResult> installApk(String path) async {
    if (!_isAndroid) {
      return const ApkInstallResult(
        started: false,
        needsPermission: false,
        error: '仅支持 Android 客户端安装',
      );
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'installApk',
        {'path': path},
      );
      return ApkInstallResult(
        started: res?['started'] == true,
        needsPermission: res?['needsPermission'] == true,
        error: res?['error'] as String?,
      );
    } catch (e) {
      return ApkInstallResult(
        started: false,
        needsPermission: false,
        error: e.toString(),
      );
    }
  }

  Future<bool> openExternalUrl(String url) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openExternalUrl', {'url': url}) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
