import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Permite desactivar la salida de audio (las pruebas de widgets no tienen
/// el complemento nativo de audio).
final audioOutputEnabledProvider = Provider<bool>((_) => true);

/// Pista de la biblioteca: incluida (asset original de Repasa) o importada
/// por el usuario (biblioteca local).
class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.category,
    this.assetPath,
    this.localId,
    this.mime,
    this.durationMs,
  });

  /// `builtin:<clave>` o el id de `local_assets`.
  final String id;
  final String title;
  final String artist;
  final MusicCategory category;

  /// Ruta dentro de `assets/` (pistas incluidas).
  final String? assetPath;
  final String? localId;
  final String? mime;
  final int? durationMs;

  bool get builtin => assetPath != null;
}

/// Pistas Lo-fi originales de Repasa (CC0, compuestas con
/// `tools/audio/compose_lofi.py`).
const builtinTracks = <MusicTrack>[
  MusicTrack(
      id: 'builtin:lofi-01', title: 'Brasas en la ventana', artist: 'Repasa · original',
      category: MusicCategory.lofi, assetPath: 'audio/lofi/lofi-01.mp3', durationMs: 133000),
  MusicTrack(
      id: 'builtin:lofi-02', title: 'Lluvia sobre el distrito', artist: 'Repasa · original',
      category: MusicCategory.lofi, assetPath: 'audio/lofi/lofi-02.mp3', durationMs: 113000),
  MusicTrack(
      id: 'builtin:lofi-03', title: 'Vigilia antes del alba', artist: 'Repasa · original',
      category: MusicCategory.lofi, assetPath: 'audio/lofi/lofi-03.mp3', durationMs: 123000),
  MusicTrack(
      id: 'builtin:lofi-04', title: 'Bosque al amanecer', artist: 'Repasa · original',
      category: MusicCategory.lofi, assetPath: 'audio/lofi/lofi-04.mp3', durationMs: 119000),
  MusicTrack(
      id: 'builtin:lofi-05', title: 'Guardia nocturna', artist: 'Repasa · original',
      category: MusicCategory.lofi, assetPath: 'audio/lofi/lofi-05.mp3', durationMs: 126000),
];

/// Biblioteca completa: incluidas + importadas en este dispositivo.
final musicLibraryProvider = FutureProvider<List<MusicTrack>>((ref) async {
  ref.watch(dbRevisionProvider);
  final local = await ref.watch(databaseProvider).localAssets.list(kind: LocalAssetKind.audio);
  return [
    ...builtinTracks,
    for (final a in local)
      MusicTrack(
        id: a.id,
        title: a.title,
        artist: a.artist.isEmpty ? 'Importada' : a.artist,
        category: MusicCategory.fromName(a.category),
        localId: a.id,
        mime: a.mime,
        durationMs: a.durationMs,
      ),
  ];
});

/// Pistas de una fuente de reproducción (`anthem`, `lofi`, `mine`,
/// `favorites` o `playlist:<id>`).
List<MusicTrack> tracksForSource(String source, List<MusicTrack> lib, MusicPreferences prefs) {
  final byId = {for (final t in lib) t.id: t};
  if (source == 'favorites') {
    return [for (final id in prefs.favorites) ?byId[id]];
  }
  if (source.startsWith('playlist:')) {
    final pid = source.substring('playlist:'.length);
    final pl = prefs.playlists.where((p) => p.id == pid).firstOrNull;
    return pl == null ? const [] : [for (final id in pl.trackIds) ?byId[id]];
  }
  final cat = MusicCategory.fromName(source, MusicCategory.lofi);
  return [for (final t in lib) if (t.category == cat) t];
}

class MusicState {
  const MusicState({
    this.prefs = const MusicPreferences(),
    this.queue = const [],
    this.index = -1,
    this.current,
    this.playing = false,
    this.loading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.error,
    this.prefsLoaded = false,
  });

  final MusicPreferences prefs;
  final List<MusicTrack> queue;
  final int index;
  final MusicTrack? current;
  final bool playing;
  final bool loading;
  final Duration position;
  final Duration duration;
  final String? error;
  final bool prefsLoaded;

  double get effectiveVolume => prefs.muted ? 0 : prefs.musicVolume;

  MusicState copyWith({
    MusicPreferences? prefs,
    List<MusicTrack>? queue,
    int? index,
    MusicTrack? current,
    bool clearCurrent = false,
    bool? playing,
    bool? loading,
    Duration? position,
    Duration? duration,
    String? error,
    bool clearError = false,
    bool? prefsLoaded,
  }) =>
      MusicState(
        prefs: prefs ?? this.prefs,
        queue: queue ?? this.queue,
        index: index ?? this.index,
        current: clearCurrent ? null : (current ?? this.current),
        playing: playing ?? this.playing,
        loading: loading ?? this.loading,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        error: clearError ? null : (error ?? this.error),
        prefsLoaded: prefsLoaded ?? this.prefsLoaded,
      );
}

/// Reproductor global de música. Vive toda la sesión, así que la música
/// continúa al cambiar de pantalla, estudiar o entrar a la Arena. Un único
/// [AudioPlayer]: nunca suenan dos pistas a la vez. Nada se reproduce sin un
/// gesto del usuario (requisito de los navegadores).
class MusicController extends Notifier<MusicState> {
  AudioPlayer? _player;
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _saveTimer;
  final _rng = math.Random();
  int _loadToken = 0;

  @override
  MusicState build() {
    ref.onDispose(() {
      _saveTimer?.cancel();
      for (final s in _subs) {
        s.cancel();
      }
      _player?.dispose();
    });
    Future.microtask(_loadPrefs);
    return const MusicState();
  }

  Future<void> _loadPrefs() async {
    try {
      final p = await ref.read(databaseProvider).settings.music();
      if (!ref.mounted) return;
      final lib = await ref.read(musicLibraryProvider.future);
      if (!ref.mounted) return;
      final last = lib.where((t) => t.id == p.lastTrackId).firstOrNull;
      state = state.copyWith(prefs: p, prefsLoaded: true, current: last);
    } on Object {
      if (ref.mounted) state = state.copyWith(prefsLoaded: true);
    }
  }

  bool get _audioOn => ref.read(audioOutputEnabledProvider);

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = AudioPlayer();
    p.positionUpdater = TimerPositionUpdater(
      getPosition: p.getCurrentPosition,
      interval: const Duration(milliseconds: 250),
    );
    _subs
      ..add(p.onPositionChanged.listen((pos) {
        if (ref.mounted) state = state.copyWith(position: pos);
      }))
      ..add(p.onDurationChanged.listen((d) {
        if (!ref.mounted) return;
        state = state.copyWith(duration: d);
        final id = state.current?.localId;
        if (id != null && d.inMilliseconds > 0) {
          unawaited(ref.read(databaseProvider).localAssets.setDuration(id, d.inMilliseconds));
        }
      }))
      ..add(p.onPlayerStateChanged.listen((s) {
        if (ref.mounted) state = state.copyWith(playing: s == PlayerState.playing);
      }))
      ..add(p.onPlayerComplete.listen((_) => unawaited(_onComplete())));
    _player = p;
    return p;
  }

  // ------------------------------------------------------------ reproducción

  /// Reproduce [track] usando [queue] como lista (p. ej. toda la categoría).
  Future<void> play(MusicTrack track, {required List<MusicTrack> queue, required String source}) async {
    final q = queue.isEmpty ? [track] : queue;
    final i = q.indexWhere((t) => t.id == track.id);
    state = state.copyWith(
      queue: q,
      index: i < 0 ? 0 : i,
      prefs: state.prefs.copyWith(lastTrackId: track.id, lastSource: source),
    );
    _persist();
    await _loadAndPlay(track);
  }

  /// Reproduce la primera pista de una fuente.
  Future<void> playSource(String source) async {
    final lib = await ref.read(musicLibraryProvider.future);
    final q = tracksForSource(source, lib, state.prefs);
    if (q.isEmpty) {
      state = state.copyWith(error: source == 'anthem'
          ? 'Aún no has importado el himno. Usa «Importar» y elige tu archivo autorizado.'
          : 'No hay pistas en esta lista.');
      return;
    }
    final start = state.prefs.shuffle ? q[_rng.nextInt(q.length)] : q.first;
    await play(start, queue: q, source: source);
  }

  Future<void> _loadAndPlay(MusicTrack t) async {
    final token = ++_loadToken;
    state = state.copyWith(
      current: t,
      loading: true,
      position: Duration.zero,
      duration: Duration(milliseconds: t.durationMs ?? 0),
      clearError: true,
    );
    if (!_audioOn) {
      state = state.copyWith(loading: false);
      return;
    }
    try {
      final p = _ensurePlayer();
      await p.stop();
      await p.setReleaseMode(state.prefs.repeat == MusicRepeatMode.one ? ReleaseMode.loop : ReleaseMode.stop);
      await p.setVolume(state.effectiveVolume);
      if (t.assetPath != null) {
        await p.setSource(AssetSource(t.assetPath!));
      } else {
        final bytes = await ref.read(databaseProvider).localAssets.bytes(t.localId!);
        if (bytes == null) throw StateError('El archivo ya no está en este dispositivo.');
        if (token != _loadToken) return;
        await p.setSourceBytes(bytes, mimeType: t.mime);
      }
      if (token != _loadToken) return;
      await p.resume();
      if (ref.mounted) state = state.copyWith(loading: false);
    } on Object catch (e) {
      if (ref.mounted && token == _loadToken) {
        state = state.copyWith(
          loading: false,
          playing: false,
          error: 'No se pudo reproducir «${t.title}». Comprueba que el formato sea compatible '
              'con esta plataforma (MP3 funciona en todas). Detalle: $e',
        );
      }
    }
  }

  /// Reproducir/pausar. Sin pista cargada, empieza por la última usada.
  Future<void> toggle() async {
    final p = _player;
    if (state.playing && p != null) {
      await p.pause();
      return;
    }
    if (p != null && state.current != null && state.position > Duration.zero && !state.loading) {
      await p.resume();
      return;
    }
    final lib = await ref.read(musicLibraryProvider.future);
    final current = state.current;
    if (current != null) {
      final q = tracksForSource(state.prefs.lastSource, lib, state.prefs);
      await play(current, queue: q.any((t) => t.id == current.id) ? q : [current], source: state.prefs.lastSource);
    } else {
      await playSource(state.prefs.lastSource);
    }
  }

  Future<void> pause() async => _player?.pause();

  Future<void> next() async {
    final q = state.queue;
    if (q.isEmpty) return;
    var i = state.index;
    if (state.prefs.shuffle && q.length > 1) {
      var n = i;
      while (n == i) {
        n = _rng.nextInt(q.length);
      }
      i = n;
    } else {
      i = (i + 1) % q.length;
    }
    state = state.copyWith(index: i, prefs: state.prefs.copyWith(lastTrackId: q[i].id));
    _persist();
    await _loadAndPlay(q[i]);
  }

  Future<void> previous() async {
    final q = state.queue;
    if (q.isEmpty) return;
    if (state.position > const Duration(seconds: 4)) {
      await seek(Duration.zero);
      return;
    }
    final i = (state.index - 1 + q.length) % q.length;
    state = state.copyWith(index: i, prefs: state.prefs.copyWith(lastTrackId: q[i].id));
    _persist();
    await _loadAndPlay(q[i]);
  }

  Future<void> _onComplete() async {
    if (!ref.mounted) return;
    final q = state.queue;
    final repeat = state.prefs.repeat;
    if (repeat == MusicRepeatMode.one) return; // ReleaseMode.loop se encarga.
    final atEnd = state.index >= q.length - 1;
    if (repeat == MusicRepeatMode.off && atEnd && !state.prefs.shuffle) {
      state = state.copyWith(playing: false, position: Duration.zero);
      return;
    }
    await next();
  }

  Future<void> seek(Duration d) async {
    state = state.copyWith(position: d);
    await _player?.seek(d);
  }

  Future<void> stop() async {
    await _player?.stop();
    if (ref.mounted) state = state.copyWith(playing: false, position: Duration.zero);
  }

  // -------------------------------------------------------------- ajustes

  void setVolume(double v) {
    state = state.copyWith(prefs: state.prefs.copyWith(musicVolume: v.clamp(0.0, 1.0).toDouble(), muted: false));
    unawaited(_player?.setVolume(state.effectiveVolume));
    _persist();
  }

  void toggleMute() {
    state = state.copyWith(prefs: state.prefs.copyWith(muted: !state.prefs.muted));
    unawaited(_player?.setVolume(state.effectiveVolume));
    _persist();
  }

  void setShuffle(bool on) {
    state = state.copyWith(prefs: state.prefs.copyWith(shuffle: on));
    _persist();
  }

  void cycleRepeat() {
    final next = MusicRepeatMode.values[(state.prefs.repeat.index + 1) % MusicRepeatMode.values.length];
    state = state.copyWith(prefs: state.prefs.copyWith(repeat: next));
    unawaited(_player?.setReleaseMode(next == MusicRepeatMode.one ? ReleaseMode.loop : ReleaseMode.stop));
    _persist();
  }

  void setSfxVolume(double v) {
    state = state.copyWith(prefs: state.prefs.copyWith(sfxVolume: v.clamp(0.0, 1.0).toDouble()));
    _persist();
  }

  void setGameSounds(bool on) {
    state = state.copyWith(prefs: state.prefs.copyWith(gameSounds: on));
    _persist();
  }

  void toggleFavorite(String trackId) {
    final favs = [...state.prefs.favorites];
    if (!favs.remove(trackId)) favs.add(trackId);
    state = state.copyWith(prefs: state.prefs.copyWith(favorites: favs));
    _persist();
  }

  String createPlaylist(String name) {
    final id = ref.read(databaseProvider).ids.newId();
    final n = name.trim().isEmpty ? 'Mi lista' : name.trim();
    state = state.copyWith(
        prefs: state.prefs.copyWith(playlists: [...state.prefs.playlists, Playlist(id: id, name: n)]));
    _persist();
    return id;
  }

  void renamePlaylist(String id, String name) => _editPlaylist(id, (p) => p.copyWith(name: name.trim()));

  void deletePlaylist(String id) {
    state = state.copyWith(
        prefs: state.prefs.copyWith(playlists: [for (final p in state.prefs.playlists) if (p.id != id) p]));
    _persist();
  }

  void addToPlaylist(String id, String trackId) => _editPlaylist(
      id, (p) => p.trackIds.contains(trackId) ? p : p.copyWith(trackIds: [...p.trackIds, trackId]));

  void removeFromPlaylist(String id, String trackId) =>
      _editPlaylist(id, (p) => p.copyWith(trackIds: [for (final t in p.trackIds) if (t != trackId) t]));

  void movePlaylistTrack(String id, int from, int to) => _editPlaylist(id, (p) {
        final list = [...p.trackIds];
        if (from < 0 || from >= list.length) return p;
        final item = list.removeAt(from);
        list.insert(to.clamp(0, list.length), item);
        return p.copyWith(trackIds: list);
      });

  void _editPlaylist(String id, Playlist Function(Playlist p) edit) {
    state = state.copyWith(
      prefs: state.prefs.copyWith(playlists: [
        for (final p in state.prefs.playlists) p.id == id ? edit(p) : p,
      ]),
    );
    _persist();
  }

  /// Llamar cuando se borra una pista importada.
  Future<void> forgetTrack(String trackId) async {
    if (state.current?.id == trackId) {
      await stop();
      state = state.copyWith(clearCurrent: true);
    }
    state = state.copyWith(
      queue: [for (final t in state.queue) if (t.id != trackId) t],
      prefs: state.prefs.copyWith(
        favorites: [for (final f in state.prefs.favorites) if (f != trackId) f],
        playlists: [
          for (final p in state.prefs.playlists)
            p.copyWith(trackIds: [for (final t in p.trackIds) if (t != trackId) t]),
        ],
      ),
    );
    _persist();
  }

  void clearError() => state = state.copyWith(clearError: true);

  void _persist() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), () {
      if (!ref.mounted) return;
      unawaited(ref.read(databaseProvider).settings.saveMusic(state.prefs));
    });
  }
}

final musicControllerProvider = NotifierProvider<MusicController, MusicState>(MusicController.new);

/// Efectos de sonido del juego (volumen independiente de la música).
enum GameSfx { heal, damage, shield, victory, defeat, reveal, unlock }

class SfxPlayer {
  SfxPlayer(this._ref);

  final Ref _ref;
  final _players = <AudioPlayer>[];
  int _next = 0;

  Future<void> play(GameSfx sfx) async {
    if (!_ref.read(audioOutputEnabledProvider)) return;
    final prefs = _ref.read(musicControllerProvider).prefs;
    if (!prefs.gameSounds || prefs.sfxVolume <= 0) return;
    try {
      if (_players.length < 3) _players.add(AudioPlayer());
      final p = _players[_next % _players.length];
      _next++;
      await p.stop();
      await p.play(AssetSource('audio/sfx/${sfx.name}.wav'), volume: prefs.sfxVolume);
    } on Object {
      // Un efecto que no suena no debe interrumpir el estudio.
    }
  }

  void dispose() {
    for (final p in _players) {
      p.dispose();
    }
  }
}

final sfxProvider = Provider<SfxPlayer>((ref) {
  final s = SfxPlayer(ref);
  ref.onDispose(s.dispose);
  return s;
});
