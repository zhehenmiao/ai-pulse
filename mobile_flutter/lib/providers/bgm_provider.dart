import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BgmScene {
  lobby('lobby', '夏莱大厅'),
  raid('raid', '总力战'),
  recruit('recruit', '招募抽卡');

  final String key;
  final String label;
  const BgmScene(this.key, this.label);

  static BgmScene fromKey(String? raw) =>
      BgmScene.values.firstWhere((e) => e.key == raw, orElse: () => BgmScene.lobby);
}

enum BgmLoopMode {
  listLoop('list', '列表循环'),
  singleLoop('single', '单曲循环'),
  shuffle('shuffle', '随机播放');

  final String key;
  final String label;
  const BgmLoopMode(this.key, this.label);

  BgmLoopMode get next => switch (this) {
        BgmLoopMode.listLoop => BgmLoopMode.singleLoop,
        BgmLoopMode.singleLoop => BgmLoopMode.shuffle,
        BgmLoopMode.shuffle => BgmLoopMode.listLoop,
      };

  static BgmLoopMode fromKey(String? raw) =>
      BgmLoopMode.values.firstWhere((e) => e.key == raw, orElse: () => BgmLoopMode.listLoop);
}

class BgmTrack {
  final String id;
  final String title;
  final String artist;
  final String path;
  final int durationMs;

  const BgmTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.path,
    this.durationMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'path': path,
        'durationMs': durationMs,
      };

  factory BgmTrack.fromJson(Map<String, dynamic> json) => BgmTrack(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '未命名曲目',
        artist: (json['artist'] as String?) ?? '本地导入',
        path: (json['path'] as String?) ?? '',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      );
}

class BgmState {
  final List<BgmTrack> tracks;
  final String? currentTrackId;
  final bool playing;
  final int positionMs;
  final int durationMs;
  final double volume;
  final BgmLoopMode loopMode;
  final bool sceneSwitchEnabled;
  final bool backgroundPlayback;
  final BgmScene activeScene;
  final Map<BgmScene, String> sceneBindings;
  final bool ducked;
  final bool importing;
  final String? lastMessage;

  const BgmState({
    this.tracks = const [],
    this.currentTrackId,
    this.playing = false,
    this.positionMs = 0,
    this.durationMs = 0,
    this.volume = 0.55,
    this.loopMode = BgmLoopMode.listLoop,
    this.sceneSwitchEnabled = true,
    this.backgroundPlayback = true,
    this.activeScene = BgmScene.lobby,
    this.sceneBindings = const {},
    this.ducked = false,
    this.importing = false,
    this.lastMessage,
  });

  BgmTrack? get currentTrack {
    if (tracks.isEmpty) return null;
    if (currentTrackId != null) {
      for (final t in tracks) {
        if (t.id == currentTrackId) return t;
      }
    }
    return tracks.first;
  }

  BgmState copyWith({
    List<BgmTrack>? tracks,
    String? currentTrackId,
    bool clearCurrentTrack = false,
    bool? playing,
    int? positionMs,
    int? durationMs,
    double? volume,
    BgmLoopMode? loopMode,
    bool? sceneSwitchEnabled,
    bool? backgroundPlayback,
    BgmScene? activeScene,
    Map<BgmScene, String>? sceneBindings,
    bool? ducked,
    bool? importing,
    String? lastMessage,
    bool clearMessage = false,
  }) =>
      BgmState(
        tracks: tracks ?? this.tracks,
        currentTrackId:
            clearCurrentTrack ? null : (currentTrackId ?? this.currentTrackId),
        playing: playing ?? this.playing,
        positionMs: positionMs ?? this.positionMs,
        durationMs: durationMs ?? this.durationMs,
        volume: volume ?? this.volume,
        loopMode: loopMode ?? this.loopMode,
        sceneSwitchEnabled: sceneSwitchEnabled ?? this.sceneSwitchEnabled,
        backgroundPlayback: backgroundPlayback ?? this.backgroundPlayback,
        activeScene: activeScene ?? this.activeScene,
        sceneBindings: sceneBindings ?? this.sceneBindings,
        ducked: ducked ?? this.ducked,
        importing: importing ?? this.importing,
        lastMessage: clearMessage ? null : (lastMessage ?? this.lastMessage),
      );
}

class BgmController extends StateNotifier<BgmState> {
  static const _storageKey = 'ai_pulse_bgm_v1';
  static const _channel = MethodChannel('ai_pulse/bgm');

  Timer? _progressTimer;
  final Random _rng = Random();

  BgmController() : super(const BgmState()) {
    _bindNativeCallbacks();
    _load();
  }

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _bindNativeCallbacks() {
    if (!_isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'onBgmControl':
          final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? const {};
          final action = args['action'] as String? ?? '';
          if (action == 'next') {
            await playNext();
          } else if (action == 'prev') {
            await playPrevious();
          } else if (action == 'toggle') {
            await togglePlayPause();
          } else if (action == 'stop') {
            state = state.copyWith(playing: false, positionMs: 0);
            _syncTimer();
          }
          break;
        case 'onBgmTrackComplete':
          await playNext(fromAutoComplete: true);
          break;
        case 'onBgmStateChanged':
          final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? const {};
          _applyNativeState(args);
          break;
      }
    });
  }

  void _applyNativeState(Map<String, dynamic> map) {
    final playing = map['playing'] == true;
    final pos = (map['positionMs'] as num?)?.toInt() ?? state.positionMs;
    final dur = (map['durationMs'] as num?)?.toInt() ?? state.durationMs;
    final ducked = map['ducked'] == true;
    state = state.copyWith(
      playing: playing,
      positionMs: pos,
      durationMs: dur > 0 ? dur : state.durationMs,
      ducked: ducked,
    );
    _syncTimer();
  }

  void _syncTimer() {
    _progressTimer?.cancel();
    _progressTimer = null;
    if (state.playing && _isAndroid) {
      _progressTimer = Timer.periodic(const Duration(milliseconds: 800), (_) async {
        if (!mounted || !state.playing) return;
        try {
          final raw = await _channel.invokeMapMethod<String, dynamic>('getState');
          if (raw != null && mounted) {
            _applyNativeState(raw);
          }
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final trackList = (decoded['tracks'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => BgmTrack.fromJson(e.cast<String, dynamic>()))
            .where((t) => t.id.isNotEmpty && t.path.isNotEmpty)
            .toList();
        final rawBindings = (decoded['sceneBindings'] as Map?) ?? const {};
        final validIds = trackList.map((e) => e.id).toSet();
        final bindings = <BgmScene, String>{};
        for (final entry in rawBindings.entries) {
          final scene = BgmScene.fromKey(entry.key.toString());
          final id = entry.value?.toString() ?? '';
          if (validIds.contains(id)) {
            bindings[scene] = id;
          }
        }
        final savedCurrent = decoded['currentTrackId'] as String?;
        final nextCurrent =
            (savedCurrent != null && validIds.contains(savedCurrent))
                ? savedCurrent
                : (trackList.isNotEmpty ? trackList.first.id : null);
        final vol = ((decoded['volume'] as num?)?.toDouble() ?? 0.55).clamp(0.05, 1.0);
        final loopMode = BgmLoopMode.fromKey(decoded['loopMode'] as String?);
        final sceneSwitch = decoded['sceneSwitchEnabled'] as bool? ?? true;
        final bgPlay = decoded['backgroundPlayback'] as bool? ?? true;

        state = state.copyWith(
          tracks: trackList,
          currentTrackId: nextCurrent,
          volume: vol,
          loopMode: loopMode,
          sceneSwitchEnabled: sceneSwitch,
          backgroundPlayback: bgPlay,
          sceneBindings: bindings,
        );

        if (_isAndroid) {
          await _channel.invokeMethod('setVolume', {'volume': vol});
          await _channel.invokeMethod(
            'setLoopSingle',
            {'loopSingle': loopMode == BgmLoopMode.singleLoop},
          );
          await _channel.invokeMethod(
            'setBackgroundPlayback',
            {'enabled': bgPlay},
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'tracks': state.tracks.map((e) => e.toJson()).toList(),
        'currentTrackId': state.currentTrackId,
        'volume': state.volume,
        'loopMode': state.loopMode.key,
        'sceneSwitchEnabled': state.sceneSwitchEnabled,
        'backgroundPlayback': state.backgroundPlayback,
        'sceneBindings': {
          for (final entry in state.sceneBindings.entries)
            entry.key.key: entry.value,
        },
      };
      await prefs.setString(_storageKey, jsonEncode(payload));
    } catch (_) {}
  }

  /// Pure helper for deterministic unit-testing of next-track selection.
  static String? computeNextTrackId({
    required List<BgmTrack> tracks,
    required String? currentTrackId,
    required BgmLoopMode loopMode,
    bool forward = true,
    int? shuffleIndex,
  }) {
    if (tracks.isEmpty) return null;
    if (tracks.length == 1) return tracks.first.id;
    final idx = tracks.indexWhere((t) => t.id == currentTrackId);
    if (loopMode == BgmLoopMode.shuffle) {
      final pick = shuffleIndex ?? 0;
      final normalized = pick.abs() % tracks.length;
      if (normalized == idx) {
        return tracks[(normalized + 1) % tracks.length].id;
      }
      return tracks[normalized].id;
    }
    if (idx < 0) return tracks.first.id;
    final nextIdx = forward
        ? (idx + 1) % tracks.length
        : (idx - 1 + tracks.length) % tracks.length;
    return tracks[nextIdx].id;
  }

  /// Pure helper for resolving scene-bound track switches.
  static String? resolveSceneTrackId({
    required BgmState state,
    required BgmScene scene,
  }) {
    if (!state.sceneSwitchEnabled || !state.playing) return null;
    final bound = state.sceneBindings[scene];
    if (bound == null || bound.isEmpty) return null;
    final exists = state.tracks.any((t) => t.id == bound);
    if (!exists || bound == state.currentTrackId) return null;
    return bound;
  }

  Future<int> importLocalTracks({bool autoPlayIfIdle = false}) async {
    if (!_isAndroid) {
      state = state.copyWith(lastMessage: '本地音乐导入仅支持 Android 客户端');
      return 0;
    }
    state = state.copyWith(importing: true, clearMessage: true);
    try {
      final rawList = await _channel.invokeListMethod<dynamic>('pickBgmFiles');
      final added = <BgmTrack>[];
      final existingPaths = state.tracks.map((e) => e.path).toSet();
      if (rawList != null) {
        for (final item in rawList) {
          if (item is Map) {
            final t = BgmTrack.fromJson(item.cast<String, dynamic>());
            if (t.id.isNotEmpty && t.path.isNotEmpty && !existingPaths.contains(t.path)) {
              added.add(t);
              existingPaths.add(t.path);
            }
          }
        }
      }
      if (added.isEmpty) {
        state = state.copyWith(importing: false);
        return 0;
      }
      final nextTracks = [...state.tracks, ...added];
      final nextCurrent = state.currentTrackId ?? added.first.id;
      state = state.copyWith(
        tracks: nextTracks,
        currentTrackId: nextCurrent,
        importing: false,
        lastMessage: '已导入 ${added.length} 首本地音乐',
      );
      await _save();
      if (autoPlayIfIdle && !state.playing) {
        await playTrackById(nextCurrent);
      }
      return added.length;
    } catch (e) {
      state = state.copyWith(importing: false, lastMessage: '导入音乐失败：$e');
      return 0;
    }
  }

  Future<bool> playTrackById(String id) async {
    final track = state.tracks.where((t) => t.id == id).firstOrNull;
    if (track == null) return false;
    state = state.copyWith(
      currentTrackId: track.id,
      durationMs: track.durationMs > 0 ? track.durationMs : state.durationMs,
      clearMessage: true,
    );
    await _save();
    if (!_isAndroid) {
      state = state.copyWith(playing: true);
      return true;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('playTrack', {
            'path': track.path,
            'title': track.title,
            'artist': track.artist,
            'sceneLabel': state.activeScene.label,
            'loopSingle': state.loopMode == BgmLoopMode.singleLoop,
            'volume': state.volume,
          }) ??
          false;
      if (!ok) {
        state = state.copyWith(
          playing: false,
          lastMessage: '音频文件不可读，请尝试重新导入',
        );
      }
      _syncTimer();
      return ok;
    } catch (e) {
      state = state.copyWith(playing: false, lastMessage: '播放失败：$e');
      return false;
    }
  }

  Future<void> togglePlayPause() async {
    if (state.tracks.isEmpty) return;
    if (state.playing) {
      if (_isAndroid) {
        try {
          await _channel.invokeMethod('pause', {'keepNotification': true});
        } catch (_) {}
      }
      state = state.copyWith(playing: false);
      _syncTimer();
    } else {
      final target = state.currentTrack;
      if (target != null) {
        await playTrackById(target.id);
      }
    }
  }

  Future<void> stop() async {
    if (_isAndroid) {
      try {
        await _channel.invokeMethod('stop');
      } catch (_) {}
    }
    state = state.copyWith(playing: false, positionMs: 0);
    _syncTimer();
  }

  Future<void> playNext({bool fromAutoComplete = false}) async {
    if (state.tracks.isEmpty) return;
    if (fromAutoComplete && state.loopMode == BgmLoopMode.singleLoop) {
      final cur = state.currentTrack;
      if (cur != null) await playTrackById(cur.id);
      return;
    }
    final nextId = computeNextTrackId(
      tracks: state.tracks,
      currentTrackId: state.currentTrackId,
      loopMode: state.loopMode,
      forward: true,
      shuffleIndex: _rng.nextInt(state.tracks.length),
    );
    if (nextId != null) {
      await playTrackById(nextId);
    }
  }

  Future<void> playPrevious() async {
    if (state.tracks.isEmpty) return;
    final prevId = computeNextTrackId(
      tracks: state.tracks,
      currentTrackId: state.currentTrackId,
      loopMode: state.loopMode,
      forward: false,
      shuffleIndex: _rng.nextInt(state.tracks.length),
    );
    if (prevId != null) {
      await playTrackById(prevId);
    }
  }

  Future<void> seekTo(int positionMs) async {
    final clamped = positionMs.clamp(0, state.durationMs > 0 ? state.durationMs : positionMs);
    state = state.copyWith(positionMs: clamped);
    if (_isAndroid) {
      try {
        await _channel.invokeMethod('seekTo', {'positionMs': clamped});
      } catch (_) {}
    }
  }

  Future<void> setVolume(double v) async {
    final clamped = v.clamp(0.05, 1.0);
    state = state.copyWith(volume: clamped);
    if (_isAndroid) {
      try {
        await _channel.invokeMethod('setVolume', {'volume': clamped});
      } catch (_) {}
    }
    await _save();
  }

  Future<void> cycleLoopMode() async {
    final next = state.loopMode.next;
    state = state.copyWith(loopMode: next);
    if (_isAndroid) {
      try {
        await _channel.invokeMethod(
          'setLoopSingle',
          {'loopSingle': next == BgmLoopMode.singleLoop},
        );
      } catch (_) {}
    }
    await _save();
  }

  Future<void> setSceneSwitchEnabled(bool enabled) async {
    state = state.copyWith(sceneSwitchEnabled: enabled);
    await _save();
  }

  Future<void> setBackgroundPlayback(bool enabled) async {
    state = state.copyWith(backgroundPlayback: enabled);
    if (_isAndroid) {
      try {
        await _channel.invokeMethod('setBackgroundPlayback', {'enabled': enabled});
      } catch (_) {}
    }
    await _save();
  }

  Future<void> toggleSceneBinding(BgmScene scene, String trackId) async {
    final next = Map<BgmScene, String>.from(state.sceneBindings);
    if (next[scene] == trackId) {
      next.remove(scene);
    } else {
      next[scene] = trackId;
    }
    state = state.copyWith(sceneBindings: next);
    await _save();
  }

  Future<void> enterScene(BgmScene scene) async {
    if (state.activeScene == scene) return;
    state = state.copyWith(activeScene: scene);
    final targetId = resolveSceneTrackId(state: state, scene: scene);
    if (targetId != null) {
      await playTrackById(targetId);
    }
  }

  Future<void> removeTrack(String id) async {
    final removed = state.tracks.where((t) => t.id == id).firstOrNull;
    if (removed == null) return;
    final wasCurrent = state.currentTrackId == id;
    final wasPlaying = state.playing;
    final remaining = state.tracks.where((t) => t.id != id).toList();
    final nextBindings = Map<BgmScene, String>.from(state.sceneBindings)
      ..removeWhere((_, v) => v == id);

    if (_isAndroid) {
      try {
        await _channel.invokeMethod('deleteTrackFile', {'path': removed.path});
      } catch (_) {}
    }

    if (remaining.isEmpty) {
      state = state.copyWith(
        tracks: const [],
        clearCurrentTrack: true,
        playing: false,
        positionMs: 0,
        durationMs: 0,
        sceneBindings: nextBindings,
      );
      _syncTimer();
    } else if (wasCurrent) {
      final fallbackId = remaining.first.id;
      state = state.copyWith(
        tracks: remaining,
        currentTrackId: fallbackId,
        playing: false,
        positionMs: 0,
        sceneBindings: nextBindings,
      );
      if (wasPlaying) {
        await playTrackById(fallbackId);
      }
    } else {
      state = state.copyWith(
        tracks: remaining,
        sceneBindings: nextBindings,
      );
    }
    await _save();
  }
}

final bgmProvider = StateNotifierProvider<BgmController, BgmState>(
  (ref) => BgmController(),
);
