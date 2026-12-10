import 'package:ai_pulse/providers/bgm_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tracks = [
    BgmTrack(id: 't1', title: 'Lobby Theme', artist: 'Local', path: '/bgm/1.mp3', durationMs: 120000),
    BgmTrack(id: 't2', title: 'Raid Boss', artist: 'Local', path: '/bgm/2.mp3', durationMs: 180000),
    BgmTrack(id: 't3', title: 'Recruit', artist: 'Local', path: '/bgm/3.mp3', durationMs: 95000),
  ];

  group('BgmController track navigation', () {
    test('cycles forward and backward cleanly in listLoop', () {
      expect(
        BgmController.computeNextTrackId(
          tracks: tracks,
          currentTrackId: 't1',
          loopMode: BgmLoopMode.listLoop,
          forward: true,
        ),
        't2',
      );
      expect(
        BgmController.computeNextTrackId(
          tracks: tracks,
          currentTrackId: 't3',
          loopMode: BgmLoopMode.listLoop,
          forward: true,
        ),
        't1',
      );
      expect(
        BgmController.computeNextTrackId(
          tracks: tracks,
          currentTrackId: 't1',
          loopMode: BgmLoopMode.listLoop,
          forward: false,
        ),
        't3',
      );
    });

    test('shuffle avoids repeating the current track when multiple tracks exist', () {
      final picked = BgmController.computeNextTrackId(
        tracks: tracks,
        currentTrackId: 't2',
        loopMode: BgmLoopMode.shuffle,
        shuffleIndex: 1, // same index as t2
      );
      expect(picked, isNot('t2'));
    });

    test('handles empty track list gracefully (no built-in tracks)', () {
      expect(
        BgmController.computeNextTrackId(
          tracks: const [],
          currentTrackId: null,
          loopMode: BgmLoopMode.listLoop,
        ),
        isNull,
      );
    });
  });

  group('BgmController scene switching', () {
    test('switches to bound scene track only when playing and enabled', () {
      const state = BgmState(
        tracks: tracks,
        currentTrackId: 't1',
        playing: true,
        sceneSwitchEnabled: true,
        sceneBindings: {
          BgmScene.lobby: 't1',
          BgmScene.raid: 't2',
        },
      );
      expect(
        BgmController.resolveSceneTrackId(state: state, scene: BgmScene.raid),
        't2',
      );
      expect(
        BgmController.resolveSceneTrackId(state: state, scene: BgmScene.lobby),
        isNull,
      );
      expect(
        BgmController.resolveSceneTrackId(state: state, scene: BgmScene.recruit),
        isNull,
      );
      expect(
        BgmController.resolveSceneTrackId(
          state: state.copyWith(playing: false),
          scene: BgmScene.raid,
        ),
        isNull,
      );
      expect(
        BgmController.resolveSceneTrackId(
          state: state.copyWith(sceneSwitchEnabled: false),
          scene: BgmScene.raid,
        ),
        isNull,
      );
    });
  });
}
