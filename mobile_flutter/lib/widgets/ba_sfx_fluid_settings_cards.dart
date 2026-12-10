import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../services/live_activity_service.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_schale_ui.dart';

/// 5. BA 风格按键音效 + 本地自定义音频覆盖设置卡
class BaSfxSettingsCard extends ConsumerWidget {
  const BaSfxSettingsCard({super.key});

  static const _previewSlots = [
    ('click', '主按键'),
    ('select', '轻切换'),
    ('page', '翻页'),
    ('correct', '答对'),
    ('wrong', '答错'),
    ('gacha_ssr', 'SSR 粉光'),
    ('celebrate', '三星/升级'),
    ('boot', '开屏接入'),
  ];

  static const _customSlots = [
    ('click', '主按键点击音', '替换所有主按钮与确认键音效（click / tap）'),
    ('select', '轻切换音效', '替换筛选标签与轻点切换音（select / tab）'),
    ('page', '翻页滑动音效', '替换翻卡与切页过渡音（page / flip）'),
    ('correct', '答题命中音效', '替换刷题/总力战答对音效（correct / ok）'),
    ('wrong', '答错提示音效', '替换答错温和提示音（wrong / error）'),
    ('gacha_ssr', '抽卡 SSR 逆转音', '替换蓝转粉出彩音效（gacha_ssr / ssr）'),
    ('celebrate', '通关/升级欢呼音', '替换三星过关与升级音效（celebrate / clear）'),
    ('boot', '开屏接入音效', '替换什亭之匣开屏接入音（boot / intro）'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);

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
                  color: BaColors.brandSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  color: BaColors.brandPrimary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BA 风格按键音效',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '原生 SoundPool 合成清脆电子玻璃音（<5ms 延迟）· 支持本地音频替换',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '开启全局按键与互动音效',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '关闭后完全静音，不影响触感震动与 TTS 朗读',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: s.sfxEnabled,
                activeThumbColor: BaColors.brandPrimary,
                onChanged: (v) => ctrl.setSfxEnabled(v),
              ),
            ],
          ),
          if (s.sfxEnabled) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  '音效音量',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkSecondary,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: s.sfxVolume,
                    min: 0.1,
                    max: 1.0,
                    divisions: 9,
                    activeColor: BaColors.brandPrimary,
                    onChanged: (v) => ctrl.setSfxVolume(v),
                    onChangeEnd: (_) => BaHaptics.playSfx('click', force: true),
                  ),
                ),
                SizedBox(
                  width: 38,
                  child: Text(
                    '${(s.sfxVolume * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: BaColors.brandPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              '点按试听整套合成音效',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: BaColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (key, label) in _previewSlots)
                  BaPressable(
                    onTap: () => BaHaptics.playSfx(key, force: true),
                    scaleDown: 0.93,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: BaColors.bgCanvas,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: BaColors.borderSky),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.volume_up_rounded,
                            size: 14,
                            color: BaColors.brandPrimary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 22, color: BaColors.borderSubtle),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '导入本地音效（支持单槽替换或 .zip 皮肤包一键导入）',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: BaColors.inkSecondary,
                    ),
                  ),
                ),
                if (s.customSfxPaths.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => ctrl.clearAllCustomSfx(),
                    child: const Text(
                      '全部还原',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BaColors.brandSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BaColors.borderSky),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '一键导入 .zip 音效皮肤包',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '压缩包内按 click / select / page / correct / wrong / gacha_ssr / celebrate / boot 命名即可自动匹配',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      final res = await BaHaptics.pickSfxPackZip();
                      if (res != null) {
                        await ctrl.applyCustomSfxMap(res.paths);
                        if (context.mounted) {
                          final msg = res.matchedSlots.isEmpty
                              ? '未在压缩包内匹配到标准音效文件名（支持 .wav/.ogg/.mp3/.m4a）'
                              : '已导入 ${res.matchedSlots.length} 个音效槽位：${res.matchedSlots.join(" / ")}';
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(msg)));
                        }
                      }
                    },
                    icon: const Icon(Icons.folder_zip_rounded, size: 16),
                    label: const Text('导入包'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final (slot, title, hint) in _customSlots) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: BaColors.bgSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: s.customSfxPaths.containsKey(slot)
                        ? BaColors.brandPrimary
                        : BaColors.borderSubtle,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                          Text(
                            s.customSfxPaths.containsKey(slot)
                                ? '已启用本地自定义音频（点右侧可恢复）'
                                : hint,
                            style: TextStyle(
                              fontSize: 11,
                              color: s.customSfxPaths.containsKey(slot)
                                  ? BaColors.brandPrimary
                                  : BaColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (s.customSfxPaths.containsKey(slot))
                      IconButton(
                        onPressed: () => ctrl.setCustomSfx(slot, null),
                        icon: const Icon(Icons.restore_rounded, size: 18),
                        tooltip: '恢复合成音效',
                        visualDensity: VisualDensity.compact,
                      ),
                    FilledButton.tonal(
                      onPressed: () async {
                        final path = await BaHaptics.pickCustomSfx(slot);
                        if (path != null) {
                          await ctrl.setCustomSfx(slot, path);
                        }
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        '选音频',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// 6. 全机型实况胶囊（流体云 / 焦点通知 / Live Updates / 夏莱四色进度卡）与高可靠离线学习通知中心
class BaFluidCloudNotifCard extends ConsumerStatefulWidget {
  const BaFluidCloudNotifCard({super.key});

  @override
  ConsumerState<BaFluidCloudNotifCard> createState() =>
      _BaFluidCloudNotifCardState();
}

class _BaFluidCloudNotifCardState extends ConsumerState<BaFluidCloudNotifCard>
    with WidgetsBindingObserver {
  DeviceLiveStatus _status = const DeviceLiveStatus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    final s = ref.read(settingsProvider);
    final st = await LiveActivityService.getStatus(
      preferredStyle: s.liveCardStyle,
      hyperOsFocusEnabled: s.hyperOsFocusEnabled,
    );
    if (!mounted) return;
    setState(() => _status = st);
  }

  String _fmtTime(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  Future<void> _pickReminderTime({
    required bool evening,
    required int curH,
    required int curM,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: curH, minute: curM),
    );
    if (picked == null || !mounted) return;
    final ctrl = ref.read(settingsProvider.notifier);
    if (evening) {
      await ctrl.setEveningReminder(
        enabled: true,
        hour: picked.hour,
        minute: picked.minute,
      );
    } else {
      await ctrl.setNoonReminder(
        enabled: true,
        hour: picked.hour,
        minute: picked.minute,
      );
    }
    await _refreshStatus();
  }

  Future<void> _testFluidCloud({bool showSnack = true}) async {
    final settings = ref.read(settingsProvider);
    final st = await LiveActivityService.requestPermission(
      preferredStyle: settings.liveCardStyle,
      hyperOsFocusEnabled: settings.hyperOsFocusEnabled,
    );
    if (!mounted) return;
    setState(() => _status = st);

    final app = ref.read(appControllerProvider);
    final campaign = ref.read(campaignProvider);
    final gacha = ref.read(gachaProvider);
    final lvl = SenseiLevelInfo.fromXp(
      (app.summary?.user.xp ?? 0) + campaign.bonusXp,
    );
    final doneCount = (!gacha.canClaimDailyCheckIn ? 1 : 0) +
        ((campaign.stagesClearedToday >= 1 ||
                (app.summary?.dailyGoalDone ?? 0) >= 1)
            ? 1
            : 0) +
        ((campaign.raidsClearedToday >= 1 ||
                (app.summary?.dailyGoalDone ?? 0) >= 2)
            ? 1
            : 0) +
        (!gacha.hasFreePullToday ? 1 : 0);

    final expText = lvl.isMax
        ? 'MAX'
        : 'EXP ${lvl.currentLevelXp}/${lvl.xpNeededForNext}';
    final lvTag = lvl.level < 10 ? 'Lv${lvl.level}' : 'L${lvl.level}';
    await LiveActivityService.updateLiveActivity(
      LiveStudySnapshot(
        title: 'Lv.${lvl.level} ${settings.senseiName} · 夏莱执勤 $doneCount/4',
        body: '$expText · 青辉石 ${gacha.pyroxenes} · ★${campaign.totalNormalStars}/93',
        shortChip: '$lvTag $doneCount/4',
        subText: 'SCHALE 蔚蓝智档',
        progress: (doneCount * 25).clamp(10, 100),
        maxProgress: 100,
        accentHex: '#128AFA',
        mode: 'duty',
        preferredStyle: settings.liveCardStyle,
        hyperOsFocusEnabled: settings.hyperOsFocusEnabled,
      ),
    );
    await _refreshStatus();
    BaHaptics.celebrate();
    if (!mounted || !showSnack) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${_status.liveFeatureName}已点亮（引擎：${_status.activeEngineLabel}）！请看状态栏或下拉通知栏',
        ),
        backgroundColor: BaColors.brandPrimary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final app = ref.watch(appControllerProvider);
    final campaign = ref.watch(campaignProvider);
    final gacha = ref.watch(gachaProvider);
    final lvl = SenseiLevelInfo.fromXp(
      (app.summary?.user.xp ?? 0) + campaign.bonusXp,
    );
    final featureName = _status.liveFeatureName;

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
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.cloud_sync_rounded,
                  color: BaColors.brandPrimary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$featureName & 通知系统',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '全机型自适应引擎（${_status.deviceBadge}）· 携带 Lv.${lvl.level} 等级进度',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Device Adaptation Diagnostic Strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F8FF),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: BaColors.borderSky),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.devices_other_rounded,
                  size: 16,
                  color: BaColors.brandPrimary,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '当前适配：${_status.manufacturer} · ${_status.deviceBadge}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: BaColors.brandPrimary,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    _status.activeEngineLabel,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3-Light Multi-OEM Permission Matrix
          Row(
            children: [
              Expanded(
                child: _StatusTile(
                  label: '系统通知',
                  ok: _status.notificationsEnabled,
                  okText: '已开启',
                  noText: '点此授权',
                  onTap: () async {
                    final st = await LiveActivityService.requestPermission(
                      preferredStyle: s.liveCardStyle,
                      hyperOsFocusEnabled: s.hyperOsFocusEnabled,
                    );
                    if (!st.notificationsEnabled) {
                      await LiveActivityService.openNotificationSettings();
                    }
                    await _refreshStatus();
                  },
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _status.supportsNativePromoted
                    ? _StatusTile(
                        label: '$featureName直通',
                        ok: _status.canPostPromoted,
                        okText: '原生直通',
                        noText: '去系统开启',
                        onTap: () async {
                          await LiveActivityService.openLiveUpdateSettings();
                          await _refreshStatus();
                        },
                      )
                    : _StatusTile(
                        label: '精准闹钟',
                        ok: _status.canScheduleExactAlarm,
                        okText: '秒级准点',
                        noText: '去授权',
                        onTap: () async {
                          await LiveActivityService.openExactAlarmSettings();
                          await _refreshStatus();
                        },
                      ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _StatusTile(
                  label: '后台保活',
                  ok: _status.ignoringBatteryOptimizations,
                  okText: '无限制',
                  noText: '防杀引导',
                  onTap: () async {
                    await LiveActivityService.openBatterySettings();
                    await _refreshStatus();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Quick Test Buttons Row
          Row(
            children: [
              Expanded(
                child: SchaleSkewButton(
                  label: _status.isCapsuleActive ? '刷新$featureName' : '点亮$featureName测试',
                  icon: Icons.cloud_done_rounded,
                  fillColor: BaColors.brandPrimary,
                  depthColor: BaColors.brandPrimaryDepth,
                  expand: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  onPressed: _testFluidCloud,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SchaleSkewButton(
                  label: '发测试通知',
                  icon: Icons.notifications_active_rounded,
                  fillColor: SchaleTokens.ssrPink,
                  depthColor: BaColors.momoPinkDepth,
                  expand: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  onPressed: () async {
                    await LiveActivityService.requestPermission(
                      preferredStyle: s.liveCardStyle,
                      hyperOsFocusEnabled: s.hyperOsFocusEnabled,
                    );
                    await LiveActivityService.sendInstantNotification(
                      title: 'MomoTalk // Lv.${lvl.level} ${s.senseiName}',
                      body:
                          '老师，通知通道运行完美！当前青辉石 ${gacha.pyroxenes}，主线已集齐 ★${campaign.totalNormalStars}/93。',
                    );
                    await _refreshStatus();
                    BaHaptics.celebrate();
                  },
                ),
              ),
            ],
          ),
          if (_status.isCapsuleActive) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  await LiveActivityService.stopLiveActivity();
                  await ctrl.setFluidCloudStudyPinned(false);
                  await _refreshStatus();
                },
                icon: const Icon(Icons.close_rounded, size: 15),
                label: Text(
                  '关闭当前$featureName',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],

          const Divider(height: 22, color: BaColors.borderSubtle),

          // Live Rendering Style Switcher
          const Text(
            '实况卡片呈现样式',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: BaColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final style in LiveCardStyle.values) ...[
                if (style != LiveCardStyle.values.first) const SizedBox(width: 8),
                Expanded(
                  child: BaPressable(
                    onTap: () async {
                      await ctrl.setLiveCardStyle(style);
                      if (_status.isCapsuleActive || s.fluidCloudStudyPinned) {
                        await _testFluidCloud(showSnack: false);
                      } else {
                        await _refreshStatus();
                      }
                    },
                    scaleDown: 0.96,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                      decoration: BoxDecoration(
                        color: s.liveCardStyle == style
                            ? BaColors.brandSoft
                            : BaColors.bgSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: s.liveCardStyle == style
                              ? BaColors.brandPrimary
                              : BaColors.borderSubtle,
                          width: s.liveCardStyle == style ? 1.5 : 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          style.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: s.liveCardStyle == style
                                ? BaColors.brandPrimary
                                : BaColors.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          if (_status.isHyperOs) ...[
            const SizedBox(height: 10),
            _CompactSwitchRow(
              title: '实验性：启用 HyperOS 焦点通知协议',
              subtitle: '向系统注入焦点胶囊参数；若未进入白名单将自动平滑展示夏莱四色进度卡',
              value: s.hyperOsFocusEnabled,
              onChanged: (v) async {
                await ctrl.setHyperOsFocusEnabled(v);
                await _refreshStatus();
              },
            ),
          ],

          const Divider(height: 22, color: BaColors.borderSubtle),

          // Live Behavior Toggles
          _CompactSwitchRow(
            title: '总力战自动挂起 Boss $featureName',
            subtitle: '打总力战切去微信/查资料时，状态栏实时显示 Lv 等级、Boss 血量与倒计时',
            value: s.fluidCloudAutoRaid,
            onChanged: (v) => ctrl.setFluidCloudAutoRaid(v),
          ),
          const SizedBox(height: 10),
          _CompactSwitchRow(
            title: '常驻「等级 + 今日执勤」$featureName',
            subtitle: '持续显示「Lv.${lvl.level} 执勤进度」与锁屏四色里程碑卡片',
            value: s.fluidCloudStudyPinned,
            onChanged: (v) async {
              if (v) {
                await _testFluidCloud();
              }
              await ctrl.setFluidCloudStudyPinned(v);
              await _refreshStatus();
            },
          ),

          const Divider(height: 22, color: BaColors.borderSubtle),
          Row(
            children: [
              const Expanded(
                child: Text(
                  '离线定时学习提醒（开机/更新/改时区自动恢复）',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ),
              if (_status.supportsNativePromoted && !_status.canScheduleExactAlarm)
                GestureDetector(
                  onTap: () async {
                    await LiveActivityService.openExactAlarmSettings();
                    await _refreshStatus();
                  },
                  child: const Text(
                    '提升准点率 ›',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: BaColors.brandPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Evening Reminder Row
          _ReminderSlotRow(
            title: '夏莱晚间执勤提醒',
            subtitle: '提醒免费单抽、词条关卡与连胜保底',
            timeText: _fmtTime(s.eveningReminderHour, s.eveningReminderMinute),
            enabled: s.eveningReminderEnabled,
            onToggle: (v) async {
              await ctrl.setEveningReminder(enabled: v);
              await _refreshStatus();
            },
            onPickTime: () => _pickReminderTime(
              evening: true,
              curH: s.eveningReminderHour,
              curM: s.eveningReminderMinute,
            ),
          ),
          const SizedBox(height: 8),

          // Noon Reminder Row
          _ReminderSlotRow(
            title: '午休 3 分钟认词提醒',
            subtitle: '午后顺手刷 1 关词条拿三星涨经验',
            timeText: _fmtTime(s.noonReminderHour, s.noonReminderMinute),
            enabled: s.noonReminderEnabled,
            onToggle: (v) async {
              await ctrl.setNoonReminder(enabled: v);
              await _refreshStatus();
            },
            onPickTime: () => _pickReminderTime(
              evening: false,
              curH: s.noonReminderHour,
              curM: s.noonReminderMinute,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  final String label;
  final bool ok;
  final String okText;
  final String noText;
  final VoidCallback onTap;

  const _StatusTile({
    required this.label,
    required this.ok,
    required this.okText,
    required this.noText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: ok ? const Color(0xFF34D399) : SchaleTokens.srGold,
          ),
        ),
        child: Row(
          children: [
            Icon(
              ok ? Icons.check_circle_rounded : Icons.info_rounded,
              size: 16,
              color: ok ? const Color(0xFF059669) : const Color(0xFFD97706),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                  Text(
                    ok ? okText : noText,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color:
                          ok ? const Color(0xFF059669) : const Color(0xFFD97706),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSwitchRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _CompactSwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: BaColors.inkPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: BaColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: BaColors.brandPrimary,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ReminderSlotRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String timeText;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  const _ReminderSlotRow({
    required this.title,
    required this.subtitle,
    required this.timeText,
    required this.enabled,
    required this.onToggle,
    required this.onPickTime,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: BaColors.bgSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: enabled ? BaColors.brandPrimary : BaColors.borderSubtle,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          BaPressable(
            onTap: onPickTime,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: BaColors.borderSky),
              ),
              child: Text(
                timeText,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: BaColors.brandPrimary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Switch(
            value: enabled,
            activeThumbColor: BaColors.brandPrimary,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
