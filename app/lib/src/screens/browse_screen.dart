import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'study_screen.dart';

/// Explorador de tarjetas «Academia del Distrito»: búsqueda, filtros, orden y
/// acciones en lote.
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key, this.initialDeckId, this.initialTag});

  final String? initialDeckId;
  final String? initialTag;

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  static const _pageSize = 60;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  late String? _deckId = widget.initialDeckId;
  late String? _tag = widget.initialTag;
  CardFilterState _state = CardFilterState.any;
  CardSort _sort = CardSort.createdDesc;
  final List<BrowseRow> _rows = [];
  final Set<String> _selected = {};
  int _total = 0;
  bool _loading = false;
  bool _hasMore = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        unawaited(_loadMore());
      }
    });
    unawaited(_reload());
  }

  @override
  void didUpdateWidget(BrowseScreen old) {
    super.didUpdateWidget(old);
    if (old.initialDeckId != widget.initialDeckId || old.initialTag != widget.initialTag) {
      _deckId = widget.initialDeckId;
      _tag = widget.initialTag;
      unawaited(_reload());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<CardQuery> _query({int offset = 0}) async {
    final db = ref.read(databaseProvider);
    Set<String>? decks;
    if (_deckId != null) decks = (await db.decks.tree()).subtreeIds(_deckId!);
    return CardQuery(
      text: _search.text,
      deckIds: decks,
      tag: _tag,
      state: _state,
      sort: _sort,
      limit: _pageSize,
      offset: offset,
    );
  }

  Future<void> _reload() async {
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _hasMore = true;
    });
    final db = ref.read(databaseProvider);
    final q = await _query();
    final rows = await db.cards.search(q);
    final total = await db.cards.count(q);
    if (!mounted || gen != _generation) return;
    setState(() {
      _rows
        ..clear()
        ..addAll(rows);
      _total = total;
      _hasMore = rows.length == _pageSize;
      _loading = false;
      _selected.removeWhere((id) => !_rows.any((r) => r.cardId == id));
    });
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    _loading = true;
    final q = await _query(offset: _rows.length);
    final rows = await ref.read(databaseProvider).cards.search(q);
    if (!mounted || gen != _generation) return;
    setState(() {
      _rows.addAll(rows);
      _hasMore = rows.length == _pageSize;
      _loading = false;
    });
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _reload);
  }

  @override
  Widget build(BuildContext context) {
    // Refrescar cuando cambian los datos (edición, estudio, sincronización).
    ref.listen(dbRevisionProvider, (_, _) => unawaited(_reload()));
    final tree = ref.watch(deckTreeProvider).value;
    final tags = ref.watch(tagCountsProvider).value ?? const <String, int>{};
    final selecting = _selected.isNotEmpty;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    final pad = narrow ? 12.0 : 24.0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: selecting
          ? AppBar(
              leading: IconButton(
                tooltip: 'Cancelar selección',
                icon: const Icon(Icons.close),
                onPressed: () => setState(_selected.clear),
              ),
              title: Text('${_selected.length} seleccionadas'),
              actions: [
                IconButton(
                  tooltip: 'Seleccionar todo lo cargado',
                  icon: const Icon(Icons.select_all),
                  onPressed: () => setState(() => _selected.addAll(_rows.map((r) => r.cardId))),
                ),
                _bulkMenu(context, tree),
              ],
            )
          : null,
      floatingActionButton: selecting
          ? null
          : FloatingActionButton(
              heroTag: 'browse-fab',
              tooltip: 'Nueva tarjeta',
              backgroundColor: DistrictPalette.crimson,
              foregroundColor: DistrictPalette.ivory,
              shape: CircleBorder(side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.85), width: 1.5)),
              onPressed: () => context.push(
                  '/nota/nueva${_deckId == null ? '' : '?deck=${Uri.encodeQueryComponent(_deckId!)}'}'),
              child: const Icon(Icons.add, size: 30),
            ),
      body: Column(children: [
        if (!selecting) SafeArea(bottom: false, child: _header(context, narrow)),
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 6, pad, 4),
          child: TextField(
            controller: _search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: DistrictPalette.gold),
              hintText: 'Buscar en preguntas, respuestas y etiquetas…',
              isDense: true,
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar',
                      icon: const Icon(Icons.clear, color: DistrictPalette.gold),
                      onPressed: () {
                        _search.clear();
                        unawaited(_reload());
                      },
                    ),
            ),
            onChanged: _onSearchChanged,
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: pad, vertical: 6),
          child: Row(children: [
            _FilterMenu<String?>(
              icon: Icons.style_outlined,
              label: _deckId == null ? 'Todos los mazos' : (tree?.deck(_deckId!)?.name ?? 'Mazo'),
              active: _deckId != null,
              options: [
                (null, 'Todos los mazos'),
                for (final n in tree?.flatten() ?? const <DeckNode>[])
                  (n.deck.id, '${'  ' * n.depth}${n.deck.name}'),
              ],
              onSelected: (v) {
                _deckId = v;
                unawaited(_reload());
              },
            ),
            _FilterMenu<String?>(
              icon: Icons.sell_outlined,
              label: _tag ?? 'Etiqueta',
              active: _tag != null,
              options: [
                (null, 'Cualquier etiqueta'),
                for (final e in tags.entries) (e.key, '${e.key} (${e.value})'),
              ],
              onSelected: (v) {
                _tag = v;
                unawaited(_reload());
              },
            ),
            _FilterMenu<CardFilterState>(
              icon: Icons.filter_alt_outlined,
              label: _stateLabel(_state),
              active: _state != CardFilterState.any,
              options: [for (final s in CardFilterState.values) (s, _stateLabel(s))],
              onSelected: (v) {
                _state = v;
                unawaited(_reload());
              },
            ),
            _FilterMenu<CardSort>(
              icon: Icons.sort_rounded,
              label: _sort.label,
              active: false,
              options: [for (final s in CardSort.values) (s, s.label)],
              onSelected: (v) {
                _sort = v;
                unawaited(_reload());
              },
            ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(pad + 2, 2, pad, 6),
          child: Row(children: [
            Text(_total == 1 ? '1 tarjeta' : '$_total tarjetas',
                style: const TextStyle(fontSize: 14, color: DistrictPalette.muted)),
            if (_loading) ...[
              const SizedBox(width: 8),
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: DistrictPalette.gold),
              ),
            ],
          ]),
        ),
        Expanded(
          child: _rows.isEmpty && !_loading
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'Sin resultados',
                  message: 'Prueba con otras palabras o quita filtros.',
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: EdgeInsets.fromLTRB(pad, 0, pad, 96),
                  itemCount: _rows.length,
                  itemBuilder: (context, i) => _tile(context, _rows[i], tree),
                ),
        ),
      ]),
    );
  }

  /// Cabecera como la de Mazos: brújula, título y estado del jugador.
  Widget _header(BuildContext context, bool narrow) {
    final wideBar = MediaQuery.sizeOf(context).width >= 1000;
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 24, narrow ? 8 : 16, narrow ? 6 : 20, 4),
      child: Row(children: [
        Icon(Icons.explore_outlined, color: DistrictPalette.gold, size: narrow ? 30 : 44),
        SizedBox(width: narrow ? 10 : 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('EXPLORAR',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: displayFont(size: narrow ? 24 : 38, weight: 700, color: DistrictPalette.gold, spacing: 2.4)),
            if (!narrow)
              Text('Busca, filtra y gestiona tus tarjetas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: serifFont(size: 18, weight: 500, color: DistrictPalette.ivory, italic: true)),
          ]),
        ),
        IconButton(
          tooltip: 'Mapa de la Academia',
          icon: const Icon(Icons.map_outlined, color: DistrictPalette.gold),
          onPressed: () => context.push('/mapa'),
        ),
        const SyncBadge(),
        // La barra de estado solo cuando hay espacio de sobra.
        if (wideBar) ...[
          const SizedBox(width: 8),
          const PlayerStatusBar(compact: true),
        ],
      ]),
    );
  }

  static String _stateLabel(CardFilterState s) => switch (s) {
        CardFilterState.any => 'Todas',
        CardFilterState.newCards => 'Nuevas',
        CardFilterState.learning => 'En aprendizaje',
        CardFilterState.review => 'En repaso',
        CardFilterState.dueToday => 'Pendientes',
        CardFilterState.suspended => 'Suspendidas',
      };

  Widget _tile(BuildContext context, BrowseRow r, DeckTree? tree) {
    final q = QueueColors.of(context);
    final selected = _selected.contains(r.cardId);
    final color = switch (r.state) {
      CardState.newCard => q.newCard,
      CardState.learning || CardState.relearning => q.learning,
      CardState.review => q.review,
    };
    final subtitle = [
      (tree?.fullName(r.deckId) ?? '').replaceAll('::', ' · '),
      r.state.label,
      if (r.state != CardState.newCard) 'vence ${Fmt.due(r.dueMs)}',
      if (r.lapses > 0) '${r.lapses} fallos',
      if (r.suspended) 'Suspendida',
      if (r.tags.isNotEmpty) r.tags.map((t) => '#$t').join(' '),
    ].where((s) => s.isNotEmpty).join(' · ');
    final Widget marker;
    if (selected) {
      marker = const Icon(Icons.check_circle_rounded, size: 20, color: DistrictPalette.gold);
    } else if (r.suspended) {
      marker = Icon(Icons.pause_circle_outline, size: 20, color: color);
    } else {
      marker = Container(
        width: 11,
        height: 11,
        margin: const EdgeInsets.only(left: 4, top: 5),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 6)],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _CardRowFrame(
        selected: selected,
        onTap: () {
          if (_selected.isNotEmpty) {
            setState(() => selected ? _selected.remove(r.cardId) : _selected.add(r.cardId));
          } else {
            context.push('/nota/${r.noteId}');
          }
        },
        onLongPress: () => setState(() => _selected.add(r.cardId)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 30, child: Align(alignment: Alignment.topLeft, child: marker)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                r.sortField.isEmpty ? '(sin texto)' : r.sortField,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  color: r.suspended ? DistrictPalette.muted : DistrictPalette.ivory,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bulkMenu(BuildContext context, DeckTree? tree) {
    return PopupMenuButton<String>(
      tooltip: 'Acciones',
      icon: const Icon(Icons.more_vert),
      onSelected: (a) => _bulk(context, a, tree),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'study', child: Text('Estudiar seleccionadas')),
        PopupMenuItem(value: 'suspend', child: Text('Suspender')),
        PopupMenuItem(value: 'unsuspend', child: Text('Reactivar')),
        PopupMenuItem(value: 'move', child: Text('Mover a mazo…')),
        PopupMenuItem(value: 'copy', child: Text('Copiar a mazo…')),
        PopupMenuItem(value: 'postpone', child: Text('Posponer…')),
        PopupMenuItem(value: 'reset', child: Text('Reiniciar progreso…')),
        PopupMenuDivider(),
        PopupMenuItem(value: 'delete', child: Text('Eliminar notas')),
      ],
    );
  }

  Future<void> _bulk(BuildContext context, String action, DeckTree? tree) async {
    final db = ref.read(databaseProvider);
    final ids = _selected.toList();
    switch (action) {
      case 'study':
        setState(_selected.clear);
        await context.push('/estudiar',
            extra: CustomStudyRequest(cardIds: ids, title: 'Tarjetas seleccionadas'));
      case 'suspend':
        await db.cards.setSuspended(ids, true);
      case 'unsuspend':
        await db.cards.setSuspended(ids, false);
      case 'move' || 'copy':
        if (tree == null) return;
        final target = await showDialog<String>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: Text(action == 'move' ? 'Mover a…' : 'Copiar a…'),
            children: [
              for (final n in tree.flatten())
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, n.deck.id),
                  child: Text('${'   ' * n.depth}${n.deck.name}'),
                ),
            ],
          ),
        );
        if (target == null) return;
        if (action == 'move') {
          await db.cards.moveToDeck(ids, target);
        } else {
          final n = await db.cards.copyToDeck(ids, target);
          if (context.mounted) showMessage(context, '$n notas copiadas');
        }
      case 'postpone':
        final days = await showDialog<int>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('Posponer'),
            children: [
              for (final d in const [1, 3, 7, 14, 30])
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, d),
                  child: Text(d == 1 ? '1 día' : '$d días'),
                ),
            ],
          ),
        );
        if (days == null) return;
        final n = await db.reviews.postpone(ids, days);
        if (context.mounted) showMessage(context, '$n tarjetas pospuestas (las nuevas no cambian)');
      case 'reset':
        if (!await confirmDialog(context,
            title: 'Reiniciar progreso',
            message: 'Las ${ids.length} tarjetas volverán a ser nuevas: se pierden su intervalo, '
                'estabilidad, dificultad, repeticiones, fallos y la fecha del próximo repaso. '
                'El historial de repasos se conserva para las estadísticas.',
            confirmLabel: 'Reiniciar',
            destructive: true)) {
          return;
        }
        await db.reviews.resetToNew(ids);
      case 'delete':
        final noteIds = _rows.where((r) => ids.contains(r.cardId)).map((r) => r.noteId).toSet();
        if (!context.mounted) return;
        if (!await confirmDialog(context,
            title: 'Eliminar ${noteIds.length} notas',
            message: 'Se eliminarán las notas y todas sus tarjetas.',
            confirmLabel: 'Eliminar',
            destructive: true)) {
          return;
        }
        for (final id in noteIds) {
          await db.notes.delete(id);
        }
    }
    if (mounted) setState(_selected.clear);
  }
}

/// Botón de filtro con menú desplegable: carmesí cuando el filtro está
/// activo, oscuro con borde dorado cuando no.
class _FilterMenu<T> extends StatelessWidget {
  const _FilterMenu({
    required this.icon,
    required this.label,
    required this.active,
    required this.options,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final bool active;
  final List<(T, String)> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: MenuAnchor(
        menuChildren: [
          for (final o in options)
            MenuItemButton(onPressed: () => onSelected(o.$1), child: Text(o.$2)),
        ],
        builder: (context, controller, _) => Semantics(
          button: true,
          selected: active,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => controller.isOpen ? controller.close() : controller.open(),
            child: Container(
              height: 40,
              constraints: const BoxConstraints(maxWidth: 260),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: active ? DistrictPalette.crimson.withValues(alpha: 0.85) : Colors.black.withValues(alpha: 0.35),
                border: Border.all(color: DistrictPalette.gold.withValues(alpha: active ? 0.9 : 0.55)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: active ? DistrictPalette.ivory : DistrictPalette.gold),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, color: DistrictPalette.ivory)),
                ),
                const SizedBox(width: 2),
                Icon(Icons.expand_more, size: 18, color: active ? DistrictPalette.ivory : DistrictPalette.gold),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fila de tarjeta: panel oscuro con borde dorado tenue (marfil y tinte
/// carmesí si está seleccionada).
class _CardRowFrame extends StatelessWidget {
  const _CardRowFrame({required this.child, required this.selected, required this.onTap, this.onLongPress});

  final Widget child;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            if (selected)
              DistrictPalette.crimson.withValues(alpha: 0.38)
            else
              const Color(0xFF0E131E).withValues(alpha: 0.86),
            const Color(0xFF07090F).withValues(alpha: 0.92),
          ],
        ),
        border: Border.all(
          color: selected ? DistrictPalette.ivory.withValues(alpha: 0.9) : DistrictPalette.gold.withValues(alpha: 0.32),
          width: selected ? 1.4 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 16, 12), child: child),
        ),
      ),
    );
  }
}
