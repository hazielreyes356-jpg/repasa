import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/subject_art.dart';
import '../exams/exam_providers.dart';
import '../exams/exams_screen.dart' show daysLeftLabel, examDateLabel;
import '../home/home_kit.dart';
import '../screens/deck_actions.dart';
import '../screens/extra_study.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'deck_cards.dart';
import 'deck_library.dart';

/// Temario del mazo (submazos o temas por etiquetas) con sus cifras de FSRS.
final deckSyllabusProvider = FutureProvider.autoDispose.family<SkillNode, String>((ref, deckId) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return DeckInsightsRepository(ref.watch(databaseProvider)).syllabus(deckId, prefs: prefs);
});

/// Sesiones recientes del mazo (con submazos).
final deckSessionsProvider = FutureProvider.autoDispose.family<List<DeckSession>, String>((ref, deckId) {
  ref.watch(dbRevisionProvider);
  return DeckInsightsRepository(ref.watch(databaseProvider)).sessions(deckId);
});

/// Respuestas por día de los últimos 14 días (con submazos).
final deckDailyProvider = FutureProvider.autoDispose.family<List<DeckDay>, String>((ref, deckId) {
  ref.watch(dbRevisionProvider);
  return DeckInsightsRepository(ref.watch(databaseProvider)).daily(deckId);
});

/// Pestañas de la ficha.
enum DeckTab {
  content('Contenido', Icons.format_list_bulleted_rounded),
  stats('Estadísticas', Icons.bar_chart_rounded),
  activity('Actividad', Icons.history_rounded),
  manage('Administrar', Icons.settings_outlined);

  const DeckTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// «Hoy, 20:14», «Ayer, 09:30», «12 dic, 18:05».
String formatWhen(int ms, DateTime now) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Hoy, $hm';
  if (diff == 1) return 'Ayer, $hm';
  const months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  return '${t.day} ${months[t.month - 1]}, $hm';
}

/// «Hoy», «Ayer» o «12 dic» (encabezado de los grupos de la actividad).
String formatDayLabel(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(day.year, day.month, day.day);
  final diff = today.difference(d).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Ayer';
  const months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  return '${d.day} ${months[d.month - 1]}';
}

/// Ficha de un mazo «Academia del Distrito» (fase 4B, maqueta 2).
class DeckDetailScreen extends ConsumerStatefulWidget {
  const DeckDetailScreen({super.key, required this.deckId});

  final String deckId;

  @override
  ConsumerState<DeckDetailScreen> createState() => _DeckDetailScreenState();
}

class _DeckDetailScreenState extends ConsumerState<DeckDetailScreen> {
  DeckTab _tab = DeckTab.content;

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(deckOverviewAllProvider);
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    final times = ref.watch(deckTimesProvider).value;
    final skills = ref.watch(deckSkillsProvider).value;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: AsyncView(
          value: overview,
          builder: (list) {
            final entries = buildDeckEntries(list, visuals: visuals, times: times, skills: skills);
            DeckEntry? e;
            for (final x in entries) {
              if (x.deck.id == widget.deckId) e = x;
            }
            if (e == null) {
              return Column(children: [
                _BackBar(onBack: () => _back(context)),
                Expanded(
                  child: EmptyState(
                    icon: Icons.style_outlined,
                    title: 'Este mazo ya no existe',
                    message: 'Quizá lo eliminaste o lo moviste desde otro dispositivo.',
                    action: FilledButton(onPressed: () => _back(context), child: const Text('Volver a Mazos')),
                  ),
                ),
              ]);
            }
            return _page(context, e);
          },
        ),
      ),
    );
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/mazos');
    }
  }

  void _act(BuildContext context, DeckEntry e, String action) =>
      runDeckAction(context, ref, e.overview, action);

  void _study(BuildContext context, DeckEntry e) {
    if (e.counts.dueTotal > 0) {
      context.push('/estudiar?deck=${Uri.encodeQueryComponent(e.deck.id)}');
    } else {
      showExtraStudySheet(context, ref, deckIds: [e.deck.id]);
    }
  }

  Widget _page(BuildContext context, DeckEntry e) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 1100;
      final pad = box.maxWidth < 720 ? 12.0 : 24.0;
      final hero = _Hero(entry: e, compact: box.maxWidth < 720);
      final summary = _SummaryPanel(
        entry: e,
        onStudy: () => _study(context, e),
        onSurvival: () => _act(context, e, 'survival'),
        onCustom: () => _act(context, e, 'custom'),
      );
      final Widget tabBody = switch (_tab) {
        DeckTab.content => _ContentTab(
            entry: e,
            wide: wide,
            onSeeHistory: () => setState(() => _tab = DeckTab.activity),
          ),
        DeckTab.stats => _StatsTab(entry: e, onOpenStats: () => _act(context, e, 'stats')),
        DeckTab.activity => _ActivityTab(deckId: e.deck.id),
        DeckTab.manage => _ManageTab(entry: e, onAction: (a) => _act(context, e, a)),
      };
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(pad, 0, pad, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _BackBar(onBack: () => _back(context), parent: e.parentName),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 11, child: hero),
              const SizedBox(width: 20),
              Expanded(flex: 9, child: summary),
            ])
          else ...[
            hero,
            const SizedBox(height: 16),
            summary,
          ],
          const SizedBox(height: 18),
          _Tabs(selected: _tab, compact: box.maxWidth < 720, onSelected: (t) => setState(() => _tab = t)),
          const SizedBox(height: 14),
          tabBody,
          const SizedBox(height: 18),
          _ActionBar(entry: e, onAction: (a) => _act(context, e, a), onImport: () => context.push('/importar')),
        ]),
      );
    });
  }
}

// ------------------------------------------------------------------ cabecera

class _BackBar extends StatelessWidget {
  const _BackBar({required this.onBack, this.parent});

  final VoidCallback onBack;
  final String? parent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: DistrictPalette.ivory),
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded, color: DistrictPalette.gold),
              label: Text(
                parent == null ? 'Mazos' : 'Mazos › $parent',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: serifFont(size: 19, weight: 600),
              ),
            ),
          ),
        ),
        const SyncBadge(),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.entry, required this.compact});

  final DeckEntry entry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final d = entry.deck;
    final description = d.description.trim();
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(
        d.name.toUpperCase(),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: displayFont(size: compact ? 26 : 40, weight: 700, color: DistrictPalette.gold, spacing: 1.6),
      ),
      if (description.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(description,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: serifFont(size: compact ? 16 : 19, weight: 500, color: DistrictPalette.ivory, height: 1.25)),
      ],
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 8, children: [
        _Pill(icon: Icons.layers_outlined, text: entry.counts.total == 1 ? '1 tarjeta' : '${entry.counts.total} tarjetas'),
        _Pill(icon: Icons.local_offer_outlined, text: entry.subject.label),
        if (entry.overview.node.children.isNotEmpty)
          _Pill(
            icon: Icons.account_tree_outlined,
            text: entry.overview.node.children.length == 1
                ? '1 submazo'
                : '${entry.overview.node.children.length} submazos',
          ),
        if (d.archived) const _Pill(icon: Icons.inventory_2_outlined, text: 'Archivado'),
      ]),
    ]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SubjectMedallion(subject: entry.subject, size: compact ? 96 : 180),
      SizedBox(width: compact ? 14 : 24),
      Expanded(child: Padding(padding: EdgeInsets.only(top: compact ? 4 : 14), child: info)),
    ]);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: DistrictPalette.gold),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: DistrictPalette.ivory)),
          ),
        ]),
      ),
    );
  }
}

/// Contadores, avance, recuerdo estimado y los tres botones principales.
class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({required this.entry, required this.onStudy, required this.onSurvival, required this.onCustom});

  final DeckEntry entry;
  final VoidCallback onStudy;
  final VoidCallback onSurvival;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final o = entry.overview;
    final recall = entry.recall;
    final pct = (o.progress * 100).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      BeveledPanel(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _CountsRow(entry: entry),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, box) {
            final progress = Tooltip(
              message: '${o.seen} de ${o.counts.total} tarjetas estudiadas al menos una vez · '
                  '${o.mature} maduras (intervalo de 21 días o más)',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Avance del mazo', style: serifFont(size: 17, weight: 600, color: DistrictPalette.ivory)),
                const SizedBox(height: 4),
                Row(children: [
                  Text('$pct %', style: displayFont(size: 22, weight: 700, color: DistrictPalette.gold)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AnimatedBar(
                      value: o.progress,
                      color: DistrictPalette.gold,
                      height: 8,
                      semanticsLabel: 'Avance de ${entry.deck.name}',
                    ),
                  ),
                ]),
              ]),
            );
            final recallBox = Tooltip(
              message: 'Recuerdo medio estimado hoy por FSRS de las tarjetas ya estudiadas.',
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                  const Text('Recuerdo estimado (FSRS)', style: TextStyle(fontSize: 12, color: DistrictPalette.muted)),
                  Text(recall == null ? '—' : '${(recall * 100).round()} %',
                      style: displayFont(size: 22, weight: 700, color: DistrictPalette.gold)),
                ]),
              ),
            );
            if (box.maxWidth < 460) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                progress,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: recallBox),
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(flex: 3, child: progress),
              const SizedBox(width: 16),
              Flexible(flex: 2, child: recallBox),
            ]);
          }),
        ]),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, box) {
        final survival = _OutlineAction(icon: Icons.favorite_border_rounded, label: 'Supervivencia', onPressed: onSurvival);
        final custom = _OutlineAction(icon: Icons.tune_rounded, label: 'Repaso personalizado', onPressed: onCustom);
        final study = DeckStudyButton(entry: entry, onPressed: onStudy);
        // En el teléfono, «Estudiar» ocupa todo el ancho y los otros dos se reparten debajo.
        if (box.maxWidth < 520) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            study,
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: survival),
              const SizedBox(width: 10),
              Expanded(child: custom),
            ]),
          ]);
        }
        return Row(children: [
          Expanded(child: study),
          const SizedBox(width: 10),
          Expanded(child: survival),
          const SizedBox(width: 10),
          Expanded(child: custom),
        ]);
      }),
    ]);
  }
}

class _CountsRow extends StatelessWidget {
  const _CountsRow({required this.entry});

  final DeckEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = entry.counts;
    final q = QueueColors.of(context);
    Widget cell(int v, String label, Color color) => Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.layers_rounded, color: v == 0 ? color.withValues(alpha: 0.4) : color, size: 28),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('$v', style: displayFont(size: 24, weight: 700, color: DistrictPalette.ivory)),
                Text(label, style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted)),
              ]),
            ]),
          ),
        );
    return Semantics(
      label: 'Para hoy: ${c.newCount} nuevas, ${c.learning} en aprendizaje, ${c.review} repasos',
      child: ExcludeSemantics(
        child: Row(children: [
          cell(c.newCount, 'Nuevas', q.newCard),
          cell(c.learning, 'Aprendiendo', q.learning),
          cell(c.review, 'Repaso', q.review),
        ]),
      ),
    );
  }
}

class _OutlineAction extends StatelessWidget {
  const _OutlineAction({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: DistrictPalette.ivory,
          side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.7)),
          backgroundColor: Colors.black.withValues(alpha: 0.3),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onPressed,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20, color: DistrictPalette.gold),
            const SizedBox(width: 8),
            Text(label, style: serifFont(size: 18, weight: 600, color: DistrictPalette.ivory, height: 1.1)),
          ]),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelected, this.compact = false});

  final DeckTab selected;
  final bool compact;
  final ValueChanged<DeckTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.5))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final t in DeckTab.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                selected: t == selected,
                button: true,
                child: InkWell(
                  key: ValueKey('pestana-${t.name}'),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                  onTap: () => onSelected(t),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 16, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                      color: t == selected ? DistrictPalette.crimson.withValues(alpha: 0.75) : Colors.transparent,
                      border: t == selected ? Border.all(color: DistrictPalette.gold.withValues(alpha: 0.8)) : null,
                    ),
                    // En el teléfono solo la pestaña activa lleva texto, para que quepan las cuatro.
                    child: Tooltip(
                      message: t.label,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(t.icon, size: 20, color: t == selected ? DistrictPalette.ivory : DistrictPalette.gold),
                        if (!compact || t == selected) ...[
                          const SizedBox(width: 8),
                          Text(t.label, style: serifFont(size: 18, weight: 600, color: DistrictPalette.ivory)),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

// --------------------------------------------------------------- Contenido

class _ContentTab extends ConsumerWidget {
  const _ContentTab({required this.entry, required this.wide, required this.onSeeHistory});

  final DeckEntry entry;
  final bool wide;
  final VoidCallback onSeeHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syllabus = ref.watch(deckSyllabusProvider(entry.deck.id));
    final left = _SyllabusPanel(entry: entry, syllabus: syllabus);
    final right = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _WeakPanel(syllabus: syllabus),
      const SizedBox(height: 14),
      _RecentPanel(deckId: entry.deck.id, onSeeAll: onSeeHistory),
      const SizedBox(height: 14),
      _ExamPanel(entry: entry),
    ]);
    if (!wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 14), right]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(flex: 11, child: left),
      const SizedBox(width: 20),
      Expanded(flex: 9, child: right),
    ]);
  }
}

/// Título de panel con icono y una acción opcional a la derecha.
class _PanelTitle extends StatelessWidget {
  const _PanelTitle({required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(icon, color: DistrictPalette.gold, size: 24),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: serifFont(size: 22, weight: 700, color: DistrictPalette.gold)),
        ),
        if (trailing case final t?) ...[const SizedBox(width: 8), Flexible(child: t)],
      ]),
    );
  }
}

class _SyllabusPanel extends StatefulWidget {
  const _SyllabusPanel({required this.entry, required this.syllabus});

  final DeckEntry entry;
  final AsyncValue<SkillNode> syllabus;

  @override
  State<_SyllabusPanel> createState() => _SyllabusPanelState();
}

class _SyllabusPanelState extends State<_SyllabusPanel> {
  final Set<String> _open = {};
  bool _first = true;

  @override
  Widget build(BuildContext context) {
    final root = widget.syllabus.value;
    final items = root?.children ?? const <SkillNode>[];
    // El primer tema empieza abierto, como en la maqueta.
    if (_first && items.isNotEmpty) {
      _first = false;
      if (items.first.children.isNotEmpty) _open.add(items.first.id);
    }
    final allOpen = items.where((n) => n.children.isNotEmpty).every((n) => _open.contains(n.id));
    final expandable = items.any((n) => n.children.isNotEmpty);
    return BeveledPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _PanelTitle(
          icon: Icons.menu_book_rounded,
          title: 'Temario del mazo',
          trailing: expandable
              ? TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: DistrictPalette.ivory),
                  onPressed: () => setState(() {
                    if (allOpen) {
                      _open.clear();
                    } else {
                      _open.addAll([for (final n in items) if (n.children.isNotEmpty) n.id]);
                    }
                  }),
                  icon: Icon(allOpen ? Icons.expand_less : Icons.expand_more, color: DistrictPalette.gold),
                  label: Text(allOpen ? 'Contraer todo' : 'Expandir todo'),
                )
              : null,
        ),
        if (root == null)
          const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
        else if (items.isEmpty)
          const Text(
            'Este mazo aún no tiene temas. Se arman solos con sus submazos o, si no tiene, con '
            'etiquetas jerárquicas en sus tarjetas (por ejemplo, «Obstetricia::Tema_10_Preeclampsia»).',
            style: TextStyle(color: DistrictPalette.muted, height: 1.35),
          )
        else
          for (var i = 0; i < items.length; i++) ...[
            _TopicRow(
              number: i + 1,
              node: items[i],
              subject: widget.entry.subject,
              open: _open.contains(items[i].id),
              onToggle: items[i].children.isEmpty
                  ? null
                  : () => setState(() => _open.contains(items[i].id) ? _open.remove(items[i].id) : _open.add(items[i].id)),
            ),
            if (_open.contains(items[i].id))
              for (var j = 0; j < items[i].children.length; j++)
                _SubtopicRow(label: '${i + 1}.${j + 1}', node: items[i].children[j]),
            const SizedBox(height: 6),
          ],
      ]),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.number,
    required this.node,
    required this.subject,
    required this.open,
    required this.onToggle,
  });

  final int number;
  final SkillNode node;
  final DeckSubject subject;
  final bool open;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final s = node.stats;
    final pct = (s.coverage * 100).round();
    final deckId = node.kind == SkillNodeKind.deck ? node.deckId : null;
    return Tooltip(
      message: '${s.studied} de ${s.total} estudiadas · ${node.state.label}'
          '${s.recall == null ? '' : ' · recuerdo ${(s.recall! * 100).round()} %'}',
      child: Material(
        color: open ? DistrictPalette.crimson.withValues(alpha: 0.28) : Colors.black.withValues(alpha: 0.28),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          // Un submazo abre su propia ficha; un tema se despliega.
          onTap: deckId != null ? () => context.push('/mazos/${Uri.encodeComponent(deckId)}') : onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: LayoutBuilder(builder: (context, box) {
              final narrow = box.maxWidth < 520;
              final count = Text(s.total == 1 ? '1 tarjeta' : '${s.total} tarjetas',
                  maxLines: 1, style: const TextStyle(fontSize: 13, color: DistrictPalette.muted));
              return Row(children: [
                SizedBox(
                  width: 36,
                  child: onToggle == null
                      ? null
                      : IconButton(
                          tooltip: open ? 'Contraer' : 'Expandir',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          icon: Icon(open ? Icons.expand_more : Icons.chevron_right, color: DistrictPalette.gold),
                          onPressed: onToggle,
                        ),
                ),
                if (!narrow) ...[
                  ExcludeSemantics(child: SubjectGlyph(subject: subject, size: 26, color: DistrictPalette.fire)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('$number. ${node.title}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: serifFont(size: narrow ? 17 : 19, weight: 600, color: DistrictPalette.ivory, height: 1.15)),
                    if (narrow) count,
                  ]),
                ),
                if (!narrow) ...[const SizedBox(width: 10), count],
                const SizedBox(width: 10),
                SizedBox(
                  width: 44,
                  child: Text('$pct %',
                      textAlign: TextAlign.end, style: const TextStyle(fontSize: 13, color: DistrictPalette.ivory)),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: narrow ? 44 : 80,
                  child: AnimatedBar(value: s.coverage, color: DistrictPalette.gold, height: 6, semanticsLabel: node.title),
                ),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

class _SubtopicRow extends StatelessWidget {
  const _SubtopicRow({required this.label, required this.node});

  final String label;
  final SkillNode node;

  @override
  Widget build(BuildContext context) {
    final mastered = node.state == SkillState.mastered;
    final deckId = node.kind == SkillNodeKind.deck ? node.deckId : null;
    return InkWell(
      onTap: deckId == null ? null : () => context.push('/mazos/${Uri.encodeComponent(deckId)}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 6, 6, 6),
        child: Row(children: [
          Container(width: 6, height: 6, decoration: const BoxDecoration(color: DistrictPalette.gold, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(
            child: Text('$label ${node.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: serifFont(size: 16.5, weight: 500, color: DistrictPalette.ivory)),
          ),
          Text(node.stats.total == 1 ? '1 tarjeta' : '${node.stats.total} tarjetas',
              style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted)),
          const SizedBox(width: 12),
          Tooltip(
            message: mastered ? 'Dominado' : node.state.label,
            child: Icon(
              mastered ? Icons.check_circle_outline_rounded : Icons.circle_outlined,
              size: 20,
              color: mastered ? DistrictPalette.good : DistrictPalette.muted,
            ),
          ),
        ]),
      ),
    );
  }
}

class _WeakPanel extends StatelessWidget {
  const _WeakPanel({required this.syllabus});

  final AsyncValue<SkillNode> syllabus;

  @override
  Widget build(BuildContext context) {
    final root = syllabus.value;
    final weak = root == null ? const <SkillNode>[] : DeckInsightsRepository.weakPoints(root);
    return BeveledPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const _PanelTitle(
          icon: Icons.warning_amber_rounded,
          title: 'Puntos débiles',
          trailing: Text('Según tu historial (FSRS)', style: TextStyle(fontSize: 12, color: DistrictPalette.muted)),
        ),
        if (root == null)
          const LinearProgressIndicator(minHeight: 2)
        else if (weak.isEmpty)
          const Text(
            'Sin puntos débiles por ahora: ningún tema con 5 o más tarjetas estudiadas baja del 90 % de recuerdo.',
            style: TextStyle(color: DistrictPalette.muted, height: 1.35),
          )
        else
          for (final n in weak)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(color: DistrictPalette.crimson, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: serifFont(size: 17, weight: 500, color: DistrictPalette.ivory)),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Recuerdo estimado hoy por FSRS (${n.stats.studied} estudiadas)',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: DistrictPalette.crimson.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: DistrictPalette.crimson),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text('${(n.stats.recall! * 100).round()} %',
                          style: const TextStyle(fontSize: 13, color: DistrictPalette.ivory)),
                    ),
                  ),
                ),
              ]),
            ),
      ]),
    );
  }
}

IconData _sessionIcon(DeckSessionKind k) => switch (k) {
      DeckSessionKind.study => Icons.check_circle_outline_rounded,
      DeckSessionKind.practice => Icons.replay_rounded,
      DeckSessionKind.survival => Icons.emoji_events_outlined,
    };

class _SessionLine extends StatelessWidget {
  const _SessionLine({required this.session, required this.now});

  final DeckSession session;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final color = switch (s.kind) {
      DeckSessionKind.study => DistrictPalette.good,
      DeckSessionKind.practice => DistrictPalette.medium,
      DeckSessionKind.survival => DistrictPalette.gold,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(_sessionIcon(s.kind), color: color, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.kind.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: serifFont(size: 17, weight: 600, color: DistrictPalette.ivory)),
            Text(
              '${formatWhen(s.endMs, now)} · ${s.answered == 1 ? '1 tarjeta' : '${s.answered} tarjetas'} · '
              '${(s.recallRate * 100).round()} % recordadas',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _RecentPanel extends ConsumerWidget {
  const _RecentPanel({required this.deckId, required this.onSeeAll});

  final String deckId;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(deckSessionsProvider(deckId)).value;
    final now = DateTime.now();
    return BeveledPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _PanelTitle(
          icon: Icons.schedule_rounded,
          title: 'Actividad reciente',
          trailing: (sessions?.length ?? 0) > 3
              ? TextButton(
                  style: TextButton.styleFrom(foregroundColor: DistrictPalette.gold),
                  onPressed: onSeeAll,
                  child: const Text('Ver historial →'),
                )
              : null,
        ),
        if (sessions == null)
          const LinearProgressIndicator(minHeight: 2)
        else if (sessions.isEmpty)
          const Text('Aún no has estudiado este mazo.', style: TextStyle(color: DistrictPalette.muted))
        else
          for (final s in sessions.take(3)) _SessionLine(session: s, now: now),
      ]),
    );
  }
}

class _ExamPanel extends ConsumerWidget {
  const _ExamPanel({required this.entry});

  final DeckEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(examPlansProvider).value;
    final tree = ref.watch(deckTreeProvider).value;
    final id = entry.deck.id;
    // El examen cuenta si su temario incluye este mazo, uno de sus submazos o
    // uno de los mazos que lo contienen.
    final related = <String>{id};
    if (tree != null) {
      related.addAll(tree.subtreeIds(id));
      String? cur = tree.deck(id)?.parentId;
      final seen = <String>{};
      while (cur != null && seen.add(cur)) {
        related.add(cur);
        cur = tree.deck(cur)?.parentId;
      }
    }
    ExamPlan? plan;
    for (final p in plans ?? const <ExamPlan>[]) {
      if (p.daysLeft < 0 || !p.exam.deckIds.any(related.contains)) continue;
      if (plan == null || p.daysLeft < plan.daysLeft) plan = p;
    }
    return BeveledPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const _PanelTitle(icon: Icons.event_note_rounded, title: 'Próximo examen'),
        if (plans == null)
          const LinearProgressIndicator(minHeight: 2)
        else if (plan == null) ...[
          const Text('Ningún examen próximo incluye este mazo.', style: TextStyle(color: DistrictPalette.muted)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: DistrictPalette.ivory),
              onPressed: () => context.go('/examenes'),
              icon: const Icon(Icons.add_task_rounded, color: DistrictPalette.gold),
              label: const Text('Planear un examen'),
            ),
          ),
        ] else
          _examBody(plan),
      ]),
    );
  }

  Widget _examBody(ExamPlan plan) {
    final e = plan.exam;
    final cov = plan.facts.coverage;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        const Icon(Icons.assignment_outlined, color: DistrictPalette.gold, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(e.subject,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: serifFont(size: 20, weight: 700, color: DistrictPalette.ivory)),
            Text(examDateLabel(e.date), style: const TextStyle(fontSize: 13, color: DistrictPalette.muted)),
          ]),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _DaysPill(plan: plan),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        const Expanded(
          child: Text('Avance del temario',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: DistrictPalette.ivory)),
        ),
        Text('${(cov * 100).round()} %', style: const TextStyle(color: DistrictPalette.ivory, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 4),
      AnimatedBar(value: cov, color: DistrictPalette.gold, height: 6, semanticsLabel: 'Avance del temario de ${e.subject}'),
      const SizedBox(height: 8),
      Text(
        plan.tasks.isEmpty || plan.allDone
            ? 'Hoy: nada pendiente del plan.'
            : 'Hoy: ~${plan.estimatedMinutes} min del plan (${e.minutesPerDay} min disponibles).',
        style: const TextStyle(fontSize: 13, color: DistrictPalette.muted),
      ),
    ]);
  }
}

class _DaysPill extends StatelessWidget {
  const _DaysPill({required this.plan});

  final ExamPlan plan;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
          decoration: BoxDecoration(
            color: DistrictPalette.crimson.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.7)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              daysLeftLabel(plan.daysLeft),
              style: displayFont(size: 15, weight: 700, color: plan.daysLeft <= 3 ? DistrictPalette.fire : DistrictPalette.gold),
            ),
          ),
        );
  }
}

// ------------------------------------------------- Estadísticas, Actividad…

class _StatsTab extends ConsumerWidget {
  const _StatsTab({required this.entry, required this.onOpenStats});

  final DeckEntry entry;
  final VoidCallback onOpenStats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = entry.overview;
    final c = o.counts;
    final recall = entry.recall;
    final daily = ref.watch(deckDailyProvider(entry.deck.id)).value;
    final learning = o.seen > o.mature ? o.seen - o.mature : 0;
    final segments = <(String, int, Color)>[
      ('Maduras', o.mature, DistrictPalette.good),
      ('En aprendizaje', learning, DistrictPalette.medium),
      ('Sin empezar', o.rawNew, DistrictPalette.gold),
      ('Suspendidas', c.suspended, DistrictPalette.muted),
    ];
    final rows = <(String, String)>[
      ('Tarjetas', '${c.total}'),
      ('Estudiadas al menos una vez', '${o.seen}'),
      ('Maduras (21 días o más)', '${o.mature}'),
      ('Recuerdo estimado (FSRS)', recall == null ? '—' : '${(recall * 100).round()} %'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BeveledPanel(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const _PanelTitle(icon: Icons.donut_small_rounded, title: 'Resumen del mazo'),
          _CardsBreakdown(segments: segments),
          const SizedBox(height: 10),
          for (final (k, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(k, style: const TextStyle(color: DistrictPalette.ivory))),
                Text(v, style: const TextStyle(color: DistrictPalette.gold, fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 14),
      BeveledPanel(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const _PanelTitle(icon: Icons.bar_chart_rounded, title: 'Últimos 14 días'),
          if (daily == null)
            const LinearProgressIndicator(minHeight: 2)
          else
            _DailyChart(days: daily),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: onOpenStats,
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Ver estadísticas completas'),
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// Barra apilada con las tarjetas del mazo por estado y su leyenda.
class _CardsBreakdown extends StatelessWidget {
  const _CardsBreakdown({required this.segments});

  final List<(String, int, Color)> segments;

  @override
  Widget build(BuildContext context) {
    final total = segments.fold<int>(0, (a, s) => a + s.$2);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 12,
          child: total == 0
              ? ColoredBox(color: Colors.white.withValues(alpha: 0.08))
              : Row(children: [
                  for (final (_, n, color) in segments)
                    if (n > 0) Expanded(flex: n, child: ColoredBox(color: color)),
                ]),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 14, runSpacing: 4, children: [
        for (final (label, n, color) in segments)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text('$label · $n', style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted)),
          ]),
      ]),
    ]);
  }
}

/// Columnas con las respuestas de cada día; el color indica el recuerdo.
class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.days});

  final List<DeckDay> days;

  static const _weekday = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final total = days.fold<int>(0, (a, d) => a + d.answered);
    final recalled = days.fold<int>(0, (a, d) => a + d.recalled);
    final studied = days.where((d) => d.answered > 0).length;
    final maxN = days.fold<int>(1, (a, d) => d.answered > a ? d.answered : a);
    const barArea = 84.0;
    final now = DateTime.now();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (total == 0)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text('Todavía no hay repasos en estos 14 días.', style: TextStyle(color: DistrictPalette.muted)),
        )
      else
        SizedBox(
          height: barArea + 64,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in days)
              Expanded(
                child: Tooltip(
                  message: '${formatDayLabel(d.day, now)}: '
                      '${d.answered == 1 ? '1 tarjeta' : '${d.answered} tarjetas'}',
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    if (d.answered > 0)
                      FittedBox(
                        child: Text('${d.answered}', style: const TextStyle(fontSize: 10, color: DistrictPalette.muted)),
                      ),
                    const SizedBox(height: 2),
                    Container(
                      width: 12,
                      height: d.answered == 0 ? 3 : 4 + (barArea - 4) * d.answered / maxN,
                      decoration: BoxDecoration(
                        color: d.answered == 0
                            ? Colors.white.withValues(alpha: 0.12)
                            : (d.recalled / d.answered >= 0.8 ? DistrictPalette.good : DistrictPalette.medium),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_weekday[d.day.weekday - 1], style: const TextStyle(fontSize: 10.5, color: DistrictPalette.muted)),
                    FittedBox(
                      child: Text('${d.day.day}', style: const TextStyle(fontSize: 10.5, color: DistrictPalette.muted)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      const SizedBox(height: 6),
      Text(
        total == 0
            ? 'Estudia hoy para empezar tu racha de días.'
            : '${total == 1 ? '1 tarjeta' : '$total tarjetas'} en $studied ${studied == 1 ? 'día' : 'días'} · '
                '${(recalled * 100 / total).round()} % recordadas',
        style: const TextStyle(fontSize: 12.5, color: DistrictPalette.ivory),
      ),
    ]);
  }
}

class _ActivityTab extends ConsumerWidget {
  const _ActivityTab({required this.deckId});

  final String deckId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(deckSessionsProvider(deckId)).value;
    final now = DateTime.now();
    // Sesiones agrupadas por el día en que terminaron (ya vienen de más nueva a más vieja).
    final groups = <DateTime, List<DeckSession>>{};
    for (final s in sessions ?? const <DeckSession>[]) {
      final t = DateTime.fromMillisecondsSinceEpoch(s.endMs).toLocal();
      groups.putIfAbsent(DateTime(t.year, t.month, t.day), () => []).add(s);
    }
    return BeveledPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const _PanelTitle(icon: Icons.history_rounded, title: 'Historial de sesiones'),
        if (sessions == null)
          const LinearProgressIndicator(minHeight: 2)
        else if (sessions.isEmpty)
          const Text('Aún no has estudiado este mazo.', style: TextStyle(color: DistrictPalette.muted))
        else ...[
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Row(children: [
                Text(formatDayLabel(g.key, now).toUpperCase(),
                    style: const TextStyle(fontSize: 12, letterSpacing: 1.2, color: DistrictPalette.gold, fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                Expanded(child: Divider(color: DistrictPalette.gold.withValues(alpha: 0.3), height: 1)),
                const SizedBox(width: 10),
                Text(
                  _dayTotal(g.value),
                  style: const TextStyle(fontSize: 12, color: DistrictPalette.muted),
                ),
              ]),
            ),
            for (final s in g.value) _SessionLine(session: s, now: now),
          ],
          const SizedBox(height: 6),
          const Text(
            'Una sesión son respuestas seguidas sin pausas de más de 30 minutos. Las respuestas deshechas no cuentan.',
            style: TextStyle(fontSize: 12, color: DistrictPalette.muted),
          ),
        ],
      ]),
    );
  }

  static String _dayTotal(List<DeckSession> list) {
    final n = list.fold<int>(0, (a, s) => a + s.answered);
    return n == 1 ? '1 tarjeta' : '$n tarjetas';
  }
}

class _ManageTab extends StatelessWidget {
  const _ManageTab({required this.entry, required this.onAction});

  final DeckEntry entry;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final d = entry.deck;
    final sections = <(String, List<(String, IconData, String)>)>[
      ('Contenido', [
        ('browse', Icons.search_rounded, 'Ver y editar tarjetas'),
        ('sub', Icons.create_new_folder_outlined, 'Nuevo submazo'),
      ]),
      ('Apariencia y ajustes', [
        ('edit', Icons.edit_outlined, 'Editar nombre, descripción, color y límites'),
        ('look', Icons.palette_outlined, 'Icono e ilustración'),
      ]),
      ('Copias y exportación', [
        ('dup', Icons.copy_all_rounded, 'Duplicar'),
        ('share', Icons.folder_zip_outlined, 'Compartir como paquete (.zip)'),
        ('export', Icons.download_rounded, 'Exportar CSV'),
      ]),
      ('Zona delicada', [
        ('archive', Icons.inventory_2_outlined, d.archived ? 'Desarchivar' : 'Archivar'),
        ('delete', Icons.delete_outline_rounded, 'Eliminar'),
      ]),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (title, items) in sections) ...[
        BeveledPanel(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 2),
              child: Text(title.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: title == 'Zona delicada' ? DistrictPalette.crimson : DistrictPalette.gold,
                  )),
            ),
            for (final (action, icon, label) in items)
              ListTile(
                leading: Icon(icon, color: action == 'delete' ? DistrictPalette.crimson : DistrictPalette.gold),
                title: Text(label, style: const TextStyle(color: DistrictPalette.ivory)),
                trailing: const Icon(Icons.chevron_right_rounded, color: DistrictPalette.muted),
                onTap: () => onAction(action),
              ),
          ]),
        ),
        const SizedBox(height: 10),
      ],
    ]);
  }
}

/// Barra inferior: agregar, editar, importar, exportar y más opciones.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.entry, required this.onAction, required this.onImport});

  final DeckEntry entry;
  final ValueChanged<String> onAction;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, VoidCallback onPressed, {bool primary = false}) => SizedBox(
          height: 48,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: DistrictPalette.ivory,
              backgroundColor: primary ? DistrictPalette.crimson.withValues(alpha: 0.85) : Colors.black.withValues(alpha: 0.3),
              side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.7)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: onPressed,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: primary ? DistrictPalette.ivory : DistrictPalette.gold, size: 22),
              const SizedBox(width: 10),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: serifFont(size: 18, weight: 600, color: DistrictPalette.ivory, height: 1.1)),
              ),
            ]),
          ),
        );
    return LayoutBuilder(builder: (context, box) {
      Widget fit(Widget w) => ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth), child: w);
      return Wrap(spacing: 12, runSpacing: 10, children: [
        fit(button(Icons.add_rounded, 'Agregar tarjetas', () => onAction('add'), primary: true)),
        fit(button(Icons.edit_outlined, 'Editar mazo', () => onAction('edit'))),
        fit(button(Icons.file_download_outlined, 'Importar (CSV o paquete)', onImport)),
        fit(button(Icons.ios_share_rounded, 'Exportar CSV', () => onAction('export'))),
        DeckMoreFrame(
          child: PopupMenuButton<String>(
            tooltip: 'Más opciones de ${entry.deck.name}',
            icon: const Icon(Icons.more_horiz, color: DistrictPalette.gold),
            onSelected: onAction,
            itemBuilder: (_) => deckMenuEntries(entry.deck),
          ),
        ),
      ]);
    });
  }
}
