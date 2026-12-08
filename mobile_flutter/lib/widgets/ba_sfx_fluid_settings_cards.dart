import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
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
    ('click', '主按键点击音', '替换所有主按钮与确认键音效'),
    ('correct', '答题命中音效', '替换刷题/总力战答对音效'),
    ('gacha_ssr', '抽卡 SSR 逆转音', '替换蓝转粉出彩音效'),
    ('celebrate', '通关/升级欢呼音', '替换三星过关与升级音效'),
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
            const Text(
              '导入你自己的本地音效（可选 · 支持 .wav / .mp3 / .ogg）',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: BaColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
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

/// 6. 一加 ColorOS 17 流体云（Android 16+ Live Updates）与离线学习通知中心
class BaFluidCloudNotifCard extends ConsumerStatefulWidget {
  const BaFluidCloudNotifCard({super.key});

  @override
  ConsumerState<BaFluidCloudNotifCard> createState() =>
      _BaFluidCloudNotifCardState();
}

class _BaFluidCloudNotifCardState extends ConsumerState<BaFluidCloudNotifCard>
    with WidgetsBindingObserver {
  bool _notifEnabled = false;
  bool _canPromote = false;
  int _sdkInt = 0;
  bool _capsuleActive = false;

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
    final st = await BaHaptics.getNotifStatus();
    if (!mounted) return;
    setState(() {
      _notifEnabled = st.notificationsEnabled;
      _canPromote = st.canPostPromoted;
      _sdkInt = st.sdkInt;
      _capsuleActive = st.isCapsuleActive;
    });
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

  Future<void> _testFluidCloud() async {
    final st = await BaHaptics.requestNotifPermission();
    if (!mounted) return;
    setState(() {
      _notifEnabled = st.notificationsEnabled;
      _canPromote = st.canPostPromoted;
      _sdkInt = st.sdkInt;
    });

    final app = ref.read(appControllerProvider);
    final campaign = ref.read(campaignProvider);
    final gacha = ref.read(gachaProvider);
    final settings = ref.read(settingsProvider);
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
    await BaHaptics.updateFluidCloud(
      title: 'Lv.${lvl.level} ${settings.senseiName} · 夏莱执勤 $doneCount/4',
      body: '$expText · 青辉石 ${gacha.pyroxenes} · 主线 ★${campaign.totalNormalStars}/93',
      shortChip: '$lvTag $doneCount/4',
      subText: 'SCHALE 蔚蓝智档',
      progress: (doneCount * 25).clamp(10, 100),
      maxProgress: 100,
      accentHex: '#128AFA',
    );
    await _refreshStatus();
    BaHaptics.celebrate();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('流体云胶囊已发送！请看顶部状态栏挖孔区或下拉通知栏查看'),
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
                    const Text(
                      '一加流体云 & 通知系统',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    Text(
                      '原生 Android 16/17 Live Updates 协议（API $_sdkInt）· 带 Lv.${lvl.level} 等级胶囊',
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
          const SizedBox(height: 12),

          // Dual Permission Status Pills
          Row(
            children: [
              Expanded(
                child: _StatusTile(
                  label: '系统通知权限',
                  ok: _notifEnabled,
                  okText: '已开启',
                  noText: '点此授权',
                  onTap: () async {
                    final st = await BaHaptics.requestNotifPermission();
                    if (!st.notificationsEnabled) {
                      await BaHaptics.openNotifSettings();
                    }
                    await _refreshStatus();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusTile(
                  label: '流体云实时更新',
                  ok: _canPromote,
                  okText: '原生直通',
                  noText: '去系统开启',
                  onTap: () async {
                    await BaHaptics.openPromotedSettings();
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
                  label: _capsuleActive ? '刷新流体云胶囊' : '点亮流体云测试',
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
                    await BaHaptics.requestNotifPermission();
                    await BaHaptics.sendTestNotification(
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
          if (_capsuleActive) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  await BaHaptics.stopFluidCloud();
                  await ctrl.setFluidCloudStudyPinned(false);
                  await _refreshStatus();
                },
                icon: const Icon(Icons.close_rounded, size: 15),
                label: const Text(
                  '关闭当前流体云胶囊',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],

          const Divider(height: 22, color: BaColors.borderSubtle),

          // Fluid Cloud Behavior Toggles
          _CompactSwitchRow(
            title: '总力战自动挂起 Boss 流体云胶囊',
            subtitle: '打总力战切去微信/查资料时，挖孔状态栏实时显示 Lv 等级、Boss 血量与倒计时',
            value: s.fluidCloudAutoRaid,
            onChanged: (v) => ctrl.setFluidCloudAutoRaid(v),
          ),
          const SizedBox(height: 10),
          _CompactSwitchRow(
            title: '常驻「等级 + 今日执勤」流体云胶囊',
            subtitle: '在状态栏持续显示「Lv.${lvl.level} 执勤进度」与锁屏 EXP 大卡片',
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
          const Text(
            '离线定时学习提醒（不耗电 · 重启自动恢复）',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: BaColors.inkSecondary,
            ),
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
