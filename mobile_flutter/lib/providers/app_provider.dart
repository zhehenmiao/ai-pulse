import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_repository.dart';
import '../api/direct_llm_client.dart';
import '../models/api_models.dart';

class AppState {
  final bool loading;
  final String? error;
  final ApiRuntimeConfig config;
  final DirectLlmConfig directLlm;
  final HealthResponse? health;
  final UserSummary? summary;
  final List<TrackItem> tracks;
  final List<MistakeItem> mistakes;
  final List<GlossaryTerm> glossary;

  const AppState({
    this.loading = false,
    this.error,
    this.config = const ApiRuntimeConfig(mode: ApiMode.mock, baseUrl: 'http://localhost:8000'),
    this.directLlm = const DirectLlmConfig(),
    this.health,
    this.summary,
    this.tracks = const [],
    this.mistakes = const [],
    this.glossary = const [],
  });

  AppState copyWith({
    bool? loading,
    String? error,
    bool clearError = false,
    ApiRuntimeConfig? config,
    DirectLlmConfig? directLlm,
    HealthResponse? health,
    UserSummary? summary,
    List<TrackItem>? tracks,
    List<MistakeItem>? mistakes,
    List<GlossaryTerm>? glossary,
  }) =>
      AppState(
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        config: config ?? this.config,
        directLlm: directLlm ?? this.directLlm,
        health: health ?? this.health,
        summary: summary ?? this.summary,
        tracks: tracks ?? this.tracks,
        mistakes: mistakes ?? this.mistakes,
        glossary: glossary ?? this.glossary,
      );
}

final apiRepositoryProvider = Provider<ApiRepository>((ref) => ApiRepository());

class AppController extends StateNotifier<AppState> {
  final ApiRepository repo;

  AppController(this.repo) : super(const AppState(loading: true)) {
    bootstrap();
  }

  Future<void> bootstrap({bool forceSession = false}) async {
    final cfg = await repo.init();
    state = state.copyWith(config: cfg, directLlm: repo.directLlmConfig, clearError: true);

    // Phase 1 (~15ms, 0 network): Hydrate immediately from persisted Live disk snapshot
    // (or bundled curriculum seed) so cold launch renders the full Home/Practice/Glossary UI
    // with ZERO loading spinner!
    bool hasInstantContent = state.tracks.isNotEmpty;
    if (cfg.mode == ApiMode.live && !hasInstantContent) {
      final cached = await repo.loadCachedSnapshot();
      if (cached != null && cached.tracks.isNotEmpty) {
        hasInstantContent = true;
        state = state.copyWith(
          loading: false,
          health: cached.health ?? state.health,
          summary: cached.summary ?? state.summary,
          tracks: cached.tracks,
          mistakes: cached.mistakes,
          glossary: cached.glossary.isNotEmpty ? cached.glossary : state.glossary,
        );
      }
    }
    if (!hasInstantContent) {
      state = state.copyWith(loading: true, clearError: true);
    }

    // Phase 2: Revalidate with authoritative server (skipping guestAuth if token exists!)
    try {
      await repo.ensureSession(force: forceSession);
      final snap = await repo.fetchBootstrapSnapshot();
      state = state.copyWith(
        loading: false,
        clearError: true,
        health: snap.health,
        summary: snap.summary,
        tracks: snap.tracks,
        mistakes: snap.mistakes,
        glossary: snap.glossary,
      );
      unawaited(repo.prefetchDefaultSprint(8));
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Fast post-quiz / post-lesson refresh (skips static glossary payload).
  Future<void> refreshProgress() async {
    try {
      final snap = await repo.fetchProgressSnapshot();
      state = state.copyWith(
        clearError: true,
        summary: snap.summary,
        tracks: snap.tracks,
        mistakes: snap.mistakes,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> refreshAll() async {
    try {
      final snap = await repo.fetchBootstrapSnapshot();
      state = state.copyWith(
        clearError: true,
        health: snap.health ?? state.health,
        summary: snap.summary,
        tracks: snap.tracks,
        mistakes: snap.mistakes,
        glossary: snap.glossary,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> toggleTermMaster(String termId) async {
    final prevGlossary = state.glossary;
    final prevSummary = state.summary;
    final target = prevGlossary.where((t) => t.id == termId).firstOrNull;
    if (target != null) {
      final optimistic = !target.mastered;
      final nextCount =
          ((prevSummary?.masteredTermsCount ?? 0) + (optimistic ? 1 : -1))
              .clamp(0, prevGlossary.length);
      state = state.copyWith(
        glossary: prevGlossary
            .map((t) => t.id == termId ? t.copyWith(mastered: optimistic) : t)
            .toList(),
        summary: prevSummary?.copyWith(masteredTermsCount: nextCount),
      );
    }
    try {
      final res = await repo.toggleGlossaryMaster(termId);
      state = state.copyWith(
        glossary: state.glossary
            .map((t) => t.id == termId ? t.copyWith(mastered: res.mastered) : t)
            .toList(),
        summary: state.summary?.copyWith(masteredTermsCount: res.masteredCount),
      );
    } catch (_) {
      state = state.copyWith(glossary: prevGlossary, summary: prevSummary);
    }
  }

  Future<void> switchConfig({ApiMode? mode, String? baseUrl}) async {
    final nextCfg = await repo.updateConfig(mode: mode, baseUrl: baseUrl);
    state = state.copyWith(config: nextCfg);
    await bootstrap(forceSession: nextCfg.mode == ApiMode.live);
  }

  Future<void> saveDirectLlm(DirectLlmConfig next) async {
    final saved = await repo.updateDirectLlmConfig(next);
    state = state.copyWith(directLlm: saved);
  }

  Future<void> resetLocalMock() async {
    await repo.resetMock();
    await refreshAll();
  }
}

final appControllerProvider =
    StateNotifierProvider<AppController, AppState>((ref) {
  return AppController(ref.watch(apiRepositoryProvider));
});
