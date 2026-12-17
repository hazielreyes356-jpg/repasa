import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'study_screen.dart';

/// Ruta de una sesión normal sobre [deckIds], opcionalmente con más nuevas o
/// más repasos que el límite diario (solo para esa sesión).
String studyLocation(List<String> deckIds,
    {int extraNew = 0, int extraReviews = 0, String? examId, int? minutes}) {
  final q = [
    for (final id in deckIds) 'deck=${Uri.encodeQueryComponent(id)}',
    if (extraNew > 0) 'nuevas=$extraNew',
    if (extraReviews > 0) 'repasos=$extraReviews',
    if (examId != null) 'examen=${Uri.encodeQueryComponent(examId)}',
    if (minutes != null && minutes > 0) 'minutos=$minutes',
  ];
  return q.isEmpty ? '/estudiar' : '/estudiar?${q.join('&')}';
}

/// Lo que eligió el usuario en "Seguir estudiando".
class ExtraStudyLaunch {
  const ExtraStudyLaunch.route(String this.location, [this.extra]) : customDialogDeck = null, openCustomDialog = false;
  const ExtraStudyLaunch.customDialog(this.customDialogDeck)
      : location = null,
        extra = null,
        openCustomDialog = true;

  final String? location;
  final Object? extra;
  final bool openCustomDialog;
  final String? customDialogDeck;
}

/// Ejecuta la opción elegida. [replace]: sustituye la pantalla actual (desde
/// el resumen de una sesión, para no apilar sesiones terminadas).
Future<void> runExtraStudyLaunch(BuildContext context, WidgetRef ref, ExtraStudyLaunch l,
    {bool replace = false}) async {
  if (l.openCustomDialog) {
    await showCustomStudyDialog(context, ref, deckId: l.customDialogDeck);
    return;
  }
  final location = l.location!;
  if (replace) {
    context.pushReplacement(location, extra: l.extra);
  } else {
    await context.push(location, extra: l.extra);
  }
}

/// Hoja inferior con las opciones para seguir estudiando ([deckIds] vacío =
/// todos los mazos).
Future<void> showExtraStudySheet(BuildContext context, WidgetRef ref, {List<String> deckIds = const []}) async {
  final launch = await showModalBottomSheet<ExtraStudyLaunch>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: ExtraStudyPanel(deckIds: deckIds, onLaunch: (l) => Navigator.pop(ctx, l)),
        ),
      ),
    ),
  );
  if (launch != null && context.mounted) await runExtraStudyLaunch(context, ref, launch);
}

/// Alcance de «Seguir estudiando»: mazos, preferencias y cuántas tarjetas
/// hay para cada opción.
class ExtraStudyScope {
  const ExtraStudyScope({
    required this.roots,
    required this.expanded,
    required this.prefs,
    required this.counts,
    required this.scopeName,
  });

  /// Mazos elegidos (raíces de la sesión) y su árbol expandido.
  final List<String> roots;
  final Set<String> expanded;
  final StudyPreferences prefs;
  final ExtraStudyCounts counts;
  final String scopeName;
}

/// Calcula el alcance de «Seguir estudiando» para [deckIds] (vacío = todos
/// los mazos no archivados).
Future<ExtraStudyScope> loadExtraStudyScope(RepasaDatabase db, List<String> deckIds) async {
  final prefs = await db.settings.study();
  final tree = await db.decks.tree();
  var roots = deckIds.where((id) => tree.deck(id) != null).toList();
  if (roots.isEmpty) {
    roots = [
      for (final n in tree.flatten())
        if (n.depth == 0 && !n.deck.archived) n.deck.id,
    ];
  }
  final expanded = <String>{for (final id in roots) ...tree.subtreeIds(id)};
  // Mismos límites que la sesión normal: los del mazo si es uno solo.
  final limitDeck = roots.length == 1 ? tree.deck(roots.first) : null;
  final counts = await ExtraStudy(db).counts(deckIds: expanded, prefs: prefs, limitDeck: limitDeck);
  final scopeName = roots.length == 1
      ? '«${tree.deck(roots.first)?.name ?? ''}»'
      : (deckIds.isEmpty ? 'todos tus mazos' : '${roots.length} mazos');
  return ExtraStudyScope(roots: roots, expanded: expanded, prefs: prefs, counts: counts, scopeName: scopeName);
}

/// Opciones para seguir estudiando cuando ya no quedan pendientes. Las que
/// cuentan para FSRS y las de práctica se muestran separadas y explicadas.
class ExtraStudyPanel extends ConsumerStatefulWidget {
  const ExtraStudyPanel({super.key, required this.deckIds, required this.onLaunch});

  /// Mazos de la sesión (vacío = todos los mazos no archivados).
  final List<String> deckIds;
  final ValueChanged<ExtraStudyLaunch> onLaunch;

  @override
  ConsumerState<ExtraStudyPanel> createState() => _ExtraStudyPanelState();
}

class _ExtraStudyPanelState extends ConsumerState<ExtraStudyPanel> {
  late final Future<ExtraStudyScope> _data = _load();
  bool _busy = false;

  Future<ExtraStudyScope> _load() => loadExtraStudyScope(ref.read(databaseProvider), widget.deckIds);

  /// Tamaños ofrecidos: los de [options] menores que [n] y, si cabe, [n].
  static List<int> _sizes(int n, List<int> options) {
    final out = [for (final v in options) if (v < n) v];
    final top = n < options.last ? n : options.last;
    if (top > 0 && !out.contains(top)) out.add(top);
    return out;
  }

  Future<void> _custom(ExtraStudyScope d, Future<List<String>> Function(ExtraStudy x) ids,
      {required String title, required bool reschedule}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final list = await ids(ExtraStudy(ref.read(databaseProvider)));
      if (!mounted) return;
      if (list.isEmpty) {
        showMessage(context, 'No hay tarjetas para esa opción.');
        return;
      }
      widget.onLaunch(ExtraStudyLaunch.route(
        '/estudiar',
        CustomStudyRequest(cardIds: list, reschedule: reschedule, title: title, deckIds: d.roots),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ExtraStudyScope>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Text('No se pudieron calcular las opciones: ${snap.error}'),
          );
        }
        final d = snap.data;
        if (d == null) {
          return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
        }
        return _content(context, d);
      },
    );
  }

  Widget _content(BuildContext context, ExtraStudyScope d) {
    final c = d.counts;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final newSizes = _sizes(c.newBeyondLimit, const [10, 20, 50]);
    final hardSizes = _sizes(c.studied, const [20, 50]);
    final practiceSizes = _sizes(c.studied, const [20, 50, 100]);
    final reviewsBeyond = c.reviewsBeyondLimit > 500 ? 500 : c.reviewsBeyondLimit;
    String cards(int n) => n == 1 ? '1 tarjeta' : '$n tarjetas';

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        const Icon(Icons.trending_up_rounded, color: DistrictPalette.gold),
        const SizedBox(width: 10),
        Expanded(child: Text('¿Quieres seguir estudiando?', style: text.titleLarge)),
      ]),
      const SizedBox(height: 4),
      Text('Ya terminaste lo pendiente de hoy en ${d.scopeName}. Elige cómo continuar.',
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
      const SizedBox(height: 14),
      const _SectionLabel('Cuentan para tu progreso (FSRS)', color: DistrictPalette.good),
      _Option(
        icon: Icons.fiber_new_rounded,
        color: DistrictPalette.gold,
        title: 'Más tarjetas nuevas',
        subtitle: c.newBeyondLimit == 0
            ? 'No quedan tarjetas nuevas sin empezar.'
            : '${cards(c.newBeyondLimit)} sin empezar quedaron fuera de tu límite de hoy. '
                'Solo amplía esta sesión; tu límite diario no cambia.',
        actions: [
          for (final v in newSizes)
            _Chip(
              key: Key('extra-new-$v'),
              label: '+$v',
              onPressed: _busy
                  ? null
                  : () => widget.onLaunch(ExtraStudyLaunch.route(studyLocation(d.roots, extraNew: v))),
            ),
        ],
      ),
      if (c.reviewsBeyondLimit > 0)
        _Option(
          icon: Icons.playlist_add_check_rounded,
          color: DistrictPalette.medium,
          title: 'Repasos por encima del límite',
          subtitle: '${cards(c.reviewsBeyondLimit)} vencidas hoy quedaron fuera de tu límite diario de repasos.',
          actions: [
            _Chip(
              key: const Key('extra-reviews'),
              label: 'Hacer ${cards(reviewsBeyond)}',
              onPressed: _busy
                  ? null
                  : () => widget
                      .onLaunch(ExtraStudyLaunch.route(studyLocation(d.roots, extraReviews: reviewsBeyond))),
            ),
          ],
        ),
      _Option(
        icon: Icons.fast_forward_rounded,
        color: DistrictPalette.fire,
        title: 'Adelantar repasos',
        subtitle: c.ahead.values.every((n) => n == 0)
            ? 'No vence ninguna tarjeta en los próximos 7 días.'
            : 'Repasa antes de que venzan. FSRS sabe que es antes de tiempo y alarga menos el '
                'intervalo: útil antes de un examen, mejor no a diario.',
        actions: [
          for (final days in ExtraStudy.aheadOptions)
            _Chip(
              key: Key('extra-ahead-$days'),
              label: '${days == 1 ? 'Mañana' : '$days días'} · ${c.ahead[days] ?? 0}',
              onPressed: _busy || (c.ahead[days] ?? 0) == 0
                  ? null
                  : () => _custom(d, (x) => x.aheadIds(deckIds: d.expanded, prefs: d.prefs, days: days),
                      title: 'Adelantar repasos', reschedule: true),
            ),
        ],
      ),
      const SizedBox(height: 8),
      const _SectionLabel('Práctica (no cambia tus intervalos)', color: DistrictPalette.medium),
      _Option(
        icon: Icons.replay_rounded,
        color: DistrictPalette.veryHard,
        title: 'Repetir las que fallaste hoy',
        subtitle: c.failedToday == 0
            ? 'Hoy no marcaste ninguna como «Muy difícil».'
            : '${cards(c.failedToday)} marcadas como «Muy difícil» hoy.',
        actions: [
          if (c.failedToday > 0)
            _Chip(
              key: const Key('extra-failed'),
              label: 'Repetir',
              onPressed: _busy
                  ? null
                  : () => _custom(d, (x) => x.failedTodayIds(deckIds: d.expanded, prefs: d.prefs),
                      title: 'Falladas de hoy', reschedule: false),
            ),
        ],
      ),
      _Option(
        icon: Icons.psychology_rounded,
        color: DistrictPalette.hard,
        title: 'Las más difíciles',
        subtitle: c.studied == 0
            ? 'Todavía no has estudiado ninguna tarjeta aquí.'
            : 'Las que más olvidas y las que FSRS considera más difíciles.',
        actions: [
          for (final v in hardSizes)
            _Chip(
              key: Key('extra-hardest-$v'),
              label: cards(v),
              onPressed: _busy
                  ? null
                  : () => _custom(d, (x) => x.hardestIds(deckIds: d.expanded, limit: v),
                      title: 'Las más difíciles', reschedule: false),
            ),
        ],
      ),
      _Option(
        icon: Icons.shuffle_rounded,
        color: DistrictPalette.good,
        title: 'Práctica libre al azar',
        subtitle: c.studied == 0
            ? 'Todavía no has estudiado ninguna tarjeta aquí.'
            : 'Una mezcla de ${cards(c.studied)} que ya estudiaste.',
        actions: [
          for (final v in practiceSizes)
            _Chip(
              key: Key('extra-practice-$v'),
              label: cards(v),
              onPressed: _busy
                  ? null
                  : () => _custom(d, (x) => x.practiceIds(deckIds: d.expanded, limit: v),
                      title: 'Práctica libre', reschedule: false),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.tune),
          label: const Text('Repaso personalizado (por mazo, etiqueta o estado)'),
          onPressed: _busy
              ? null
              : () => widget.onLaunch(ExtraStudyLaunch.customDialog(d.roots.length == 1 ? d.roots.first : null)),
        ),
      ),
    ]);
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.actions,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = actions.isNotEmpty;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.16),
              border: Border.all(color: color.withValues(alpha: 0.7)),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, children: actions),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ActionChip(label: Text(label), onPressed: onPressed);
}
