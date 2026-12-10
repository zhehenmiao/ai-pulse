import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/bgm_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import '../widgets/ba_sfx_fluid_settings_cards.dart';
import '../widgets/ba_update_card_and_dialog.dart';
import '../widgets/schale_bgm_sheet.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final hapticsOff = s.hapticIntensity == HapticIntensity.off;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                // Top Bar
                Container(
                  color: BaColors.bgCanvas,
                  padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
                  child: Row(
                    children: [
                      BaSpringTap(
                        scaleTo: 0.92,
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: BaColors.bgSurface,
                            shape: BoxShape.circle,
                            border: Border.all(color: BaColors.borderSky, width: 1.5),
                          ),
                          child: const Icon(Icons.chevron_left_rounded,
                              color: BaColors.inkPrimary, size: 24),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '偏好设置',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                            Text(
                              '触感震动 · 高刷动效 · 刷题节奏（自动本地保存）',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: BaColors.inkTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Setting Groups
                Expanded(
                  child: ClipRect(
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 36),
                      children: [
                        // 1. 触感与震动反馈
                        BaCardShell(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionHeader(
                                icon: Icons.vibration_rounded,
                                title: '触感与震动反馈',
                                subtitle: '支持原生线性马达振幅精调，切换档位即时试震',
                              ),
                              const SizedBox(height: 14),
                              _MultiSegmentControl<HapticIntensity>(
                                items: const [
                                  (HapticIntensity.off, '关闭'),
                                  (HapticIntensity.soft, '轻柔'),
                                  (HapticIntensity.medium, '标准'),
                                  (HapticIntensity.strong, '强劲'),
                                ],
                                selected: s.hapticIntensity,
                                onSelected: (v) => ctrl.setHapticIntensity(v),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Text(
                                    '试震手感：',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: BaColors.inkTertiary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  _TestChip(
                                    label: '答对双脉冲',
                                    enabled: !hapticsOff,
                                    color: BaColors.correct,
                                    bg: BaColors.correctSoft,
                                    border: BaColors.correctBorder,
                                    onTap: () => BaHaptics.quizCorrect(),
                                  ),
                                  const SizedBox(width: 8),
                                  _TestChip(
                                    label: '答错提醒',
                                    enabled: !hapticsOff,
                                    color: BaColors.wrong,
                                    bg: BaColors.wrongSoft,
                                    border: BaColors.wrongBorder,
                                    onTap: () => BaHaptics.quizWrong(),
                                  ),
                                ],
                              ),
                              const Divider(height: 24, color: BaColors.borderSubtle),
                              IgnorePointer(
                                ignoring: hapticsOff,
                                child: AnimatedOpacity(
                                  opacity: hapticsOff ? 0.42 : 1.0,
                                  duration: const Duration(milliseconds: 180),
                                  child: Column(
                                    children: [
                                      _ToggleRow(
                                        title: '按钮与导航震动',
                                        subtitle: '底部 Tab 切换、筛选胶囊、主按钮点击',
                                        value: s.hapticButtons,
                                        onChanged: (v) => ctrl.setHapticButtons(v),
                                      ),
                                      const SizedBox(height: 14),
                                      _ToggleRow(
                                        title: '翻卡与切页震动',
                                        subtitle: '专业名词 3D 翻卡、微课左右滑动翻页',
                                        value: s.hapticPaging,
                                        onChanged: (v) => ctrl.setHapticPaging(v),
                                      ),
                                      const SizedBox(height: 14),
                                      _ToggleRow(
                                        title: '答题对错反馈震动',
                                        subtitle: '即时判分正确/错误与本轮通关结算',
                                        value: s.hapticQuiz,
                                        onChanged: (v) => ctrl.setHapticQuiz(v),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 2. 动效与显示
                        BaCardShell(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionHeader(
                                icon: Icons.auto_awesome_rounded,
                                title: '动效与显示',
                                subtitle: '按需平衡 120Hz 丝滑观感与长续航省电',
                              ),
                              const SizedBox(height: 14),
                              const _FieldLabel('动效强度'),
                              const SizedBox(height: 8),
                              _MultiSegmentControl<bool>(
                                items: const [
                                  (false, '标准动效'),
                                  (true, '减弱动效省电'),
                                ],
                                selected: s.reducedMotion,
                                onSelected: (v) => ctrl.setReducedMotion(v),
                              ),
                              const SizedBox(height: 16),
                              _ToggleRow(
                                title: '锁定 120Hz 高刷新率',
                                subtitle: '主动申请屏幕最高刷新模式（若系统限制 60Hz，可在系统应用专属刷新率设为 120Hz）',
                                value: s.lock120Hz,
                                onChanged: (v) => ctrl.setLock120Hz(v),
                              ),
                              const SizedBox(height: 14),
                              _ToggleRow(
                                title: '首页动态切面天空',
                                subtitle: '关闭后改为静态清透蓝天背景，进一步省电',
                                value: s.animatedSky,
                                onChanged: (v) => ctrl.setAnimatedSky(v),
                              ),
                              const SizedBox(height: 14),
                              _ToggleRow(
                                title: '「什亭之匣接入」120Hz 开屏动画',
                                subtitle: '冷启动播放 1.3 秒夏莱光环接入演出（点屏幕可随时秒跳）',
                                value: s.showIntroAnimation,
                                onChanged: (v) => ctrl.setShowIntroAnimation(v),
                              ),
                              const Divider(height: 24, color: BaColors.borderSubtle),
                              const _FieldLabel('阅读字号（微课 / 题干 / 词典）'),
                              const SizedBox(height: 8),
                              _MultiSegmentControl<FontScalePreset>(
                                items: const [
                                  (FontScalePreset.compact, '紧凑'),
                                  (FontScalePreset.standard, '标准'),
                                  (FontScalePreset.large, '舒适大字'),
                                ],
                                selected: s.fontScale,
                                onSelected: (v) => ctrl.setFontScale(v),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: BaColors.bgSubtle,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: BaColors.borderSubtle),
                                ),
                                child: MediaQuery(
                                  data: MediaQuery.of(context).copyWith(
                                    textScaler: TextScaler.linear(s.readingTextScale),
                                  ),
                                  child: const BaRichText(
                                    text: '字号预览：**PagedAttention** 通过分页管理 `KV Cache` 显存，几乎消除内部碎片。',
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.55,
                                      color: BaColors.inkSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 3. 刷题与学习偏好
                        BaCardShell(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionHeader(
                                icon: Icons.tune_rounded,
                                title: '刷题与学习偏好',
                                subtitle: '自定义快刷节奏与 AI 助教默认人设',
                              ),
                              const SizedBox(height: 14),
                              const _FieldLabel('每次快刷 / 专刷题量'),
                              const SizedBox(height: 8),
                              _MultiSegmentControl<int>(
                                items: const [
                                  (5, '5 题速练'),
                                  (8, '8 题标准'),
                                  (12, '12 题加量'),
                                ],
                                selected: s.sprintCount,
                                onSelected: (v) => ctrl.setSprintCount(v),
                              ),
                              const SizedBox(height: 16),
                              const _FieldLabel('MomoTalk 默认打开人格'),
                              const SizedBox(height: 8),
                              _MultiSegmentControl<TutorPersona>(
                                items: const [
                                  (TutorPersona.tutor, '温柔随堂助教'),
                                  (TutorPersona.interviewer, '大厂模拟面试官'),
                                ],
                                selected: s.defaultPersona,
                                onSelected: (v) => ctrl.setDefaultPersona(v),
                              ),
                              const SizedBox(height: 16),
                              _ToggleRow(
                                title: '答对后自动下一题',
                                subtitle: '仅答对时停留 1.2 秒后自动切题；答错始终停留在当前题查看 30 秒面试解析',
                                value: s.autoNextOnCorrect,
                                onChanged: (v) => ctrl.setAutoNextOnCorrect(v),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 4. 夏莱大厅与本地相册自定义立绘
                        BaCardShell(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionHeader(
                                icon: Icons.photo_library_rounded,
                                title: '大厅看板与本地自定义立绘',
                                subtitle:
                                    '图片仅存在手机本地私有目录，不上传服务器，随时从相册自由替换',
                              ),
                              const SizedBox(height: 12),
                              _ToggleRow(
                                title: '纯战术终端模式',
                                subtitle: '隐藏大厅看板大图区域，以最紧凑的夏莱终端视图直接浏览赛道',
                                value: s.pureTerminalMode,
                                onChanged: (v) => ctrl.setPureTerminalMode(v),
                              ),
                              const Divider(
                                  height: 22, color: BaColors.borderSubtle),
                              _CustomArtSlotRow(
                                label: '大厅主看板图',
                                hint: '展示在主页全屏夏莱大厅背景',
                                imagePath: s.customLobbyImagePath,
                                onPick: () async {
                                  final p =
                                      await BaHaptics.pickLocalImage('lobby');
                                  if (p != null) {
                                    await ctrl.setCustomImage('lobby', p);
                                  }
                                },
                                onClear: () => ctrl.setCustomImage('lobby', null),
                              ),
                              const SizedBox(height: 10),
                              _CustomArtSlotRow(
                                label: '任务室值班壁纸',
                                hint: '展示在「任务」作战枢纽顶部与互动气泡背景',
                                imagePath: s.customCampaignImagePath,
                                onPick: () async {
                                  final p =
                                      await BaHaptics.pickLocalImage('campaign');
                                  if (p != null) {
                                    await ctrl.setCustomImage('campaign', p);
                                  }
                                },
                                onClear: () =>
                                    ctrl.setCustomImage('campaign', null),
                              ),
                              const SizedBox(height: 10),
                              _CustomArtSlotRow(
                                label: '抽卡招募封面 / 信封背景',
                                hint: '展示在「招募」卡池封面与签字抽卡背景',
                                imagePath: s.customGachaImagePath,
                                onPick: () async {
                                  final p =
                                      await BaHaptics.pickLocalImage('gacha');
                                  if (p != null) {
                                    await ctrl.setCustomImage('gacha', p);
                                  }
                                },
                                onClear: () => ctrl.setCustomImage('gacha', null),
                              ),
                              const SizedBox(height: 10),
                              _CustomArtSlotRow(
                                label: 'MomoTalk 助教头像',
                                hint: '展示在 MomoTalk 助教对话框左上角',
                                imagePath: s.customAvatarImagePath,
                                onPick: () async {
                                  final p =
                                      await BaHaptics.pickLocalImage('avatar');
                                  if (p != null) {
                                    await ctrl.setCustomImage('avatar', p);
                                  }
                                },
                                onClear: () =>
                                    ctrl.setCustomImage('avatar', null),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 4.5 夏莱学习随身听（内置本地音乐播放器）
                        Consumer(
                          builder: (context, ref, _) {
                            final bgm = ref.watch(bgmProvider);
                            final cur = bgm.currentTrack;
                            return BaCardShell(
                              radius: 24,
                              padding: const EdgeInsets.all(18),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: BaColors.brandSoft,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      bgm.playing
                                          ? Icons.graphic_eq_rounded
                                          : Icons.headphones_rounded,
                                      color: BaColors.brandPrimary,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '夏莱学习随身听（BGM 播放器）',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          bgm.tracks.isEmpty
                                              ? '从手机导入本地歌单 · 场景切歌 · TTS 自动闪避'
                                              : '${bgm.playing ? "正在播放" : "已导入 ${bgm.tracks.length} 首"}：${cur?.title ?? ""}',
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
                                  FilledButton.tonal(
                                    onPressed: () {
                                      BaHaptics.selection();
                                      showSchaleBgmSheet(context);
                                    },
                                    child: const Text('打开'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 14),

                        // 5. BA 按键音效与本地自定义音频
                        const BaSfxSettingsCard(),

                        const SizedBox(height: 14),

                        // 6. 全机型实况胶囊与离线定时学习提醒
                        const BaFluidCloudNotifCard(),

                        const SizedBox(height: 14),

                        // 7. 软件版本检测与在线更新
                        const BaUpdateSettingsCard(),

                        const SizedBox(height: 16),

                        // Reset Defaults
                        SizedBox(
                          width: double.infinity,
                          child: BaTactileButton(
                            label: '恢复默认偏好设置',
                            variant: BaButtonVariant.secondary,
                            compact: true,
                            icon: Icons.restart_alt_rounded,
                            onPressed: () async {
                              await ctrl.resetDefaults();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                      '已恢复全部默认偏好设置',
                                      style: TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                    backgroundColor: BaColors.inkPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    duration: const Duration(milliseconds: 1600),
                                  ),
                                );
                            },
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
  }
}

class _CustomArtSlotRow extends StatelessWidget {
  final String label;
  final String hint;
  final String? imagePath;
  final VoidCallback onPick;
  final VoidCallback onClear;

  const _CustomArtSlotRow({
    required this.label,
    required this.hint,
    required this.imagePath,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasImg = hasValidCustomImage(imagePath);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: BaColors.bgSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BaColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: BaColors.brandSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BaColors.borderSky),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: hasImg
                  ? SchaleArtwork(customFilePath: imagePath, fit: BoxFit.cover)
                  : const Icon(Icons.image_outlined,
                      size: 22, color: BaColors.brandAccent),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasImg ? '已加载本地自定义图片' : hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: hasImg ? BaColors.correct : BaColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (hasImg) ...[
            GestureDetector(
              onTap: onClear,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: BaColors.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BaColors.borderSubtle),
                ),
                child: const Text(
                  '清除',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          GestureDetector(
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: BaColors.brandPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                hasImg ? '更换' : '选图',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: BaColors.brandSoft,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: BaColors.borderSky),
          ),
          child: Icon(icon, size: 19, color: BaColors.brandPrimary),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: BaColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: BaColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: BaColors.inkPrimary,
      ),
    );
  }
}

class _TestChip extends StatelessWidget {
  final String label;
  final bool enabled;
  final Color color;
  final Color bg;
  final Color border;
  final VoidCallback onTap;

  const _TestChip({
    required this.label,
    required this.enabled,
    required this.color,
    required this.bg,
    required this.border,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: BaSpringTap(
        haptic: false,
        scaleTo: 0.94,
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _BaToggleSwitch(value: value),
        ],
      ),
    );
  }
}

/// 碧蓝档案纯蓝滑块开关（零脏灰插值）
class _BaToggleSwitch extends StatelessWidget {
  final bool value;
  const _BaToggleSwitch({required this.value});

  @override
  Widget build(BuildContext context) {
    final dur = BaHaptics.reducedMotion
        ? const Duration(milliseconds: 60)
        : const Duration(milliseconds: 180);
    return AnimatedContainer(
      duration: dur,
      curve: Curves.easeOutCubic,
      width: 48,
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? BaColors.brandPrimary : BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: value ? BaColors.brandPrimary : BaColors.borderSky,
          width: 1.5,
        ),
      ),
      child: AnimatedAlign(
        duration: dur,
        curve: Curves.easeOutCubic,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 20,
          height: 20,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x22128AFA),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 通用多档滑动纯白胶囊选择器（支持 2/3/4 档，零脏灰与阴影拖影）
class _MultiSegmentControl<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onSelected;

  const _MultiSegmentControl({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final activeIndex = items.indexWhere((e) => e.$1 == selected).clamp(0, items.length - 1);
    final alignX = items.length <= 1 ? 0.0 : -1.0 + 2.0 * activeIndex / (items.length - 1);
    final dur = BaHaptics.reducedMotion
        ? const Duration(milliseconds: 60)
        : const Duration(milliseconds: 190);

    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BaColors.borderSky),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(alignX, 0),
            duration: dur,
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / items.length,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: BaColors.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BaColors.borderSky, width: 1),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14128AFA),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (items[i].$1 != selected) {
                        onSelected(items[i].$1);
                      }
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOutCubic,
                        style: TextStyle(
                          fontSize: items.length >= 4 ? 12.5 : 13,
                          fontWeight: FontWeight.w800,
                          color: i == activeIndex
                              ? BaColors.brandPrimary
                              : BaColors.inkSecondary,
                        ),
                        child: Text(items[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
