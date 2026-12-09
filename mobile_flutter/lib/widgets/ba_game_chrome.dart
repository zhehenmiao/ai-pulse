import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../screens/profile_screen.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_schale_ui.dart';

/// 图 1 左上角同款：深蓝斜切 Sensei 等级名片（Lv.xx + 昵称 + 黄色 EXP 进度条）
class BaSenseiLevelCard extends StatelessWidget {
  final SenseiLevelInfo levelInfo;
  final String senseiName;
  final VoidCallback? onTap;

  const BaSenseiLevelCard({
    super.key,
    required this.levelInfo,
    required this.senseiName,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.96,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.skewX(SchaleTokens.skew),
          child: Container(
            constraints: const BoxConstraints(minWidth: 148, maxWidth: 186),
            padding: const EdgeInsets.fromLTRB(11, 7, 12, 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xE8132645), Color(0xF01C3660)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: SchaleTokens.electricCyan.withValues(alpha: 0.65),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A1931).withValues(alpha: 0.34),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(-SchaleTokens.skew),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Lv. XX
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Text(
                      'Lv.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFFFFD84D),
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      '${levelInfo.level}',
                      style: const TextStyle(
                        fontSize: 22,
                        height: 1.02,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                // Name + yellow EXP bar + numeric/MAX
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              senseiName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.edit_rounded,
                            size: 11,
                            color: SchaleTokens.electricCyan.withValues(alpha: 0.85),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Yellow EXP Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          height: 4.5,
                          width: 82,
                          color: Colors.white.withValues(alpha: 0.2),
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: levelInfo.progress,
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Color(0xFFFFE047), Color(0xFFFFB82E)],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        levelInfo.isMax
                            ? 'MAX'
                            : 'EXP ${levelInfo.currentLevelXp}/${levelInfo.xpNeededForNext}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          color: levelInfo.isMax
                              ? const Color(0xFFFFE047)
                              : const Color(0xFFBDE8FF),
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// 图 2/3/4 同款顶部战术导航条（返回圆钮 + 页面标题 + 精力/青辉石 + 设置/回大厅）
class BaGameTopBar extends ConsumerWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onHelp;
  final VoidCallback? onHome;
  final bool darkMode;
  final bool showEnergy;
  final int? energyDone;
  final int? energyTarget;

  const BaGameTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.onHelp,
    this.onHome,
    this.darkMode = false,
    this.showEnergy = true,
    this.energyDone,
    this.energyTarget,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final campaign = ref.watch(campaignProvider);
    final gacha = ref.watch(gachaProvider);
    final liveDailyDone = (!gacha.canClaimDailyCheckIn ? 1 : 0) +
        ((campaign.stagesClearedToday >= 1 ||
                (app.summary?.dailyGoalDone ?? 0) >= 1)
            ? 1
            : 0) +
        ((campaign.raidsClearedToday >= 1 ||
                (app.summary?.dailyGoalDone ?? 0) >= 2)
            ? 1
            : 0) +
        (!gacha.hasFreePullToday ? 1 : 0);
    const liveDailyTarget = 4;
    final bg = darkMode
        ? const Color(0xEB0E1A30)
        : Colors.white.withValues(alpha: 0.94);
    final border = darkMode
        ? SchaleTokens.electricCyan.withValues(alpha: 0.28)
        : BaColors.borderSky;
    final ink = darkMode ? Colors.white : BaColors.inkPrimary;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: border, width: 1.2)),
        boxShadow: [
          BoxShadow(
            color: (darkMode ? Colors.black : BaColors.brandPrimary)
                .withValues(alpha: darkMode ? 0.28 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                // Circular navy back button (exact Fig 2/3/4 silhouette)
                BaPressable(
                  onTap: () {
                    BaHaptics.selection();
                    if (onBack != null) {
                      onBack!();
                    } else {
                      Navigator.of(context).maybePop();
                    }
                  },
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: darkMode
                          ? const Color(0xFF1B2E4E)
                          : const Color(0xFF2B4368),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: darkMode
                            ? SchaleTokens.electricCyan.withValues(alpha: 0.5)
                            : Colors.white,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: ink,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (onHelp != null) ...[
                        const SizedBox(width: 5),
                        GestureDetector(
                          onTap: () {
                            BaHaptics.selection();
                            onHelp!();
                          },
                          child: Container(
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              color: darkMode
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : BaColors.inkPrimary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              '?',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (showEnergy) ...[
                  _MiniResourceChip(
                    icon: Icons.bolt_rounded,
                    iconColor: const Color(0xFF22C55E),
                    label: '$liveDailyDone/$liveDailyTarget',
                    darkMode: darkMode,
                  ),
                  const SizedBox(width: 5),
                ],
                _MiniResourceChip(
                  icon: Icons.diamond_rounded,
                  iconColor: const Color(0xFF00B4FF),
                  label: '${gacha.pyroxenes}',
                  darkMode: darkMode,
                ),
                const SizedBox(width: 5),
                BaPressable(
                  onTap: () {
                    BaHaptics.selection();
                    Navigator.of(context).push(
                      baPageRoute(
                        const BaGameSubScreen(
                          title: '老师档案',
                          child: ProfileScreen(),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: darkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : BaColors.bgCanvas,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.settings_rounded,
                      size: 16.5,
                      color: darkMode ? Colors.white70 : BaColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                BaPressable(
                  onTap: () {
                    BaHaptics.selection();
                    if (onHome != null) {
                      onHome!();
                    } else {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  },
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: darkMode
                          ? Colors.white.withValues(alpha: 0.08)
                          : BaColors.bgCanvas,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.home_rounded,
                      size: 17.5,
                      color: darkMode ? Colors.white70 : BaColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniResourceChip extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final bool darkMode;

  const _MiniResourceChip({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.darkMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: darkMode
            ? Colors.white.withValues(alpha: 0.1)
            : BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: darkMode
              ? Colors.white.withValues(alpha: 0.16)
              : BaColors.borderSky,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: iconColor),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: darkMode ? Colors.white : BaColors.inkPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 老师昵称编辑弹窗（点击主页左上角 Lv 卡弹出）
Future<void> showSenseiRenameDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final settings = ref.read(settingsProvider);
  final ctrl = TextEditingController(text: settings.senseiName);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: BaColors.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: BaColors.borderSky, width: 1.5),
      ),
      title: const Row(
        children: [
          SchaleSkewBadge(
            text: 'SCHALE ID',
            bg: BaColors.inkPrimary,
            fg: SchaleTokens.electricCyan,
            fontSize: 9.5,
          ),
          SizedBox(width: 8),
          Text(
            '修改老师名片昵称',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
            ),
          ),
        ],
      ),
      content: TextField(
        controller: ctrl,
        maxLength: 14,
        autofocus: true,
        decoration: InputDecoration(
          hintText: '例如：这很喵 / Sensei',
          filled: true,
          fillColor: BaColors.bgCanvas,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: BaColors.borderSky),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: BaColors.brandPrimary),
          onPressed: () async {
            final text = ctrl.text.trim();
            if (text.isNotEmpty) {
              await ref.read(settingsProvider.notifier).setSenseiName(text);
            }
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('保存名片'),
        ),
      ],
    ),
  );
  ctrl.dispose();
}

/// BA 风 LEVEL UP! 升级庆典弹窗（升级自动送青辉石）
Future<void> showSenseiLevelUpDialog(
  BuildContext context, {
  required int oldLevel,
  required int newLevel,
  required int pyroxeneBonus,
}) {
  BaHaptics.celebrate();
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF102544), Color(0xFF1C3F73)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: SchaleTokens.electricCyan.withValues(alpha: 0.75),
            width: 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: SchaleTokens.electricCyan.withValues(alpha: 0.28),
              blurRadius: 28,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SchaleSkewBadge(
              text: 'LEVEL UP // 权限晋升',
              bg: Color(0xFFFFD84D),
              fg: Color(0xFF102544),
              fontSize: 10.5,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  'Lv.$oldLevel',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.double_arrow_rounded,
                    color: SchaleTokens.electricCyan,
                    size: 26,
                  ),
                ),
                Text(
                  'Lv.$newLevel',
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    color: Color(0xFFFFE047),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '老师权限等级提升！夏莱已发放晋升补给',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.84),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SchaleTokens.electricCyan.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.diamond_rounded,
                    color: SchaleTokens.electricCyan,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '+$pyroxeneBonus 青辉石',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: SchaleSkewButton(
                label: '收下补给',
                icon: Icons.check_circle_rounded,
                fillColor: SchaleTokens.electricCyan,
                depthColor: const Color(0xFF0284C7),
                textColor: const Color(0xFF0D1F3C),
                expand: true,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 4 槽位本地相册自定义壁纸管理面板（仅存于手机本地，永不上传）
Future<void> showCustomWallpaperSheet(
  BuildContext context,
  WidgetRef ref,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => Consumer(
      builder: (context, ref, _) {
        final settings = ref.watch(settingsProvider);
        Future<void> pick(String slot) async {
          final path = await BaHaptics.pickLocalImage(slot);
          if (path != null) {
            await ref.read(settingsProvider.notifier).setCustomImage(slot, path);
          }
        }

        final slots = [
          (
            slot: 'lobby',
            title: '主页大厅壁纸（图 1）',
            subtitle: '全屏沉浸展示你的最爱立绘',
            path: settings.customLobbyImagePath,
            icon: Icons.wallpaper_rounded,
          ),
          (
            slot: 'campaign',
            title: '任务室值班壁纸（图 2）',
            subtitle: '作战枢纽顶部展示，配可点触对话气泡',
            path: settings.customCampaignImagePath,
            icon: Icons.school_rounded,
          ),
          (
            slot: 'gacha',
            title: '招募大海报封面（图 4）',
            subtitle: '抽卡主横幅背景，仪式感拉满',
            path: settings.customGachaImagePath,
            icon: Icons.auto_awesome_rounded,
          ),
          (
            slot: 'avatar',
            title: 'MomoTalk 助教头像',
            subtitle: 'AI 导师聊天框专属头像',
            path: settings.customAvatarImagePath,
            icon: Icons.face_retouching_natural_rounded,
          ),
        ];

        final maxH = MediaQuery.of(context).size.height * 0.85;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            decoration: const BoxDecoration(
              color: BaColors.bgSurface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: BaColors.borderSky, width: 1.5)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: BaColors.borderSky,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const SchaleSkewBadge(
                      text: 'CUSTOM ART',
                      bg: BaColors.inkPrimary,
                      fg: SchaleTokens.electricCyan,
                      fontSize: 9.5,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '自定义本地相册立绘',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(settingsProvider.notifier).clearAllCustomImages(),
                      child: const Text('全部重置'),
                    ),
                  ],
                ),
                const Text(
                  '照片仅保存在你的手机本地，绝不上传服务器，随时自由更换。',
                  style: TextStyle(fontSize: 12, color: BaColors.inkSecondary),
                ),
                const SizedBox(height: 12),
                for (final item in slots)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: BaColors.bgCanvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: hasValidCustomImage(item.path)
                              ? BaColors.brandPrimary
                              : BaColors.borderSky,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: BaColors.borderSky),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: hasValidCustomImage(item.path)
                                  ? SchaleArtwork(customFilePath: item.path)
                                  : Icon(item.icon,
                                      color: BaColors.brandPrimary, size: 22),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                    color: BaColors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  hasValidCustomImage(item.path)
                                      ? '已启用本地相册照片'
                                      : item.subtitle,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: hasValidCustomImage(item.path)
                                        ? BaColors.brandPrimary
                                        : BaColors.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (hasValidCustomImage(item.path))
                            IconButton(
                              onPressed: () => ref
                                  .read(settingsProvider.notifier)
                                  .setCustomImage(item.slot, null),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              tooltip: '恢复默认',
                            ),
                          FilledButton.tonal(
                            onPressed: () => pick(item.slot),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              '选图',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ),
        ),
        );
      },
    ),
  );
}

/// 通用 BA 子页面外壳：给无自带 Scaffold 的旧 Tab 页（词典/刷题/我的）套上统一顶栏与返回键
class BaGameSubScreen extends ConsumerWidget {
  final String title;
  final Widget child;

  const BaGameSubScreen({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: BaFacetedSkyBackground(
        animated: false,
        child: Column(
          children: [
            BaGameTopBar(
              title: title,
              showEnergy: false,
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 图 2 任务室默认纯矢量 120Hz 沙勒教室蓝天背景（零外部图片依赖）
class BaClassroomBackdrop extends StatelessWidget {
  const BaClassroomBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BaClassroomPainter(),
      size: Size.infinite,
    );
  }
}

class _BaClassroomPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Bright sunlit Kivotos sky-water gradient
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF9AD9FF),
            Color(0xFFC9ECFF),
            Color(0xFF7FD2FF),
          ],
        ).createShader(rect),
    );

    // Diagonal sunlit window panes (iconic Shittim Chest classroom motif)
    final beamPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    for (int i = 0; i < 3; i++) {
      final startX = size.width * (0.06 + i * 0.28);
      final p = Path()
        ..moveTo(startX, 0)
        ..lineTo(startX + size.width * 0.16, 0)
        ..lineTo(startX - size.width * 0.08, size.height)
        ..lineTo(startX - size.width * 0.24, size.height)
        ..close();
      canvas.drawPath(p, beamPaint);
    }

    // Horizon reflection band (water floor shimmer)
    final floorTop = size.height * 0.62;
    canvas.drawRect(
      Rect.fromLTWH(0, floorTop, size.width, size.height - floorTop),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF34B3FF).withValues(alpha: 0.24),
            const Color(0xFF128AFA).withValues(alpha: 0.14),
          ],
        ).createShader(Rect.fromLTWH(0, floorTop, size.width, size.height - floorTop)),
    );

    // Shittim halo emblem on left side
    final center = Offset(size.width * 0.22, size.height * 0.44);
    final r = math.min(size.width, size.height) * 0.34;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.drawCircle(
      center,
      r * 0.72,
      Paint()
        ..color = SchaleTokens.electricCyan.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Subtle blueprint grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 0.8;
    for (double y = 24; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
