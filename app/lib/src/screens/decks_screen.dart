import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../district/subject_art.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'deck_actions.dart';
import 'deck_dialog.dart';
import 'extra_study.dart';

class DecksScreen extends ConsumerStatefulWidget {
  const DecksScreen({super.key});

  @override
  ConsumerState<DecksScreen> createState() => _DecksScreenState();
}

class _DecksScreenState extends ConsumerState<DecksScreen> {
  final Set<String> _collapsed = {};
  final Set<String> _selected = {};
  bool _showArchived = false;
  String _filter = '';

  bool get _selecting => _selected.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(_showArchived ? deckOverviewAllProvider : deckOverviewProvider);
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
          : AppBar(
              title: const Text('Mazos'),
              // En pantallas estrechas no caben todos los botones: archivados
              // e importar pasan a un menú.
              actions: MediaQuery.sizeOf(context).width < 600
                  ? [
                      IconButton(
                        tooltip: 'Mapa de la Academia',
                        icon: const Icon(Icons.map_outlined),
                        onPressed: () => context.push('/mapa'),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Más opciones de mazos',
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
                      const SizedBox(width: 8),
                    ]
                  : [
                      IconButton(
                        tooltip: 'Mapa de la Academia',
                        icon: const Icon(Icons.map_outlined),
                        onPressed: () => context.push('/mapa'),
                      ),
                      IconButton(
                        tooltip: _showArchived ? 'Ocultar archivados' : 'Mostrar archivados',
                        icon: Icon(_showArchived ? Icons.inventory_2 : Icons.inventory_2_outlined),
                        onPressed: () => setState(() => _showArchived = !_showArchived),
                      ),
                      IconButton(
                        tooltip: 'Importar CSV',
                        icon: const Icon(Icons.upload_file_outlined),
                        onPressed: () => context.push('/importar'),
                      ),
                      const SyncBadge(),
                      const SizedBox(width: 8),
                      const PlayerStatusBar(compact: true),
                      const SizedBox(width: 12),
                    ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'decks-fab',
        onPressed: () => showDeckDialog(context, ref),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Nuevo mazo'),
      ),
      body: AsyncView(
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
          final query = Markup.normalizeForSearch(_filter);
          final visible = _visible(list, query);
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar mazo',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 96),
                itemCount: visible.length,
                itemBuilder: (context, i) => _row(context, visible[i]),
              ),
            ),
          ]);
        },
      ),
    );
  }

  List<DeckOverview> _visible(List<DeckOverview> list, String query) {
    if (query.isNotEmpty) {
      return list
          .where((d) => Markup.normalizeForSearch(d.node.deck.name).contains(query))
          .toList();
    }
    final hiddenParents = <String>{};
    final out = <DeckOverview>[];
    for (final d in list) {
      final parent = d.node.deck.parentId;
      if (parent != null && (hiddenParents.contains(parent) || _collapsed.contains(parent))) {
        hiddenParents.add(d.node.deck.id);
        continue;
      }
      out.add(d);
    }
    return out;
  }

  Widget _row(BuildContext context, DeckOverview o) {
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    final d = o.node.deck;
    final c = o.counts;
    final q = QueueColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hasChildren = o.node.children.isNotEmpty;
    final selected = _selected.contains(d.id);
    return Padding(
      padding: EdgeInsets.only(left: 12.0 * o.node.depth, bottom: 4),
      child: Card(
        color: selected ? scheme.secondaryContainer : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (_selecting) {
              setState(() => selected ? _selected.remove(d.id) : _selected.add(d.id));
            } else if (c.dueTotal > 0) {
              context.push('/estudiar?deck=${Uri.encodeQueryComponent(d.id)}');
            } else {
              // Todo al día en este mazo: ofrecer cómo seguir estudiando.
              showExtraStudySheet(context, ref, deckIds: [d.id]);
            }
          },
          onLongPress: () => setState(() => _selected.add(d.id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(children: [
              SizedBox(
                width: 40,
                child: hasChildren
                    ? IconButton(
                        tooltip: _collapsed.contains(d.id) ? 'Expandir' : 'Contraer',
                        icon: Icon(_collapsed.contains(d.id)
                            ? Icons.chevron_right
                            : Icons.expand_more),
                        onPressed: () => setState(() => _collapsed.contains(d.id)
                            ? _collapsed.remove(d.id)
                            : _collapsed.add(d.id)),
                      )
                    : null,
              ),
              SubjectBadge(subject: visuals.subjectFor(d.id, d.name), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(
                    [
                      '${c.total} tarjetas',
                      if (c.suspended > 0) '${c.suspended} suspendidas',
                      if (d.archived) 'archivado',
                      if (o.rawNew > c.newCount) '${o.rawNew - c.newCount} nuevas más mañana',
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                  if (c.total > 0) ...[
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                        child: AnimatedBar(
                          value: o.progress,
                          color: d.color == null ? DistrictColors.of(context).fire : Color(d.color!),
                          height: 5,
                          semanticsLabel: 'Progreso de ${d.name}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: '${o.seen} de ${c.total} tarjetas estudiadas al menos una vez · '
                            '${o.mature} maduras (intervalo de 21 días o más)',
                        child: Text('${(o.progress * 100).round()} %',
                            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
                      ),
                    ]),
                  ],
                ]),
              ),
              Semantics(
                label: '${c.newCount} nuevas, ${c.learning} en aprendizaje, ${c.review} repasos',
                child: ExcludeSemantics(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _num(c.newCount, q.newCard),
                    _num(c.learning, q.learning),
                    _num(c.review, q.review),
                  ]),
                ),
              ),
              _menu(context, o),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _num(int v, Color color) => SizedBox(
        width: 40,
        child: Text('$v',
            textAlign: TextAlign.end,
            style: TextStyle(
              color: v == 0 ? color.withValues(alpha: 0.35) : color,
              fontWeight: FontWeight.w700,
            )),
      );

  Widget _menu(BuildContext context, DeckOverview o) {
    final d = o.node.deck;
    return PopupMenuButton<String>(
      tooltip: 'Opciones de ${d.name}',
      onSelected: (v) => runDeckAction(context, ref, o, v),
      itemBuilder: (_) => deckMenuEntries(d),
    );
  }

  Future<void> _studySelected(BuildContext context) async {
    final ids = _selected.toList();
    setState(_selected.clear);
    final query = ids.map((id) => 'deck=${Uri.encodeQueryComponent(id)}').join('&');
    await context.push('/estudiar?$query');
  }
}
