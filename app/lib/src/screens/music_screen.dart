import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../music/music_controller.dart';
import '../music/music_import.dart';
import '../music/music_widgets.dart';
import '../state/providers.dart';
import '../widgets/common.dart';

/// Biblioteca musical: Himno de Panem (archivo del usuario), Lo-fi, pistas
/// propias, favoritas y listas personalizadas.
class MusicScreen extends ConsumerWidget {
  const MusicScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(musicLibraryProvider);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Música'),
          actions: const [PlayerStatusBar(compact: true), SizedBox(width: 12)],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(icon: Icon(Icons.flag_rounded), text: 'Himno de Panem'),
              Tab(icon: Icon(Icons.headphones_rounded), text: 'Lo-fi'),
              Tab(icon: Icon(Icons.folder_special_rounded), text: 'Mis pistas'),
              Tab(icon: Icon(Icons.favorite_rounded), text: 'Favoritas'),
              Tab(icon: Icon(Icons.queue_music_rounded), text: 'Listas'),
            ],
          ),
        ),
        body: AsyncView(
          value: lib,
          builder: (tracks) {
            final tabs = TabBarView(children: [
              _TrackList(source: 'anthem', tracks: tracks, importCategory: 'anthem'),
              _TrackList(source: 'lofi', tracks: tracks, importCategory: 'lofi'),
              _TrackList(source: 'mine', tracks: tracks, importCategory: 'mine'),
              _TrackList(source: 'favorites', tracks: tracks),
              _Playlists(tracks: tracks),
            ]);
            if (wide) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: tabs),
                const SizedBox(
                  width: 380,
                  child: SingleChildScrollView(padding: EdgeInsets.all(16), child: _NowPlaying()),
                ),
              ]);
            }
            return Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(12, 12, 12, 0), child: MiniPlayer()),
              Expanded(child: tabs),
            ]);
          },
        ),
      ),
    );
  }
}

class _NowPlaying extends ConsumerWidget {
  const _NowPlaying();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(musicControllerProvider.select((s) => s.current));
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing));
    final sfx = ref.watch(musicControllerProvider.select((s) => s.prefs.sfxVolume));
    final sounds = ref.watch(musicControllerProvider.select((s) => s.prefs.gameSounds));
    final ctl = ref.read(musicControllerProvider.notifier);
    final c = DistrictColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassPanel(
        child: Column(children: [
          TrackCover(track: current, size: 180),
          const SizedBox(height: 14),
          Text(current?.title ?? 'Nada sonando',
              textAlign: TextAlign.center,
              style: c.cinematic ? displayFont(size: 19, color: c.text) : Theme.of(context).textTheme.titleLarge),
          Text(current == null ? 'Elige una pista de la lista' : '${current.artist} · ${current.category.label}',
              textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
          const SizedBox(height: 10),
          AmbientEqualizer(playing: playing, bars: 24, height: 28),
          const SizedBox(height: 6),
          const TrackProgress(),
          const TransportControls(),
          const VolumeControl(),
        ]),
      ),
      const SizedBox(height: 14),
      GlassPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Efectos del juego', style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
          Text('Curación, daño, escudo, victoria y derrota. Volumen independiente de la música.',
              style: TextStyle(fontSize: 12, color: c.muted)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sonidos del juego'),
            value: sounds,
            onChanged: ctl.setGameSounds,
          ),
          Row(children: [
            const Icon(Icons.surround_sound_rounded),
            Expanded(
              child: Slider(
                value: sfx,
                semanticFormatterCallback: (v) => 'Volumen de efectos ${(v * 100).round()} %',
                onChanged: sounds ? ctl.setSfxVolume : null,
              ),
            ),
            Text('${(sfx * 100).round()} %'),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Text(
        'Las pistas Lo-fi incluidas son originales de Repasa (dominio público, CC0). '
        'Repasa no incluye ni descarga música de terceros: el himno y tus pistas se importan '
        'desde tus archivos y se guardan solo en este dispositivo.',
        style: TextStyle(fontSize: 12, color: c.muted),
      ),
    ]);
  }
}

class _TrackList extends ConsumerWidget {
  const _TrackList({required this.source, required this.tracks, this.importCategory});

  final String source;
  final List<MusicTrack> tracks;
  final String? importCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(musicControllerProvider.select((s) => s.prefs));
    final list = tracksForSource(source, tracks, prefs);
    final currentId = ref.watch(musicControllerProvider.select((s) => s.current?.id));
    final playing = ref.watch(musicControllerProvider.select((s) => s.playing));
    final ctl = ref.read(musicControllerProvider.notifier);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        FilledButton.icon(
          onPressed: list.isEmpty ? null : () => ctl.playSource(source),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Reproducir todo'),
        ),
        if (importCategory != null)
          OutlinedButton.icon(
            onPressed: () => importAudio(context, ref, category: importCategory!),
            icon: const Icon(Icons.file_upload_outlined),
            label: Text(importCategory == 'anthem' ? 'Importar mi archivo autorizado' : 'Importar audio'),
          ),
        Text('${list.length} ${list.length == 1 ? 'pista' : 'pistas'}'),
      ]),
    );
    if (list.isEmpty) {
      return ListView(children: [
        header,
        EmptyState(
          icon: switch (source) {
            'anthem' => Icons.flag_outlined,
            'favorites' => Icons.favorite_border_rounded,
            _ => Icons.music_off_outlined,
          },
          title: switch (source) {
            'anthem' => 'Aún no has importado el Himno de Panem',
            'favorites' => 'Sin favoritas todavía',
            _ => 'No hay pistas aquí',
          },
          message: switch (source) {
            'anthem' => 'Repasa no incluye el himno. Importa un archivo que tengas derecho a usar '
                '(MP3, WAV, OGG, M4A o FLAC, según tu plataforma).',
            'favorites' => 'Toca el corazón de una pista para guardarla aquí.',
            _ => 'Importa tus archivos MP3, WAV u OGG.',
          },
        ),
      ]);
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: list.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return header;
        final t = list[i - 1];
        final isCurrent = t.id == currentId;
        final fav = prefs.favorites.contains(t.id);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          child: GlassPanel(
            padding: EdgeInsets.zero,
            highlighted: isCurrent,
            child: ListTile(
              leading: TrackCover(track: t, size: 44),
              title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text([
                t.artist,
                if (t.durationMs != null) fmtDuration(Duration(milliseconds: t.durationMs!)),
              ].join(' · ')),
              onTap: () => ctl.play(t, queue: list, source: source),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (isCurrent) AmbientEqualizer(playing: playing, bars: 4, height: 14),
                IconButton(
                  tooltip: fav ? 'Quitar de favoritas' : 'Añadir a favoritas',
                  icon: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: fav ? DistrictPalette.crimson : null),
                  onPressed: () => ctl.toggleFavorite(t.id),
                ),
                _TrackMenu(track: t),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class _TrackMenu extends ConsumerWidget {
  const _TrackMenu({required this.track});

  final MusicTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(musicControllerProvider.select((s) => s.prefs.playlists));
    final ctl = ref.read(musicControllerProvider.notifier);
    return PopupMenuButton<String>(
      tooltip: 'Opciones de la pista',
      onSelected: (v) async {
        final db = ref.read(databaseProvider);
        if (v.startsWith('pl:')) {
          ctl.addToPlaylist(v.substring(3), track.id);
          showMessage(context, 'Añadida a la lista');
        } else if (v == 'newpl') {
          final name = await _askText(context, 'Nueva lista', 'Nombre');
          if (name != null) ctl.addToPlaylist(ctl.createPlaylist(name), track.id);
        } else if (v.startsWith('cat:')) {
          await db.localAssets.update(track.localId!, category: v.substring(4));
        } else if (v == 'rename') {
          final name = await _askText(context, 'Renombrar pista', 'Título', initial: track.title);
          if (name != null) await db.localAssets.update(track.localId!, title: name);
        } else if (v == 'delete') {
          if (!context.mounted) return;
          final ok = await confirmDialog(context,
              title: 'Eliminar «${track.title}»',
              message: 'Se borrará el archivo de este dispositivo. Tus tarjetas no se ven afectadas.',
              confirmLabel: 'Eliminar',
              destructive: true);
          if (!ok) return;
          await ctl.forgetTrack(track.id);
          await db.localAssets.delete(track.localId!);
        }
      },
      itemBuilder: (_) => [
        for (final p in playlists) PopupMenuItem(value: 'pl:${p.id}', child: Text('Añadir a «${p.name}»')),
        const PopupMenuItem(value: 'newpl', child: Text('Añadir a una lista nueva…')),
        if (!track.builtin) ...[
          const PopupMenuDivider(),
          for (final cat in MusicCategory.values)
            if (cat != track.category) PopupMenuItem(value: 'cat:${cat.name}', child: Text('Mover a ${cat.label}')),
          const PopupMenuItem(value: 'rename', child: Text('Renombrar')),
          const PopupMenuItem(value: 'delete', child: Text('Eliminar de este dispositivo')),
        ],
      ],
    );
  }
}

Future<String?> _askText(BuildContext context, String title, String label, {String initial = ''}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctl,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctl.text.trim().isEmpty ? null : ctl.text.trim()),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}

class _Playlists extends ConsumerWidget {
  const _Playlists({required this.tracks});

  final List<MusicTrack> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(musicControllerProvider.select((s) => s.prefs));
    final ctl = ref.read(musicControllerProvider.notifier);
    final byId = {for (final t in tracks) t.id: t};
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 96), children: [
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: () async {
            final name = await _askText(context, 'Nueva lista', 'Nombre');
            if (name != null) ctl.createPlaylist(name);
          },
          icon: const Icon(Icons.playlist_add_rounded),
          label: const Text('Crear lista'),
        ),
      ),
      const SizedBox(height: 12),
      if (prefs.playlists.isEmpty)
        const EmptyState(
          icon: Icons.queue_music_outlined,
          title: 'Crea tus propias listas',
          message: 'Combina Lo-fi, el himno y tus pistas. Añade canciones desde el menú ⋮ de cada pista.',
        ),
      for (final p in prefs.playlists)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassPanel(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: ExpansionTile(
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${p.trackIds.length} pistas'),
              leading: IconButton(
                tooltip: 'Reproducir «${p.name}»',
                icon: const Icon(Icons.play_circle_fill_rounded),
                onPressed: p.trackIds.isEmpty ? null : () => ctl.playSource('playlist:${p.id}'),
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'rename') {
                    final name = await _askText(context, 'Renombrar lista', 'Nombre', initial: p.name);
                    if (name != null) ctl.renamePlaylist(p.id, name);
                  } else if (v == 'delete') {
                    ctl.deletePlaylist(p.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Renombrar')),
                  PopupMenuItem(value: 'delete', child: Text('Eliminar lista')),
                ],
              ),
              children: [
                for (var i = 0; i < p.trackIds.length; i++)
                  if (byId[p.trackIds[i]] case final t?)
                    ListTile(
                      dense: true,
                      leading: TrackCover(track: t, size: 32),
                      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Subir',
                          icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                          onPressed: i == 0 ? null : () => ctl.movePlaylistTrack(p.id, i, i - 1),
                        ),
                        IconButton(
                          tooltip: 'Bajar',
                          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                          onPressed: i == p.trackIds.length - 1 ? null : () => ctl.movePlaylistTrack(p.id, i, i + 1),
                        ),
                        IconButton(
                          tooltip: 'Quitar de la lista',
                          icon: const Icon(Icons.remove_circle_outline, size: 18),
                          onPressed: () => ctl.removeFromPlaylist(p.id, t.id),
                        ),
                      ]),
                    ),
              ],
            ),
          ),
        ),
    ]);
  }
}
