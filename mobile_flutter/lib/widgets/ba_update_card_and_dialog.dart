import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/update_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_schale_ui.dart';

/// Settings card for checking GitHub Releases updates & one-click lossless APK install.
class BaUpdateSettingsCard extends ConsumerWidget {
  const BaUpdateSettingsCard({super.key});

  String _formatCheckedAt(DateTime? dt) {
    if (dt == null) return '尚未检查';
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$mm-$dd $hh:$min';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(updateProvider);
    final ctrl = ref.read(updateProvider.notifier);

    return BaCardShell(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: u.hasNewerVersion
                      ? const Color(0xFFFFE4F0)
                      : BaColors.brandSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  u.hasNewerVersion
                      ? Icons.system_update_rounded
                      : Icons.verified_rounded,
                  color: u.hasNewerVersion
                      ? SchaleTokens.ssrPink
                      : BaColors.brandPrimary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          '软件版本与在线更新',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: BaColors.inkPrimary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'v${u.currentVersion}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: SchaleTokens.electricCyan,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'GitHub Releases（zhehenmiao/blue-pulse）· 上次检查：${_formatCheckedAt(u.lastCheckedAt)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (u.hasNewerVersion && u.latestRelease != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SchaleTokens.ssrPink.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '发现新版本 v${u.latestRelease!.version}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: SchaleTokens.ssrPink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          u.latestRelease!.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  BaPressable(
                    onTap: () {
                      BaHaptics.button();
                      showSchaleUpdateDialog(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: SchaleTokens.ssrPink,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        '立即更新',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: BaPressable(
                  onTap: u.checking
                      ? null
                      : () async {
                          BaHaptics.button();
                          final found = await ctrl.checkForUpdate(manual: true);
                          if (found && context.mounted) {
                            showSchaleUpdateDialog(context);
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: BaColors.brandSoft,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: BaColors.borderSky),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (u.checking)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: BaColors.brandPrimary,
                            ),
                          )
                        else
                          const Icon(
                            Icons.refresh_rounded,
                            size: 16,
                            color: BaColors.brandPrimary,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          u.checking ? '检查中...' : '立即检查更新',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: BaColors.brandPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              BaPressable(
                onTap: () {
                  BaHaptics.selection();
                  ctrl.openReleaseInBrowser();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: BaColors.bgCanvas,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: BaColors.borderSubtle),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: BaColors.inkSecondary,
                      ),
                      SizedBox(width: 4),
                      Text(
                        '发布页',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: BaColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (u.statusMessage != null || u.errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              u.errorMessage ?? u.statusMessage!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: u.errorMessage != null
                    ? BaColors.wrong
                    : BaColors.brandPrimary,
              ),
            ),
          ],
          const Divider(height: 22, color: BaColors.borderSubtle),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '启动时每日静默检查更新',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '仅在大厅右上角设置图标显示红点提示，不打扰学习',
                      style: TextStyle(
                        fontSize: 11,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: u.autoCheckEnabled,
                activeThumbColor: BaColors.brandPrimary,
                onChanged: (v) {
                  BaHaptics.selection();
                  ctrl.setAutoCheckEnabled(v);
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '优先使用国内加速线路下载 APK',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '通过 gh-proxy 镜像加速，直连更快时可关闭',
                      style: TextStyle(
                        fontSize: 11,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: u.useChinaMirror,
                activeThumbColor: BaColors.brandPrimary,
                onChanged: (v) {
                  BaHaptics.selection();
                  ctrl.setUseChinaMirror(v);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showSchaleUpdateDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _SchaleUpdateDialog(),
  );
}

class _SchaleUpdateDialog extends ConsumerWidget {
  const _SchaleUpdateDialog();

  String _fmtBytes(int bytes) {
    if (bytes <= 0) return '--';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(updateProvider);
    final ctrl = ref.read(updateProvider.notifier);
    final rel = u.latestRelease;
    if (rel == null) {
      return const SizedBox.shrink();
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: BaColors.bgSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: BaColors.borderSky, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0E233F).withValues(alpha: 0.22),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SchaleSkewBadge(
                    text: 'NEW RELEASE',
                    bg: SchaleTokens.ssrPink,
                    fg: Colors.white,
                    fontSize: 10,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'v${u.currentVersion} → v${rel.version}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: BaColors.inkTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                rel.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: BaColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '安装包：${rel.apkFileName ?? "GitHub Release"}（${_fmtBytes(rel.apkSizeBytes)}）· 原位覆盖保留全部数据',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: BaColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 200),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BaColors.bgCanvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BaColors.borderSubtle),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    rel.body.isNotEmpty ? rel.body : '包含体验优化与问题修复。',
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ),
              ),
              if (u.downloading) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: u.downloadProgress > 0 ? u.downloadProgress : null,
                    minHeight: 8,
                    backgroundColor: BaColors.brandSoft,
                    color: BaColors.brandPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_fmtBytes(u.downloadedBytes)} / ${_fmtBytes(u.totalBytes)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                    Text(
                      '${(u.downloadProgress * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: BaColors.brandPrimary,
                      ),
                    ),
                  ],
                ),
              ],
              if (u.errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  u.errorMessage!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: BaColors.wrong,
                  ),
                ),
              ] else if (u.statusMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  u.statusMessage!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: BaColors.brandPrimary,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: BaPressable(
                      onTap: () async {
                        BaHaptics.button();
                        if (u.downloading) {
                          ctrl.cancelDownload();
                        } else if (u.downloadedApkPath != null) {
                          await ctrl.installDownloadedApk();
                        } else if (rel.apkDownloadUrl == null) {
                          await ctrl.openReleaseInBrowser();
                        } else {
                          final ok = await ctrl.downloadLatestApk();
                          if (ok) {
                            await ctrl.installDownloadedApk();
                          }
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: u.downloading
                                ? [BaColors.inkSecondary, BaColors.inkTertiary]
                                : const [
                                    BaColors.brandPrimary,
                                    SchaleTokens.electricCyan,
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            u.downloading
                                ? '取消下载'
                                : (u.downloadedApkPath != null
                                    ? '立即安装 v${rel.version}'
                                    : (rel.apkDownloadUrl != null
                                        ? '一键下载并安装'
                                        : '前往发布页')),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () async {
                      await ctrl.ignoreLatestVersion();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text(
                      '暂不提示此版本',
                      style: TextStyle(
                        fontSize: 12,
                        color: BaColors.inkTertiary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      BaHaptics.selection();
                      ctrl.openReleaseInBrowser();
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: Text(
                      u.useChinaMirror ? '浏览器下载' : 'GitHub 浏览器下载',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
