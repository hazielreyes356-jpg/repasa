import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../mentor/mentor_widgets.dart';
import '../state/providers.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// Análisis del ámbito (mazo o todos) y periodo elegidos.
final analysisProvider =
    FutureProvider.autoDispose.family<LearningAnalysis, (String?, AnalysisPeriod)>((ref, key) async {
  ref.watch(dbRevisionProvider);
  final db = ref.watch(databaseProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  final (deckId, period) = key;
  Set<String>? decks;
  if (deckId != null) decks = (await db.decks.tree()).subtreeIds(deckId);
  return db.analysis.analyze(prefs: prefs, period: period, deckIds: decks);
});

String _pct(double? v) => v == null ? '—' : '${(v * 100).round()} %';

/// Diferencia en puntos («+3 pts»), o null si falta un dato.
String? _points(double? now, double? before) {
  if (now == null || before == null) return null;
  final d = ((now - before) * 100).round();
  return d == 0 ? 'igual' : '${d > 0 ? '+' : '−'}${d.abs()} pts';
}

String? _change(int now, int before) {
  if (before == 0) return null;
  final d = ((now - before) * 100 / before).round();
  return d == 0 ? 'igual' : '${d > 0 ? '+' : '−'}${d.abs()} %';
}

/// ANÁLISIS DEL APRENDIZAJE (§23): todo sale del historial real. Lo
/// OBSERVADO (lo que pasó en tus repasos) y lo ESTIMADO por FSRS (lo que
/// calcula el modelo) se muestran siempre por separado, y donde no hay datos
/// suficientes se dice en lugar de inventar cifras.
class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key, this.initialDeckId});
  final String? initialDeckId;

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  late String? _deckId = widget.initialDeckId;
  AnalysisPeriod _period = AnalysisPeriod.days90;

  @override
  Widget build(BuildContext context) {
    final tree = ref.watch(deckTreeProvider).value;
    final value = ref.watch(analysisProvider((_deckId, _period)));
    return Scaffold(
      appBar: AppBar(title: const Text('Análisis del aprendizaje')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LabeledDropdown<String?>(
                label: 'Ámbito',
                value: tree?.deck(_deckId ?? '') == null ? null : _deckId,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos los mazos')),
                  for (final n in tree?.flatten() ?? const <DeckNode>[])
                    DropdownMenuItem(value: n.deck.id, child: Text('${'   ' * n.depth}${n.deck.name}')),
                ],
                onChanged: (v) => setState(() => _deckId = v),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<AnalysisPeriod>(
                  segments: [
                    for (final p in AnalysisPeriod.values) ButtonSegment(value: p, label: Text(p.label)),
                  ],
                  selected: {_period},
                  onSelectionChanged: (v) => setState(() => _period = v.first),
                ),
              ),
              const SizedBox(height: 8),
              const _Legend(),
              const SizedBox(height: 12),
              AsyncView(value: value, builder: (a) => _AnalysisBody(analysis: a)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Text(
      'OBSERVADO: lo que pasó en tus repasos. ESTIMADO: lo que calcula FSRS. Los porcentajes de '
      'retención solo aparecen con 10 repasos o más; con menos se indica «pocos datos».',
      style: TextStyle(fontSize: 12.5, color: muted),
    );
  }
}

class _AnalysisBody extends StatelessWidget {
  const _AnalysisBody({required this.analysis});
  final LearningAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    if (!a.hasHistory && a.studiedCards == 0) {
      return const EmptyState(
        icon: Icons.insights_outlined,
        title: 'Todavía no hay historial',
        message: 'Cuando estudies, aquí verás tu retención observada, la que estima FSRS y tu rendimiento '
            'por materia, tema y actividad.',
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Summary(a: a),
      _ObservedVsEstimated(a: a),
      _Intervals(a: a),
      _Subjects(a: a),
      _Topics(a: a),
      _Activities(a: a),
      _Simulation(a: a),
      _Exams(a: a),
      _Errors(a: a),
      _Skills(a: a),
    ]);
  }
}

/// Tarjeta de sección con título y aclaración opcional.
class _Section extends StatelessWidget {
  const _Section({required this.title, this.note, required this.child});
  final String title;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: t.textTheme.titleMedium),
            if (note case final n?) ...[
              const SizedBox(height: 4),
              Text(n, style: TextStyle(fontSize: 12.5, color: t.colorScheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 12),
            child,
          ]),
        ),
      ),
    );
  }
}

/// Texto atenuado para estados vacíos dentro de una sección.
class _Muted extends StatelessWidget {
  const _Muted(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant));
}

/// Cifra con su etiqueta, su tipo (observado o estimado) y la comparación.
class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, required this.kind, this.help, this.change});
  final String label;
  final String value;

  /// «Observado», «Estimado (FSRS)» o «Ahora».
  final String kind;
  final String? help;
  final String? change;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    return SizedBox(
      width: 220,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kind.toUpperCase(), style: TextStyle(fontSize: 10.5, letterSpacing: 0.6, color: muted)),
            const SizedBox(height: 2),
            Text(value, style: t.textTheme.headlineSmall),
            Text(label, style: t.textTheme.labelLarge),
            if (help case final h?) Text(h, style: TextStyle(fontSize: 12, color: muted)),
            if (change case final c?) Text(c, style: TextStyle(fontSize: 12, color: t.colorScheme.primary)),
          ]),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final cur = a.current;
    final prev = a.previous;
    final vs = prev == null ? null : 'frente a los ${a.period.label} anteriores';
    String? cmp(String? d) => d == null || vs == null ? null : '$d $vs';
    final perDay = cur.studyDays.isEmpty ? null : (cur.durationMs / 60000 / cur.studyDays.length).round();
    return _Section(
      title: 'Resumen · ${a.period == AnalysisPeriod.all ? 'todo el historial' : 'últimos ${a.period.label}'}',
      child: Wrap(spacing: 12, runSpacing: 12, children: [
        _Kpi(
          kind: 'Observado',
          label: 'Tarjetas estudiadas',
          value: '${cur.cards.length}',
          help: 'Distintas, con al menos un repaso programado',
          change: prev == null ? null : cmp(_change(cur.cards.length, prev.cards.length)),
        ),
        _Kpi(
          kind: 'Observado',
          label: 'Repasos',
          value: '${cur.reviews}',
          help: '${cur.practice} de práctica libre aparte',
          change: prev == null ? null : cmp(_change(cur.reviews, prev.reviews)),
        ),
        _Kpi(
          kind: 'Observado',
          label: 'Tiempo de estudio',
          value: Fmt.minutes(cur.durationMs),
          help: perDay == null ? 'Sin días de estudio' : '$perDay min por día de estudio (${cur.studyDays.length} días)',
          change: prev == null ? null : cmp(_change(cur.minutes, prev.minutes)),
        ),
        _Kpi(
          kind: 'Ahora',
          label: 'Pendientes hoy',
          value: '${a.pendingNow}',
          help: 'De hoy y atrasadas · ${a.newCards} nuevas sin empezar',
        ),
        _Kpi(
          kind: 'Observado',
          label: 'Retención observada',
          value: cur.retention.observed == null ? 'Pocos datos' : _pct(cur.retention.observed),
          help: '${cur.retention.reviews} repasos de tarjetas que ya estaban en repaso',
          change: cmp(_points(cur.retention.observed, prev?.retention.observed)),
        ),
        _Kpi(
          kind: 'Estimado (FSRS)',
          label: 'Retención esperada',
          value: cur.retention.expected == null ? 'Pocos datos' : _pct(cur.retention.expected),
          help: 'Lo que FSRS esperaba en esos mismos repasos',
        ),
        _Kpi(
          kind: 'Estimado (FSRS)',
          label: 'Recuerdo estimado hoy',
          value: _pct(a.estimatedNow),
          help: 'Media de las ${a.studiedCards} tarjetas estudiadas que están en repaso',
        ),
      ]),
    );
  }
}

class _ObservedVsEstimated extends StatelessWidget {
  const _ObservedVsEstimated({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final r = a.current.retention;
    final gap = _points(r.observed, r.expected);
    final hasMonthly = a.monthly.any((m) => m.$2.reviews > 0);
    return _Section(
      title: 'Retención observada frente a la estimada por FSRS',
      note: 'En cada repaso de una tarjeta que ya estaba en repaso, FSRS calculó la probabilidad de que la '
          'recordaras (estimada). La observada es la proporción que de verdad recordaste (todo salvo «Otra vez»). '
          'Si la observada queda muy por debajo de la estimada, el modelo es optimista contigo.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          r.observed == null || r.expected == null
              ? 'En este periodo aún hay pocos repasos para comparar (${r.reviews} de ${RetentionCell.minSample}).'
              : 'Observada ${_pct(r.observed)} · estimada ${_pct(r.expected)} · diferencia $gap '
                  '(${r.reviews} repasos).',
        ),
        const SizedBox(height: 12),
        Text('Últimos 12 meses (no depende del periodo elegido)', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        if (!hasMonthly)
          const _Muted('Sin repasos de tarjetas en repaso en los últimos 12 meses.')
        else
          ComparisonBarChart(
            labels: [for (final m in a.monthly) m.$1],
            observed: [for (final m in a.monthly) m.$2.observed],
            estimated: [for (final m in a.monthly) m.$2.expected],
            details: [
              for (final m in a.monthly)
                m.$2.enough
                    ? '${m.$1}: observada ${_pct(m.$2.observed)} · estimada ${_pct(m.$2.expected)} '
                        '(${m.$2.reviews} repasos)'
                    : '${m.$1}: pocos datos (${m.$2.reviews} repasos)',
            ],
            semanticLabel: 'Retención observada y estimada por mes',
          ),
      ]),
    );
  }
}

class _Intervals extends StatelessWidget {
  const _Intervals({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return _Section(
      title: 'Recuperación después de 7, 15, 30 y 90 días',
      note: 'Repasos del periodo agrupados por los días que pasaron desde el repaso anterior de esa tarjeta.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Table(
          columnWidths: const {0: FlexColumnWidth(1.4), 1: FlexColumnWidth(), 2: FlexColumnWidth()},
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(children: [
              Text('Tiempo sin repasar', style: t.textTheme.labelLarge),
              Text('Observada', style: t.textTheme.labelLarge),
              Text('Estimada (FSRS)', style: t.textTheme.labelLarge),
            ]),
            for (final b in a.intervals)
              TableRow(children: [
                Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(b.label)),
                Text(b.cell.enough ? '${_pct(b.cell.observed)} (${b.cell.reviews})' : 'Pocos datos (${b.cell.reviews})'),
                Text(_pct(b.cell.expected)),
              ]),
          ],
        ),
        const SizedBox(height: 12),
        ComparisonBarChart(
          labels: [for (final b in a.intervals) b.label],
          observed: [for (final b in a.intervals) b.cell.observed],
          estimated: [for (final b in a.intervals) b.cell.expected],
          details: [
            for (final b in a.intervals)
              b.cell.enough
                  ? '${b.label}: recordaste ${b.cell.passed} de ${b.cell.reviews} '
                      '(${_pct(b.cell.observed)}); FSRS esperaba ${_pct(b.cell.expected)}.'
                  : '${b.label}: ${b.cell.reviews} repasos, pocos para calcular un porcentaje.',
          ],
          semanticLabel: 'Retención por días sin repasar',
        ),
        const SizedBox(height: 16),
        Text('Si no repasaras desde hoy · ESTIMADO (FSRS)', style: t.textTheme.labelLarge),
        const SizedBox(height: 6),
        if (a.projection.values.every((v) => v == null))
          const _Muted('No hay tarjetas en repaso para proyectar.')
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in a.projection.entries)
              Chip(label: Text('En ${e.key} días: ${_pct(e.value)}')),
          ]),
      ]),
    );
  }
}

class _Subjects extends StatelessWidget {
  const _Subjects({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return _Section(
      title: 'Rendimiento por materia',
      note: 'Cada materia es un distrito de tu mapa de la Academia.',
      child: a.subjects.isEmpty
          ? const _Muted('No hay materias con tarjetas en este ámbito.')
          : Column(children: [
              for (final s in a.subjects)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s.name} · ${s.now.state.label}', style: Theme.of(context).textTheme.titleSmall),
                    Text(
                      'Observada: ${s.period.enough ? _pct(s.period.observed) : 'pocos datos'} '
                      '(${s.period.reviews}) · estimada al repasar: ${_pct(s.period.expected)} · '
                      'recuerdo estimado hoy: ${_pct(s.now.recall)} · ${s.reviews} repasos en el periodo',
                      style: TextStyle(color: muted),
                    ),
                  ]),
                ),
            ]),
    );
  }
}

class _Topics extends StatelessWidget {
  const _Topics({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    String line(TopicPerformance p) =>
        '${p.tag}: ${p.period.enough ? 'observada ${_pct(p.period.observed)} (${p.period.reviews})' : 'recuerdo estimado hoy ${_pct(p.now.recall)}'}';
    return _Section(
      title: 'Rendimiento por tema (etiquetas)',
      note: 'Usa la primera parte de las etiquetas de tus notas. Si las etiquetas son patologías '
          '(por ejemplo «insuficiencia_cardiaca»), esto es tu rendimiento por patología.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (a.topics.isEmpty)
          const _Muted('Ningún tema tiene 10 repasos o más en este periodo.')
        else
          ComparisonBarChart(
            labels: [for (final p in a.topics) p.tag],
            observed: [for (final p in a.topics) p.period.observed],
            estimated: [for (final p in a.topics) p.period.expected],
            details: [
              for (final p in a.topics)
                '${p.tag}: recordaste ${p.period.passed} de ${p.period.reviews} (${_pct(p.period.observed)}); '
                    'FSRS esperaba ${_pct(p.period.expected)}. Estado: ${p.now.state.label.toLowerCase()}.',
            ],
            semanticLabel: 'Retención observada y estimada por tema',
          ),
        const SizedBox(height: 16),
        Text('Conceptos consolidados', style: t.textTheme.labelLarge),
        const SizedBox(height: 4),
        if (a.consolidated.isEmpty)
          const _Muted('Ningún tema cumple aún la regla de «Dominado» del árbol de habilidades.')
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in a.consolidated) Chip(label: Text('${p.tag} · ${_pct(p.now.recall)}')),
          ]),
        const SizedBox(height: 12),
        Text('Requieren refuerzo', style: t.textTheme.labelLarge),
        const SizedBox(height: 4),
        if (a.reinforce.isEmpty)
          const _Muted('Ningún tema está en riesgo ni por debajo del 80 % observado.')
        else
          for (final p in a.reinforce) Text('• ${line(p)}'),
      ]),
    );
  }
}

class _Activities extends StatelessWidget {
  const _Activities({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = [
      scheme.primary,
      scheme.secondary,
      scheme.tertiary,
      const Color(0xFFEF6C00),
      const Color(0xFF2E7D32),
      const Color(0xFF6A1B9A),
    ];
    final any = a.activities.any((x) => x.count > 0);
    return _Section(
      title: 'Rendimiento por tipo de actividad',
      note: 'Una misma respuesta puede contar en dos filas: por ejemplo, un turno de supervivencia también es '
          'un repaso de FSRS. El simulador, los combates y el modo Feynman no dependen del ámbito por mazo.',
      child: !any
          ? const _Muted('Sin actividad en este periodo.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StackedBar(parts: [
                for (var i = 0; i < a.activities.length; i++)
                  (a.activities[i].kind.label, a.activities[i].count, colors[i % colors.length]),
              ]),
              const SizedBox(height: 12),
              for (final x in a.activities)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${x.kind.label}: ${x.count} ${x.unit}'
                    '${x.correct == null || x.count == 0 ? '' : ' · ${x.correct} bien (${_pct(x.rate)})'}'
                    '${x.kind == ActivityKind.boss && a.bossBattles > 0 ? ' · ${a.bossBattles} combates, ${a.bossWon} ganados' : ''}',
                  ),
                ),
            ]),
    );
  }
}

class _Simulation extends StatelessWidget {
  const _Simulation({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final s = a.simulation;
    String tally(Tally t) => t.n == 0 ? 'sin decisiones' : '${t.ok} de ${t.n}${t.rate == null ? '' : ' (${_pct(t.rate)})'}';
    final dx = s.bySkill[ClinicalSkill.diferencial]!;
    return _Section(
      title: 'Precisión en el simulador clínico',
      note: 'Casos ficticios del simulador. Los porcentajes aparecen con ${Tally.minSample} decisiones o más.',
      child: s.decisions.n == 0
          ? const _Muted('Aún no has jugado casos en este periodo.')
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Decisiones correctas: ${tally(s.decisions)} en ${s.runs} '
                  '${s.runs == 1 ? 'partida' : 'partidas'}.'),
              Text('Precisión diagnóstica (diagnóstico diferencial): ${tally(dx)}.'),
              const SizedBox(height: 8),
              for (final m in ClinicalMode.values) Text('• ${m.label}: ${tally(s.byMode[m]!)}'),
              for (final k in ClinicalSkill.values)
                if (k != ClinicalSkill.diferencial) Text('• ${k.label}: ${tally(s.bySkill[k]!)}'),
              if (s.useful + s.extra + s.missed > 0) ...[
                const SizedBox(height: 8),
                Text('Estudios: ${s.useful} útiles pedidos, ${s.extra} innecesarios y ${s.missed} útiles que faltaron.'),
              ],
            ]),
    );
  }
}

class _Exams extends StatelessWidget {
  const _Exams({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final graded = [for (final e in a.exams) if (e.result != null) e.result!];
    final mean = graded.isEmpty ? null : graded.map((r) => r.fraction).reduce((x, y) => x + y) / graded.length;
    return _Section(
      title: 'Resultados de exámenes',
      note: 'Calificaciones reales que registras en Exámenes (menú del examen → «Registrar calificación»).',
      child: a.exams.isEmpty
          ? const _Muted('Aún no hay exámenes pasados.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (mean != null)
                Text('Promedio: ${_pct(mean)} en ${graded.length} '
                    '${graded.length == 1 ? 'examen' : 'exámenes'} con calificación.'),
              for (final e in a.exams)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: Text('${e.subject} · ${e.dateText}')),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        e.result == null ? 'Sin calificación' : '${e.result!.text} (${_pct(e.result!.fraction)})',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ]),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: () => context.go('/examenes'), child: const Text('Ir a Exámenes')),
              ),
            ]),
    );
  }
}

class _Errors extends StatelessWidget {
  const _Errors({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    final e = a.errors;
    final types = e.byType.entries.where((x) => x.value > 0).toList()..sort((x, y) => y.value.compareTo(x.value));
    return _Section(
      title: 'Errores frecuentes',
      note: 'Tarjetas que fallaste («Otra vez») en el periodo y el motivo que les asignaste.',
      child: e.total == 0
          ? const _Muted('Sin errores en este periodo.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${e.total} ${e.total == 1 ? 'tarjeta fallada' : 'tarjetas falladas'}.'),
              const SizedBox(height: 4),
              for (final t in types) Text('• ${t.key?.label ?? 'Sin clasificar'}: ${t.value}'),
              const SizedBox(height: 8),
              Text('Las que más fallas', style: Theme.of(context).textTheme.labelLarge),
              for (final x in e.top)
                Text('• ${plainFront(x.front)} — ${x.fails} ${x.fails == 1 ? 'fallo' : 'fallos'}',
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: () => context.push('/errores'), child: const Text('Abrir registro de errores')),
              ),
            ]),
    );
  }
}

class _Skills extends StatelessWidget {
  const _Skills({required this.a});
  final LearningAnalysis a;

  @override
  Widget build(BuildContext context) {
    Widget states(String title, Map<SkillState, int> m) {
      final shown = [for (final s in SkillState.values) if ((m[s] ?? 0) > 0) s];
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        if (shown.isEmpty)
          const _Muted('Sin datos.')
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in shown) Chip(label: Text('${s.label}: ${m[s]}')),
          ]),
      ]);
    }

    return _Section(
      title: 'Progreso de habilidades',
      note: 'Estados del árbol de habilidades, con los recuerdos estimados por FSRS para hoy.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        states('Materias', a.subjectStates),
        const SizedBox(height: 12),
        states('Temas', a.topicStates),
      ]),
    );
  }
}
