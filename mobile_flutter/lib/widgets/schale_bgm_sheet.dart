import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/bgm_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_schale_ui.dart';

/// Compact Schale Lobby HUD pill for BGM quick access (auto-hides in Pure Wallpaper mode).
class SchaleLobbyBgmPill extends ConsumerWidget {
  const SchaleLobbyBgmPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bgm = ref.watch(bgmProvider);
    final track = bgm.currentTrack;
    final playing = bgm.playing;

    return BaPressable(
      onTap: () {
        BaHaptics.selection();
        showSchaleBgmSheet(context);
      },
      child: Container(
        constraints: const BoxConstraints(maxWidth: 162),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: playing
              ? const Color(0xE80F233D)
              : Colors.white.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: playing ? SchaleTokens.electricCyan : BaColors.borderSky,
            width: playing ? 1.3 : 1.0,
          ),
          boxShadow: playing
              ? [
                  BoxShadow(
                    color: SchaleTokens.electricCyan.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MiniEqBars(active: playing),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                playing && track != null
                    ? track.title
                    : (track != null ? 'BGM 已暂停' : '随身听'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: playing ? Colors.white : BaColors.inkPrimary,
                ),
              ),
            ),
            if (track != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  BaHaptics.selection();
                  ref.read(bgmProvider.notifier).togglePlayPause();
                },
                child: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 15,
                  color: playing ? SchaleTokens.electricCyan : BaColors.brandPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniEqBars extends StatefulWidget {
  final bool active;
  const _MiniEqBars({required this.active});

  @override
  State<_MiniEqBars> createState() => _MiniEqBarsState();
}

class _MiniEqBarsState extends State<_MiniEqBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _MiniEqBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) {
      return const Icon(
        Icons.music_note_rounded,
        size: 14,
        color: BaColors.brandPrimary,
      );
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value * 6.283185;
        final h1 = 4.0 + 7.5 * (0.5 + 0.5 * (t.isFinite ? _sin(t) : 0));
        final h2 = 4.0 + 8.5 * (0.5 + 0.5 * _sin(t + 2.1));
        final h3 = 4.0 + 6.5 * (0.5 + 0.5 * _sin(t + 4.2));
        return SizedBox(
          width: 13,
          height: 13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _bar(h1),
              _bar(h2),
              _bar(h3),
            ],
          ),
        );
      },
    );
  }

  double _sin(double x) {
    // Fast smooth triangle-sine approximation without importing dart:math
    final n = ((x / 6.283185) % 1.0);
    if (n < 0.25) return n * 4.0;
    if (n < 0.75) return 2.0 - n * 4.0;
    return n * 4.0 - 4.0;
  }

  Widget _bar(double h) => Container(
        width: 3,
        height: h.clamp(3.0, 13.0),
        decoration: BoxDecoration(
          color: SchaleTokens.electricCyan,
          borderRadius: BorderRadius.circular(2),
        ),
      );
}

Future<void> showSchaleBgmSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SchaleBgmSheet(),
  );
}

class _SchaleBgmSheet extends ConsumerWidget {
  const _SchaleBgmSheet();

  String _fmtMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 35999);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  IconData _loopIcon(BgmLoopMode mode) => switch (mode) {
        BgmLoopMode.listLoop => Icons.repeat_rounded,
        BgmLoopMode.singleLoop => Icons.repeat_one_rounded,
        BgmLoopMode.shuffle => Icons.shuffle_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bgm = ref.watch(bgmProvider);
    final ctrl = ref.read(bgmProvider.notifier);
    final track = bgm.currentTrack;
    final maxH = MediaQuery.of(context).size.height * 0.86;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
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
                      text: 'SCHALE JUKEBOX',
                      bg: BaColors.inkPrimary,
                      fg: SchaleTokens.electricCyan,
                      fontSize: 10,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '夏莱学习随身听',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: bgm.ducked
                            ? const Color(0xFFFFF7ED)
                            : BaColors.brandSoft,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: bgm.ducked
                              ? const Color(0xFFF59E0B)
                              : BaColors.borderSky,
                        ),
                      ),
                      child: Text(
                        bgm.ducked ? '语音闪避中' : 'TTS 自动闪避',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: bgm.ducked
                              ? const Color(0xFFB45309)
                              : BaColors.brandPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (bgm.tracks.isEmpty)
                  _EmptyBgmCard(
                    importing: bgm.importing,
                    onImport: () async {
                      BaHaptics.button();
                      await ctrl.importLocalTracks(autoPlayIfIdle: true);
                    },
                  )
                else ...[
                  // Now Playing Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF0E233F), Color(0xFF173B6B)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: SchaleTokens.electricCyan.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    SchaleTokens.electricCyan,
                                    BaColors.brandPrimary,
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                bgm.playing
                                    ? Icons.graphic_eq_rounded
                                    : Icons.album_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track?.title ?? '未选择曲目',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${track?.artist ?? "本地音乐"} · 当前场景：${bgm.activeScene.label}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white.withValues(alpha: 0.72),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3.5,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                          ),
                          child: Slider(
                            value: (bgm.durationMs > 0
                                    ? (bgm.positionMs / bgm.durationMs).clamp(0.0, 1.0)
                                    : 0.0)
                                .toDouble(),
                            activeColor: SchaleTokens.electricCyan,
                            inactiveColor: Colors.white.withValues(alpha: 0.22),
                            onChanged: bgm.durationMs > 0
                                ? (ratio) => ctrl.seekTo((ratio * bgm.durationMs).round())
                                : null,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _fmtMs(bgm.positionMs),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                            Text(
                              _fmtMs(bgm.durationMs),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            IconButton(
                              tooltip: bgm.loopMode.label,
                              onPressed: () {
                                BaHaptics.selection();
                                ctrl.cycleLoopMode();
                              },
                              icon: Icon(
                                _loopIcon(bgm.loopMode),
                                color: SchaleTokens.electricCyan,
                                size: 22,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                BaHaptics.selection();
                                ctrl.playPrevious();
                              },
                              icon: const Icon(
                                Icons.skip_previous_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            BaPressable(
                              onTap: () {
                                BaHaptics.button();
                                ctrl.togglePlayPause();
                              },
                              child: Container(
                                width: 52,
                                height: 52,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: SchaleTokens.electricCyan,
                                ),
                                child: Icon(
                                  bgm.playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: const Color(0xFF0A1D37),
                                  size: 30,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                BaHaptics.selection();
                                ctrl.playNext();
                              },
                              icon: const Icon(
                                Icons.skip_next_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            IconButton(
                              tooltip: '停止并收起锁屏通知',
                              onPressed: () {
                                BaHaptics.selection();
                                ctrl.stop();
                              },
                              icon: Icon(
                                Icons.stop_circle_outlined,
                                color: Colors.white.withValues(alpha: 0.78),
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.volume_down_rounded,
                              size: 16,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                            Expanded(
                              child: Slider(
                                value: bgm.volume,
                                min: 0.05,
                                max: 1.0,
                                activeColor: Colors.white,
                                inactiveColor: Colors.white.withValues(alpha: 0.22),
                                onChanged: (v) => ctrl.setVolume(v),
                              ),
                            ),
                            Text(
                              '${(bgm.volume * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Quick Switches
                  Row(
                    children: [
                      Expanded(
                        child: _CompactSwitchChip(
                          label: '场景自动切歌',
                          active: bgm.sceneSwitchEnabled,
                          onTap: () {
                            BaHaptics.selection();
                            ctrl.setSceneSwitchEnabled(!bgm.sceneSwitchEnabled);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompactSwitchChip(
                          label: '后台与锁屏播放',
                          active: bgm.backgroundPlayback,
                          onTap: () {
                            BaHaptics.selection();
                            ctrl.setBackgroundPlayback(!bgm.backgroundPlayback);
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Playlist Header + Import Button
                  Row(
                    children: [
                      Text(
                        '本地歌单（${bgm.tracks.length} 首）',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      BaPressable(
                        onTap: bgm.importing
                            ? null
                            : () async {
                                BaHaptics.button();
                                await ctrl.importLocalTracks();
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: BaColors.brandSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: BaColors.borderSky),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.library_music_rounded,
                                size: 14,
                                color: BaColors.brandPrimary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                bgm.importing ? '导入中...' : '导入音乐',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: BaColors.brandPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  for (final item in bgm.tracks)
                    _TrackListRow(
                      track: item,
                      selected: item.id == bgm.currentTrack?.id,
                      playing: bgm.playing && item.id == bgm.currentTrack?.id,
                      sceneBindings: bgm.sceneBindings,
                      durationLabel: item.durationMs > 0 ? _fmtMs(item.durationMs) : '',
                      onPlay: () {
                        BaHaptics.selection();
                        ctrl.playTrackById(item.id);
                      },
                      onBindScene: (scene) {
                        BaHaptics.selection();
                        ctrl.toggleSceneBinding(scene, item.id);
                      },
                      onDelete: () {
                        BaHaptics.selection();
                        ctrl.removeTrack(item.id);
                      },
                    ),
                ],

                if (bgm.lastMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    bgm.lastMessage!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: BaColors.brandPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyBgmCard extends StatelessWidget {
  final bool importing;
  final VoidCallback onImport;
  const _EmptyBgmCard({required this.importing, required this.onImport});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BaColors.borderSky),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: BaColors.brandSoft,
              shape: BoxShape.circle,
              border: Border.all(color: BaColors.borderSky, width: 1.5),
            ),
            child: const Icon(
              Icons.headphones_rounded,
              color: BaColors.brandPrimary,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '还没有导入学习 BGM',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '支持一次多选本地 .mp3 / .ogg / .flac / .m4a 音乐\n可绑定大厅 / 总力战 / 招募场景自动切歌，TTS 朗读时自动压低音量',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: BaColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 16),
          BaPressable(
            onTap: importing ? null : onImport,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [BaColors.brandPrimary, SchaleTokens.electricCyan],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_rounded, color: Colors.white, size: 19),
                  const SizedBox(width: 6),
                  Text(
                    importing ? '正在导入...' : '从手机导入本地音乐（支持多选）',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactSwitchChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _CompactSwitchChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: active ? BaColors.brandSoft : BaColors.bgCanvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? BaColors.brandPrimary : BaColors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            Icon(
              active ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 16,
              color: active ? BaColors.brandPrimary : BaColors.inkTertiary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? BaColors.inkPrimary : BaColors.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackListRow extends StatelessWidget {
  final BgmTrack track;
  final bool selected;
  final bool playing;
  final Map<BgmScene, String> sceneBindings;
  final String durationLabel;
  final VoidCallback onPlay;
  final ValueChanged<BgmScene> onBindScene;
  final VoidCallback onDelete;

  const _TrackListRow({
    required this.track,
    required this.selected,
    required this.playing,
    required this.sceneBindings,
    required this.durationLabel,
    required this.onPlay,
    required this.onBindScene,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: selected ? BaColors.brandSoft : BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? BaColors.brandPrimary : BaColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onPlay,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected ? BaColors.brandPrimary : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: BaColors.borderSky),
                  ),
                  child: Icon(
                    playing ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded,
                    size: 18,
                    color: selected ? Colors.white : BaColors.brandPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onPlay,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: selected ? BaColors.brandPrimary : BaColors.inkPrimary,
                        ),
                      ),
                      Text(
                        durationLabel.isNotEmpty
                            ? '${track.artist} · $durationLabel'
                            : track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: BaColors.inkTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: '移除曲目',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: BaColors.inkTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final scene in BgmScene.values)
                _SceneBindChip(
                  label: scene.label,
                  bound: sceneBindings[scene] == track.id,
                  onTap: () => onBindScene(scene),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SceneBindChip extends StatelessWidget {
  final String label;
  final bool bound;
  final VoidCallback onTap;

  const _SceneBindChip({
    required this.label,
    required this.bound,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bound ? BaColors.inkPrimary : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: bound ? SchaleTokens.electricCyan : BaColors.borderSubtle,
          ),
        ),
        child: Text(
          bound ? '✓ $label' : '+ 设为$label',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: bound ? SchaleTokens.electricCyan : BaColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
