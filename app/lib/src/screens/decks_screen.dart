import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../decks/deck_cards.dart';
import '../decks/deck_library.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'deck_actions.dart';
import 'deck_dialog.dart';
import 'extra_study.dart';

/// Biblioteca de mazos «Academia del Distrito» (fase 4A del rediseño).
class DecksScreen extends ConsumerStatefulWidget {
  const DecksScreen({super.key});

  @override
  ConsumerState<DecksScreen> createState() => _DecksScreenState();
}

class _DecksScreenState extends ConsumerState<DecksScreen> {
  /// Vista y orden se recuerdan mientras la app sigue abierta.
  static bool? _gridPref;
  static DeckSort _sortPref = DeckSort.recent;

  final Set<String> _collapsed = {};
  final Set<String> _selected = {};
  bool _showArchived = false;
  String _filter = '';
  DeckSubject? _subject;
  DeckSort _sort = _sortPref;
  bool? _grid = _gridPref;

  bool get _selecting => _selected.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(_showArchived ? deckOverviewAllProvider : deckOverviewProvider);
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    final times = ref.watch(deckTimesProvider).value;
    final skills = ref.watch(deckSkillsProvider).value;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    // Por omisión: cuadrícula en pantallas anchas y lista en el teléfono.
    final grid = _grid ?? !narrow;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: _selecting
          ? AppBar(
              leading: IconButton(
                tooltip: 'Cancelar selección',
                icon: const Icon(Icons.close),
                onPressed: () => setState(_selected.clear),
              ),
              title: Text('${_selected.length} seleccionados'),
              actions: [
                FilledButton.icon(
                  onPressed: () => _studySelected(context),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Estudiar'),
                ),
                const SizedBox(width: 12),
              ],
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'decks-fab',
        onPressed: () => showDeckDialog(context, ref),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Nuevo mazo'),
      ),
      body: SafeArea(
        child: Column(children: [
          if (!_selecting) _header(context, narrow),
          Expanded(
            child: AsyncView(
              value: overview,
              builder: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.style_outlined,
                    title: 'Aún no tienes mazos',
                    message: 'Crea un mazo para tus tarjetas o importa un CSV.',
                    action: FilledButton.icon(
                      onPressed: () => showDeckDialog(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Crear mazo'),
                    ),
                  );
                }
                final entries = buildDeckEntries(list, visuals: visuals, times: times, skills: skills);
                final subjects = {for (final e in entries) e.subject}.toList()
                  ..sort((a, b) => a.label.compareTo(b.label));
                final query = Markup.normalizeForSearch(_filter.trim());
                final flat = query.isNotEmpty || _subject != null;
                final visible = flat
                    ? filtered(entries, _sort, query: query, subject: _subject)
                    : orderedTree(entries, _sort, collapsed: _collapsed);
                return Column(children: [
                  _toolbar(context, narrow: narrow, grid: grid, subjects: subjects),
                  Expanded(
                    child: visible.isEmpty
                        ? const EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'Ningún mazo coincide',
                            message: 'Prueba con otra palabra o quita el filtro de materia.',
                          )
                        : grid
                            ? _gridView(context, visible, flat: flat)
                            : _listView(context, visible, flat: flat),
                  ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------ cabecera

  Widget _header(BuildContext context, bool narrow) {
    final actions = narrow
        ? <Widget>[
            IconButton(
              tooltip: 'Mapa de la Academia',
              icon: const Icon(Icons.map_outlined, color: DistrictPalette.gold),
              onPressed: () => context.push('/mapa'),
            ),
            PopupMenuButton<String>(
              tooltip: 'Más opciones de mazos',
              icon: const Icon(Icons.more_vert, color: DistrictPalette.gold),
              onSelected: (v) {
                if (v == 'archivados') setState(() => _showArchived = !_showArchived);
                if (v == 'importar') context.push('/importar');
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'archivados',
                  child: Text(_showArchived ? 'Ocultar archivados' : 'Mostrar archivados'),
                ),
                const PopupMenuItem(value: 'importar', child: Text('Importar CSV')),
              ],
            ),
            const SyncBadge(),
          ]
        : <Widget>[
            IconButton(
              tooltip: 'Mapa de la Academia',
              icon: const Icon(Icons.map_outlined, color: DistrictPalette.gold),
              onPressed: () => context.push('/mapa'),
            ),
            IconButton(
              tooltip: _showArchived ? 'Ocultar archivados' : 'Mostrar archivados',
              icon: Icon(_showArchived ? Icons.inventory_2 : Icons.inventory_2_outlined, color: DistrictPalette.gold),
              onPressed: () => setState(() => _showArchived = !_showArchived),
            ),
            IconButton(
              tooltip: 'Importar CSV',
              icon: const Icon(Icons.upload_file_outlined, color: DistrictPalette.gold),
              onPressed: () => context.push('/importar'),
            ),
            const SyncBadge(),
            // La barra de estado solo cuando hay espacio de sobra.
            if (MediaQuery.sizeOf(context).width >= 1000) ...[
              const SizedBox(width: 8),
              const PlayerStatusBar(compact: true),
            ],
          ];
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 24, narrow ? 8 : 16, narrow ? 6 : 20, 4),
      child: Row(children: [
        Icon(Icons.style_rounded, color: DistrictPalette.gold, size: narrow ? 30 : 46),
        SizedBox(width: narrow ? 10 : 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('MAZOS',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: displayFont(size: narrow ? 24 : 38, weight: 700, color: DistrictPalette.gold, spacing: 2.4)),
            if (!narrow)
              Text('Tu biblioteca de conocimiento médico',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: serifFont(size: 18, weight: 500, color: DistrictPalette.ivory, italic: true)),
          ]),
        ),
        ...actions,
      ]),
    );
  }

  Widget _toolbar(BuildContext context,
      {required bool narrow, required bool grid, required List<DeckSubject> subjects}) {
    final search = TextField(
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.search, color: DistrictPalette.gold),
        hintText: 'Buscar mazos o descripciones…',
        isDense: true,
      ),
      onChanged: (v) => setState(() => _filter = v),
    );
    final subjectMenu = PopupMenuButton<DeckSubject?>(
      tooltip: 'Filtrar por materia',
      onSelected: (v) => setState(() => _subject = v),
      itemBuilder: (_) => [
        const PopupMenuItem<DeckSubject?>(value: null, child: Text('Todas las materias')),
        for (final s in subjects) PopupMenuItem<DeckSubject?>(value: s, child: Text(s.label)),
      ],
      child: _ToolChip(icon: Icons.filter_alt_outlined, label: _subject?.label ?? 'Todas las materias'),
    );
    final sortMenu = PopupMenuButton<DeckSort>(
      tooltip: 'Ordenar mazos',
      onSelected: (v) => setState(() {
        _sort = v;
        _sortPref = v;
      }),
      itemBuilder: (_) => [
        for (final s in DeckSort.values) CheckedPopupMenuItem(value: s, checked: s == _sort, child: Text(s.label)),
      ],
      child: _ToolChip(icon: Icons.swap_vert_rounded, label: _sort.label),
    );
    final viewToggle = Row(mainAxisSize: MainAxisSize.min, children: [
      _ViewButton(
        icon: Icons.grid_view_rounded,
        tooltip: 'Vista de cuadrícula',
        selected: grid,
        onPressed: () => setState(() => _grid = _gridPref = true),
      ),
      const SizedBox(width: 4),
      _ViewButton(
        icon: Icons.view_list_rounded,
        tooltip: 'Vista de lista',
        selected: !grid,
        onPressed: () => setState(() => _grid = _gridPref = false),
      ),
    ]);
    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [subjectMenu, sortMenu, viewToggle],
    );
    // Buscador arriba y controles debajo, salvo en pantallas anchas.
    final stacked = MediaQuery.sizeOf(context).width < 1000;
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 24, 6, narrow ? 12 : 24, 10),
      child: stacked
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              search,
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: controls),
            ])
          : Row(children: [
              Expanded(child: search),
              const SizedBox(width: 14),
              controls,
            ]),
    );
  }

  // --------------------------------------------------------------- vistas

  DeckCardActions _actions(BuildContext context, DeckEntry e, {required bool flat}) {
    final d = e.deck;
    final hasKids = e.overview.node.children.isNotEmpty;
    return DeckCardActions(
      // Tocar el mazo abre su ficha; «Estudiar» empieza la sesión.
      onOpen: () {
        if (_selecting) {
          _toggleSelected(d.id);
        } else {
          context.push('/mazos/${Uri.encodeComponent(d.id)}');
        }
      },
      onStudy: () => _study(context, e),
      onToggleFavorite: () => _toggleFavorite(d.id, !e.favorite),
      onLongPress: () => setState(() => _selected.add(d.id)),
      onToggleChildren: !hasKids || flat
          ? null
          : () => setState(() => _collapsed.contains(d.id) ? _collapsed.remove(d.id) : _collapsed.add(d.id)),
      menu: DeckMoreFrame(
        child: PopupMenuButton<String>(
          tooltip: 'Opciones de ${d.name}',
          icon: const Icon(Icons.more_horiz, color: DistrictPalette.gold),
          onSelected: (v) => runDeckAction(context, ref, e.overview, v),
          itemBuilder: (_) => deckMenuEntries(d),
        ),
      ),
    );
  }

  Widget _gridView(BuildContext context, List<DeckEntry> visible, {required bool flat}) {
    final now = DateTime.now();
    return LayoutBuilder(builder: (context, box) {
      final pad = box.maxWidth < 720 ? 12.0 : 24.0;
      final cols = box.maxWidth >= 1100 ? 2 : 1;
      final rows = <List<DeckEntry>>[
        for (var i = 0; i < visible.length; i += cols)
          visible.sublist(i, i + cols > visible.length ? visible.length : i + cols),
      ];
      return ListView.builder(
        padding: EdgeInsets.fromLTRB(pad, 4, pad, 96),
        itemCount: rows.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var j = 0; j < cols; j++) ...[
              if (j > 0) const SizedBox(width: 16),
              Expanded(
                child: j < rows[i].length
                    ? DeckGridCard(
                        key: ValueKey('mazo-${rows[i][j].deck.id}'),
                        entry: rows[i][j],
                        actions: _actions(context, rows[i][j], flat: flat),
                        now: now,
                        selected: _selected.contains(rows[i][j].deck.id),
                        childrenOpen: !_collapsed.contains(rows[i][j].deck.id),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ]),
        ),
      );
    });
  }

  Widget _listView(BuildContext context, List<DeckEntry> visible, {required bool flat}) {
    final now = DateTime.now();
    final narrow = MediaQuery.sizeOf(context).width < 720;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(narrow ? 10 : 24, 4, narrow ? 10 : 24, 96),
      itemCount: visible.length,
      itemBuilder: (context, i) {
        final e = visible[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: DeckListRow(
            key: ValueKey('mazo-${e.deck.id}'),
            entry: e,
            actions: _actions(context, e, flat: flat),
            now: now,
            selected: _selected.contains(e.deck.id),
            childrenOpen: !_collapsed.contains(e.deck.id),
            indent: flat ? 0 : (narrow ? 12.0 : 22.0) * e.overview.node.depth,
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- acciones

  void _toggleSelected(String id) =>
      setState(() => _selected.contains(id) ? _selected.remove(id) : _selected.add(id));

  void _study(BuildContext context, DeckEntry e) {
    if (e.counts.dueTotal > 0) {
      context.push('/estudiar?deck=${Uri.encodeQueryComponent(e.deck.id)}');
    } else {
      // Todo al día en este mazo: ofrecer cómo seguir estudiando.
      showExtraStudySheet(context, ref, deckIds: [e.deck.id]);
    }
  }

  Future<void> _toggleFavorite(String deckId, bool favorite) async {
    final db = ref.read(databaseProvider);
    try {
      final current = await db.settings.deckVisuals();
      await db.settings.saveDeckVisuals(current.withFavorite(deckId, favorite));
      ref.invalidate(deckVisualsProvider);
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar el favorito: $e');
    }
  }

  Future<void> _studySelected(BuildContext context) async {
    final ids = _selected.toList();
    setState(_selected.clear);
    final query = ids.map((id) => 'deck=${Uri.encodeQueryComponent(id)}').join('&');
    await context.push('/estudiar?$query');
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.6)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 20, color: DistrictPalette.gold),
        const SizedBox(width: 8),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14.5, color: DistrictPalette.ivory)),
        ),
        const SizedBox(width: 4),
        const Icon(Icons.expand_more, size: 18, color: DistrictPalette.gold),
      ]),
    );
  }
}

class _ViewButton extends StatelessWidget {
  const _ViewButton({required this.icon, required this.tooltip, required this.selected, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Container(
            width: 46,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: selected ? DistrictPalette.crimson.withValues(alpha: 0.8) : Colors.black.withValues(alpha: 0.35),
              border: Border.all(color: DistrictPalette.gold.withValues(alpha: selected ? 0.9 : 0.5)),
            ),
            child: Icon(icon, color: selected ? DistrictPalette.ivory : DistrictPalette.gold),
          ),
        ),
      ),
    );
  }
}
