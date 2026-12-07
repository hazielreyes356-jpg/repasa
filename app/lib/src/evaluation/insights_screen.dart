import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import 'eval_common.dart';
import 'eval_providers.dart';
import 'insights_charts.dart';

/// INFORME DE RENDIMIENTO (Fase 4). Todo sale de tus exámenes terminados con
/// reglas fijas y visibles; no usa IA ni predice resultados.
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  InsightDimension _dimension = InsightDimension.specialty;

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(insightsReportProvider);
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Informe de rendimiento'),
        actions: [
          IconButton(
            tooltip: 'Archivo de errores',
            icon: const Icon(Icons.assignment_late_outlined),
            onPressed: () => context.push('/evaluacion/errores'),
          ),
        ],
      ),
      body: report.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No se pudo calcular el informe: $e'),
          ),
        ),
        data: (r) => ListView(
          padding: EdgeInsets.fromLTRB(pad, 16, pad, 48),
          children: [
            ReadingWidth(
              maxWidth: 980,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _sections(context, r),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, PerformanceReport r) {
    final c = DistrictColors.of(context);
    final muted = TextStyle(color: c.muted, fontSize: 13);
    return [
      Text(
        'Se calcula con tus exámenes terminados (los abandonados no cuentan). Es orientativo: '
        'junto a cada porcentaje ves con cuántas preguntas se calculó.',
        style: TextStyle(color: c.muted),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: Text(
            'Con menos de ${r.minSample} ${r.minSample == 1 ? 'pregunta' : 'preguntas'} se muestra '
            '«muestra insuficiente».',
            style: muted,
          ),
        ),
        TextButton.icon(
          onPressed: () => _editMinSample(context, r.minSample),
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('Cambiar mínimo'),
        ),
      ]),
      const SizedBox(height: 12),
      if (r.isEmpty) ...[
        Text('Aún no has terminado ningún examen.', style: TextStyle(color: c.text, fontSize: 16)),
        const SizedBox(height: 12),
        for (final x in r.recommendations) _RecommendationCard(x),
      ] else ...[
        _indicators(context, r),
        const SizedBox(height: 22),
        const SectionHeader('Recomendaciones', icon: Icons.lightbulb_outline_rounded),
        const SizedBox(height: 4),
        Text(
          'Salen de reglas fijas y cada una dice con cuántos datos. No usan IA generativa ni son '
          'predicciones: decide tú si te sirven.',
          style: muted,
        ),
        const SizedBox(height: 8),
        if (r.recommendations.isEmpty)
          Text('Ninguna regla se cumple ahora mismo.', style: muted)
        else
          for (final x in r.recommendations) _RecommendationCard(x),
        const SizedBox(height: 22),
        const SectionHeader('Evolución', icon: Icons.show_chart_rounded),
        const SizedBox(height: 4),
        Text('Nota de cada examen terminado, del más antiguo al más reciente.', style: muted),
        const SizedBox(height: 10),
        GlassPanel(child: ScoreTrendChart(scores: [for (final e in r.exams) e.score])),
        const SizedBox(height: 6),
        for (final e in r.exams.reversed.take(3))
          Text(
            '${formatWhen(e.finishedAt)} · ${e.name.isEmpty ? e.mode.label : e.name}: '
            '${formatPercent(e.score)} (${e.correct} de ${e.total})',
            style: muted,
          ),
        const SizedBox(height: 22),
        const SectionHeader('Rendimiento por área', icon: Icons.bar_chart_rounded),
        const SizedBox(height: 4),
        Text('Aciertos sobre preguntas presentadas por especialidad (las de peor resultado primero).',
            style: muted),
        const SizedBox(height: 6),
        for (final row in r.breakdowns[InsightDimension.specialty]!) PercentBarRow.of(row),
        const SizedBox(height: 22),
        const SectionHeader('Confianza frente a precisión', icon: Icons.psychology_alt_outlined),
        const SizedBox(height: 4),
        Text(
          'Si tu confianza está bien calibrada, aciertas más cuando estás más seguro. '
          'La clasificación es orientativa, no una prueba de dominio.',
          style: muted,
        ),
        const SizedBox(height: 6),
        for (final row in r.confidence.reversed)
          PercentBarRow(
            label: row.level.label,
            correct: row.correct,
            total: row.answered,
            sufficient: row.sufficient,
          ),
        if (r.withoutConfidence > 0)
          Text('${r.withoutConfidence} contestadas sin confianza registrada (no entran aquí).', style: muted),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in ConfidenceClass.values)
            Tooltip(
              message: k.description,
              child: Chip(
                avatar: Icon(_classIcon(k), size: 18, color: k == ConfidenceClass.misconception ? c.crimson : c.gold),
                label: Text('${k.label}: ${r.confidenceClasses[k] ?? 0}'),
              ),
            ),
        ]),
        const SizedBox(height: 22),
        const SectionHeader('Errores recurrentes', icon: Icons.repeat_rounded),
        const SizedBox(height: 4),
        Text('Preguntas que has fallado dos o más veces.', style: muted),
        const SizedBox(height: 6),
        if (r.recurringErrors.isEmpty)
          Text('Ninguna pregunta fallada más de una vez.', style: muted)
        else
          for (final e in r.recurringErrors.take(8))
            CountBarRow(
              label: _plain(e.snapshot.stem),
              count: e.timesFailed,
              max: r.recurringErrors.first.timesFailed,
              unit: e.timesFailed == 1 ? 'vez' : 'veces',
              onTap: () => context.push('/evaluacion/errores'),
            ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.push('/evaluacion/errores'),
            icon: const Icon(Icons.assignment_late_outlined, size: 18),
            label: Text('Abrir el archivo de errores (${r.errors.length})'),
          ),
        ),
        const SizedBox(height: 22),
        const SectionHeader('Desgloses', icon: Icons.table_rows_outlined),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in InsightDimension.values)
            ChoiceChip(
              label: Text(d.label),
              selected: _dimension == d,
              onSelected: (_) => setState(() => _dimension = d),
            ),
        ]),
        const SizedBox(height: 6),
        if (_dimension == InsightDimension.tag)
          Text(
            'Una pregunta con varias etiquetas cuenta una vez en cada una, así que la suma de las filas '
            'puede ser mayor que el total.',
            style: muted,
          ),
        for (final row in r.breakdowns[_dimension]!) PercentBarRow.of(row),
        const SizedBox(height: 22),
        const SectionHeader('Comparaciones', icon: Icons.compare_arrows_rounded),
        const SizedBox(height: 8),
        _comparisons(context, r),
      ],
    ];
  }

  Widget _indicators(BuildContext context, PerformanceReport r) {
    final i = r.indicators;
    final best = i.best;
    const insufficient = 'muestra insuficiente';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 12, runSpacing: 12, children: [
        _Indicator(label: 'Exámenes terminados', value: '${i.finishedExams}'),
        _Indicator(
          label: 'Contestadas / preguntas únicas',
          value: '${i.answered} / ${i.uniqueQuestions}',
          detail: '${i.presented} presentadas (con blancos)',
        ),
        _Indicator(
          label: 'Promedio',
          value: formatScore(i.averageScore),
          detail: 'de ${i.finishedExams} ${i.finishedExams == 1 ? 'examen' : 'exámenes'}',
        ),
        if (best != null)
          _Indicator(
            label: 'Mejor resultado',
            value: formatScore(best.score),
            detail: '${best.correct} de ${best.total}${best.total < r.minSample ? ' · $insufficient' : ''}',
          ),
        _Indicator(
          label: 'Precisión reciente',
          value: i.recent.sufficient ? formatPercent(i.recent.accuracy) : '—',
          detail: '${i.recent.correct} de ${i.recent.total} contestadas en '
              '${i.recentExams == 1 ? 'el último examen' : 'los últimos ${i.recentExams} exámenes'}'
              '${i.recent.sufficient ? '' : ' · $insufficient'}',
        ),
        _Indicator(
          label: 'Tiempo promedio',
          value: formatDuration(i.averageTimeMs),
          detail: 'por pregunta contestada',
        ),
        _Indicator(
          label: 'Temas por reforzar',
          value: '${i.pendingTopics.length}',
          detail: 'con errores sin recuperar',
        ),
      ]),
      if (i.pendingTopics.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          'Temas con errores sin recuperar: ${i.pendingTopics.take(6).map((t) => '${t.$1} (${t.$2})').join(' · ')}'
          '${i.pendingTopics.length > 6 ? ' · y ${i.pendingTopics.length - 6} más' : ''}',
          style: TextStyle(color: DistrictColors.of(context).muted, fontSize: 13),
        ),
      ],
    ]);
  }

  Widget _comparisons(BuildContext context, PerformanceReport r) {
    final c = DistrictColors.of(context);
    final muted = TextStyle(color: c.muted, fontSize: 13);
    String exam(ExamSummary e) =>
        '${e.name.isEmpty ? e.mode.label : e.name} (${formatPercent(e.score)}, ${e.correct} de ${e.total})';
    Widget warnings(List<String> w) => w.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: c.gold),
              const SizedBox(width: 6),
              Expanded(
                child: Text('No son del todo comparables: ${w.join(' ')}', style: TextStyle(color: c.gold, fontSize: 13)),
              ),
            ]),
          );
    final vs = r.vsPrevious;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Contra el examen anterior', style: TextStyle(color: c.text, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      if (vs == null)
        Text('Hace falta al menos dos exámenes terminados.', style: muted)
      else ...[
        Text('Anterior: ${exam(vs.before)}\nÚltimo: ${exam(vs.after)}'),
        Text(
          'Diferencia: ${vs.scoreDelta >= 0 ? '+' : ''}${vs.scoreDelta.toStringAsFixed(1)} puntos',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        warnings(vs.warnings),
      ],
      const SizedBox(height: 16),
      Text('Entre exámenes de la misma especialidad', style: TextStyle(color: c.text, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(
        'Se agrupan los exámenes de una sola especialidad (por su filtro o porque todas sus preguntas eran de ella).',
        style: muted,
      ),
      if (r.bySubject.isEmpty)
        Text('Aún no hay dos exámenes de la misma especialidad.', style: muted)
      else
        for (final s in r.bySubject)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${s.subject} · ${s.exams.length} exámenes', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(s.exams.map((e) => '${formatPercent(e.score)} (${e.total})').join(' → ')),
              warnings(s.warnings),
            ]),
          ),
      const SizedBox(height: 16),
      Text('Preguntas nuevas frente a repetidas', style: TextStyle(color: c.text, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(
        'Repetida = ya te salió en un examen terminado anterior. Acertar una repetida puede reflejar que '
        'recuerdas la pregunta y no el tema.',
        style: muted,
      ),
      PercentBarRow.of(r.newQuestions),
      PercentBarRow.of(r.repeatedQuestions),
    ]);
  }

  Future<void> _editMinSample(BuildContext context, int current) async {
    var value = current.toDouble();
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Mínimo de preguntas'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Por debajo de este número, una fila muestra «muestra insuficiente» en vez del porcentaje '
                'y no genera recomendaciones.'),
            const SizedBox(height: 12),
            Text('${value.round()} preguntas', style: const TextStyle(fontWeight: FontWeight.w700)),
            Slider(
              value: value,
              min: 1,
              max: 50,
              divisions: 49,
              label: '${value.round()}',
              onChanged: (v) => setLocal(() => value = v),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, value.round()), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await ref.read(databaseProvider).insights.setMinSample(picked);
  }
}

IconData _classIcon(ConfidenceClass k) => switch (k) {
      ConfidenceClass.consolidated => Icons.verified_rounded,
      ConfidenceClass.fragile => Icons.help_outline_rounded,
      ConfidenceClass.recognizedGap => Icons.lightbulb_outline_rounded,
      ConfidenceClass.misconception => Icons.report_problem_outlined,
    };

/// Enunciado en una línea (sin marcas).
String _plain(String markup) {
  final s = Markup.toPlainText(markup).replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.length > 140 ? '${s.substring(0, 140)}…' : s;
}

class _Indicator extends StatelessWidget {
  const _Indicator({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 150, maxWidth: 300),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
          Text(label, style: TextStyle(fontSize: 12.5, color: c.text)),
          if (detail != null) Text(detail!, style: TextStyle(fontSize: 11.5, color: c.muted)),
        ]),
      ),
    );
  }
}

/// Recomendación con su porqué y el botón que prepara la sesión.
class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard(this.rec);

  final InsightRecommendation rec;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final urgent = rec.kind == RecommendationKind.misconception;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        highlighted: urgent,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(_icon(rec.kind), color: urgent ? c.crimson : c.gold),
            const SizedBox(width: 8),
            Expanded(child: Text(rec.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 6),
          Text(rec.reason, style: TextStyle(color: c.muted)),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: () => context.push(
                '/evaluacion/nuevo?modo=${rec.config.mode.id}',
                extra: EvalSetupRequest(config: rec.config, name: rec.sessionName),
              ),
              icon: Icon(modeIcon(rec.config.mode)),
              label: Text(rec.actionLabel),
            ),
          ),
        ]),
      ),
    );
  }

  static IconData _icon(RecommendationKind k) => switch (k) {
        RecommendationKind.misconception => Icons.report_problem_outlined,
        RecommendationKind.unrecovered => Icons.flag_circle_rounded,
        RecommendationKind.weakArea => Icons.trending_down_rounded,
        RecommendationKind.fragile => Icons.help_outline_rounded,
        RecommendationKind.diagnostic => Icons.insights_rounded,
      };
}
