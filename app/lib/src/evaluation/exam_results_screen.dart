import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_voice.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'eval_common.dart';
import 'eval_providers.dart';
import 'exam_companion.dart';

final evalResultProvider = FutureProvider.autoDispose.family<EvalResult, String>((ref, id) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.result(id);
});

/// Resultados de un examen y revisión pregunta por pregunta (todo sale de
/// las instantáneas: editar o borrar preguntas después no cambia nada).
class ExamResultsScreen extends ConsumerStatefulWidget {
  const ExamResultsScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<ExamResultsScreen> createState() => _ExamResultsScreenState();
}

class _ExamResultsScreenState extends ConsumerState<ExamResultsScreen> {
  ReviewFilter _filter = ReviewFilter.all;
  bool _working = false;

  Future<void> _repeat(EvalResult r, RepeatScope scope, {bool practice = false}) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final s = r.session;
      final config = practice
          ? EvalMode.practice.defaults.copyWith(confidenceEnabled: s.config.confidenceEnabled)
          : s.config;
      final items = await ref.read(databaseProvider).evaluation.repeatItems(
            s.id,
            scope: scope,
            shuffleOptions: config.shuffleOptions,
          );
      if (!mounted) return;
      if (items.isEmpty) {
        showMessage(context, 'No hay preguntas para «${scope.label}».');
        return;
      }
      final suffix = switch (scope) {
        RepeatScope.all => 'repetición',
        RepeatScope.incorrect => 'incorrectas',
        RepeatScope.incorrectAndBlank => 'incorrectas y en blanco',
        RepeatScope.doubtful => 'aciertos con dudas',
        RepeatScope.confidentErrors => 'errores seguros',
      };
      await startExamWith(context, ref, name: '${s.name} · $suffix', config: config, items: items);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _studyRelated(EvalResult r) async {
    final wrong = [for (final a in r.answers) if (!r.isCorrect(a)) a];
    final ids = await ref.read(databaseProvider).evaluation.relatedCardIds(wrong.isEmpty ? r.answers : wrong);
    if (!mounted) return;
    if (ids.isEmpty) {
      showMessage(context, 'No encontré tarjetas relacionadas (mismo mazo y etiquetas, o creadas desde estas preguntas).');
      return;
    }
    await context.push(
      '/estudiar',
      extra: CustomStudyRequest(cardIds: ids, title: 'Tarjetas relacionadas con el examen'),
    );
  }

  Future<void> _exportJson(EvalResult r) async {
    final json = await ref.read(databaseProvider).evaluation.exportJson([r.session.id]);
    final ok = await saveTextFile('repasa_examen.json', json, mime: 'application/json');
    if (mounted && ok) showMessage(context, 'Examen exportado');
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(evalResultProvider(widget.sessionId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resultados'),
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/evaluacion'),
        ),
      ),
      body: AsyncView(
        value: value,
        builder: (r) {
          if (r.session.isOpen) {
            return EmptyState(
              icon: Icons.hourglass_top_rounded,
              title: 'Este examen sigue en curso',
              action: FilledButton(
                onPressed: () => context.pushReplacement('/evaluacion/examen/${r.session.id}'),
                child: const Text('Continuar'),
              ),
            );
          }
          return _body(context, r);
        },
      ),
    );
  }

  /// Frase del acompañante con voz propia al revisar un examen con
  /// errores (verificados). La misma para el mismo examen.
  CharacterLine? _reviewVoice(EvalResult r) {
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    if (!game.examMessages) return null;
    return voiceOf(ref.watch(companionProvider))
        ?.examReview(r.count(ReviewFilter.incorrect), r.session.id.codeUnits.fold(0, (a, b) => a + b));
  }

  Widget _body(BuildContext context, EvalResult r) {
    final c = DistrictColors.of(context);
    final s = r.session;
    final g = r.grade;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final abandoned = s.status == EvalStatus.abandoned;
    final timed = s.mode == EvalMode.timed || s.config.perQuestionSeconds != null;
    final confidence = r.byConfidence;
    final list = r.filtered(_filter);
    return ListView(
      padding: EdgeInsets.fromLTRB(pad, 16, pad, 48),
      children: [
        ReadingWidth(
          maxWidth: 900,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.name, style: displayFont(size: 22, color: c.text)),
            const SizedBox(height: 2),
            Text('${s.mode.label} · ${formatWhen(s.startedAt)}', style: TextStyle(color: c.muted)),
            if (abandoned) ...[
              const SizedBox(height: 10),
              Text('Examen abandonado: se guarda para revisarlo, pero no cuenta en tus estadísticas.',
                  style: TextStyle(color: c.gold)),
            ],
            const SizedBox(height: 14),
            GlassPanel(
              highlighted: !abandoned,
              child: Wrap(spacing: 18, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(formatScore(g.score), style: displayFont(size: 34, color: c.gold)),
                  Text('Calificación (aciertos ÷ total)', style: TextStyle(color: c.muted, fontSize: 12)),
                ]),
                _Metric(label: 'Correctas', value: '${g.correct}', icon: Icons.check_circle_rounded, color: correctColor),
                _Metric(label: 'Incorrectas', value: '${g.incorrect}', icon: Icons.cancel_rounded, color: wrongColor),
                _Metric(label: 'En blanco', value: '${g.blank}', icon: Icons.remove_circle_outline_rounded),
                _Metric(label: 'Marcadas', value: '${r.flaggedCount}', icon: Icons.flag_rounded),
                _Metric(label: 'Total', value: '${g.total}', icon: Icons.format_list_numbered_rounded),
                _Metric(label: 'Tiempo total', value: formatDuration(r.totalTimeMs), icon: Icons.timer_outlined),
                _Metric(label: 'Por pregunta', value: formatDuration(r.averageTimeMs), icon: Icons.av_timer_rounded),
              ]),
            ),
            if (!abandoned) ...[
              const SizedBox(height: 12),
              _ExamRewardStrip(sessionId: s.id, score: g.score, longestStreak: r.longestCorrectStreak),
            ],
            if (timed) ...[
              const SizedBox(height: 10),
              Text(
                'Velocidad: ${formatDuration(r.averageAnsweredTimeMs)} por pregunta respondida · '
                'precisión en las respondidas: ${formatScore(r.accuracyOnAnswered)}. '
                'Ir rápido no da puntos: importa acertar.',
                style: TextStyle(color: c.muted),
              ),
            ],
            if (confidence.isNotEmpty) ...[
              const SizedBox(height: 18),
              const SectionHeader('Confianza', icon: Icons.psychology_alt_outlined),
              const SizedBox(height: 6),
              for (final level in EvalConfidence.values)
                if (confidence[level] case (final int n, final int ok))
                  Text('${level.label}: $ok de $n correctas (${formatScore(ok * 100 / n)})'),
              const SizedBox(height: 4),
              Text(
                'Aciertos con dudas: ${r.count(ReviewFilter.doubtfulHits)} · '
                'errores con alta confianza: ${r.count(ReviewFilter.confidentErrors)}',
                style: TextStyle(color: c.muted),
              ),
            ],
            if (r.byTopic.length > 1) ...[
              const SizedBox(height: 18),
              const SectionHeader('Por tema', icon: Icons.topic_outlined),
              const SizedBox(height: 6),
              for (final (topic, n, ok) in r.byTopic)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Expanded(child: Text(topic)),
                    SizedBox(
                      width: 120,
                      child: LinearProgressIndicator(value: n == 0 ? 0 : ok / n, minHeight: 6),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(width: 56, child: Text('$ok/$n', textAlign: TextAlign.end)),
                  ]),
                ),
            ],
            const SizedBox(height: 18),
            const SectionHeader('Siguientes pasos', icon: Icons.directions_rounded),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: _working
                    ? null
                    : () => context.push(
                          '/evaluacion/nuevo?modo=${s.mode.id}',
                          extra: EvalSetupRequest(config: s.config, name: s.name),
                        ),
                icon: const Icon(Icons.tune_rounded),
                label: const Text('Repetir la configuración'),
              ),
              OutlinedButton.icon(
                onPressed: _working ? null : () => _repeat(r, RepeatScope.all),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Mismas preguntas'),
              ),
              OutlinedButton.icon(
                onPressed: _working || g.incorrect == 0 ? null : () => _repeat(r, RepeatScope.incorrect),
                icon: const Icon(Icons.close_rounded),
                label: const Text('Solo incorrectas'),
              ),
              OutlinedButton.icon(
                onPressed: _working || g.incorrect + g.blank == 0 ? null : () => _repeat(r, RepeatScope.incorrectAndBlank),
                icon: const Icon(Icons.clear_all_rounded),
                label: const Text('Incorrectas y en blanco'),
              ),
              OutlinedButton.icon(
                onPressed: _working || r.count(ReviewFilter.doubtfulHits) == 0
                    ? null
                    : () => _repeat(r, RepeatScope.doubtful, practice: true),
                icon: const Icon(Icons.help_outline_rounded),
                label: const Text('Practicar aciertos con dudas'),
              ),
              OutlinedButton.icon(
                onPressed: _working || r.count(ReviewFilter.confidentErrors) == 0
                    ? null
                    : () => _repeat(r, RepeatScope.confidentErrors, practice: true),
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text('Practicar errores seguros'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/evaluacion/convertir?sesion=${s.id}'),
                icon: const Icon(Icons.style_outlined),
                label: const Text('Convertir en tarjetas'),
              ),
              OutlinedButton.icon(
                onPressed: () => _studyRelated(r),
                icon: const Icon(Icons.school_outlined),
                label: const Text('Estudiar tarjetas relacionadas'),
              ),
              OutlinedButton.icon(
                onPressed: () => _exportJson(r),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Exportar JSON'),
              ),
            ]),
            const SizedBox(height: 22),
            const SectionHeader('Revisión', icon: Icons.fact_check_outlined),
            const SizedBox(height: 8),
            if (_reviewVoice(r) case final line?) ...[
              Text('«${line.text}» — ${ref.watch(companionProvider).name}',
                  style: TextStyle(fontStyle: FontStyle.italic, color: c.gold)),
              const SizedBox(height: 8),
            ],
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in ReviewFilter.values)
                ChoiceChip(
                  label: Text('${f.label} (${r.count(f)})'),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ]),
            const SizedBox(height: 10),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('No hay preguntas en este filtro.', style: TextStyle(color: c.muted)),
              ),
            for (final a in list) ReviewItem(result: r, answer: a),
          ]),
        ),
      ],
    );
  }
}

/// Lo que dejó el examen en el juego: mensaje del acompañante, XP con su
/// desglose y logros conseguidos. Todo derivado: entregar dos veces no
/// duplica nada, y no cambia la calificación.
class _ExamRewardStrip extends ConsumerWidget {
  const _ExamRewardStrip({required this.sessionId, required this.score, this.longestStreak = 0});

  final String sessionId;
  final double score;

  /// Racha más larga de aciertos del examen.
  final int longestStreak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final (expression, line, detail) =
        examEndLineFor(ref.watch(companionProvider), score, longestStreak: longestStreak);
    final game = personalizationOf(ref).showGameElements;
    final rewards = ref.watch(examRewardsProvider).value;
    final xp = rewards?.bySession[sessionId];
    final unlocked = rewards?.unlockedIn(sessionId) ?? const <ExamAchievement>[];
    // Con voz propia, su frase al conseguir un logro (si hay mensajes en exámenes).
    final spec = ref.watch(companionProvider);
    final messages = (ref.watch(gamePrefsProvider).value ?? const GamePreferences()).examMessages;
    final achievementLine = messages ? voiceOf(spec)?.achievement : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExamCompanionNote(expression: expression, message: line, detail: detail),
      if (game && xp != null)
        Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Chip(
            avatar: Icon(Icons.diamond_rounded, size: 18, color: c.gold),
            label: Text('+${xp.total} XP', style: TextStyle(fontWeight: FontWeight.w800, color: c.gold)),
          ),
          TextButton(
            onPressed: () => _showXpDetail(context, xp),
            child: const Text('Cómo se calculó'),
          ),
        ]),
      if (game)
        for (final a in unlocked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GlassPanel(
              highlighted: true,
              glow: c.gold,
              child: Row(children: [
                Icon(Icons.military_tech_rounded, size: 40, color: c.gold),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Logro conseguido: ${a.kind.title}', style: displayFont(size: 17, color: c.gold)),
                    Text(a.kind.condition, style: TextStyle(color: c.muted, fontSize: 12.5)),
                    if (achievementLine != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('«${achievementLine.text}» — ${spec.name}',
                            style: TextStyle(fontStyle: FontStyle.italic, color: c.text, fontSize: 12.5)),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
    ]);
  }

  static Future<void> _showXpDetail(BuildContext context, ExamSessionXp x) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('+${x.total} XP de este examen'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Aciertos: ${x.correct} × ${ExamXpRules.correct}'),
            if (x.hard > 0) Text('Aciertos difíciles: ${x.hard} × ${ExamXpRules.hardBonus} extra'),
            Text('Incorrectas contestadas: ${x.incorrect} × ${ExamXpRules.answered}'),
            if (x.corrected > 0)
              Text('Errores corregidos: ${x.corrected} × ${ExamXpRules.corrected} extra'
                  '${x.confidentCorrected > 0 ? ' (${x.confidentCorrected} fallados estando seguro: '
                      '+${ExamXpRules.confidentCorrected} más cada uno)' : ''}'),
            if (x.reduced > 0)
              Text('${x.reduced} ${x.reduced == 1 ? 'acierto valió' : 'aciertos valieron'} menos por ser '
                  'preguntas que ya habías acertado antes.'),
            const SizedBox(height: 10),
            const Text(ExamXpRules.description, style: TextStyle(fontSize: 12.5)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
        ),
      );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.icon, this.color});

  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 20, color: color ?? c.muted),
      const SizedBox(width: 6),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(fontSize: 11.5, color: c.muted)),
      ]),
    ]);
  }
}

/// Una pregunta en la revisión (desplegable).
class ReviewItem extends ConsumerWidget {
  const ReviewItem({super.key, required this.result, required this.answer});

  final EvalResult result;
  final EvalAnswer answer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final a = answer;
    final r = result;
    final snap = a.snapshot;
    final graded = a.gradedKey(r.session.config.feedback);
    final (IconData icon, Color color, String state) = r.isCorrect(a)
        ? (Icons.check_circle_rounded, correctColor, 'Correcta')
        : r.isBlank(a)
            ? (Icons.remove_circle_outline_rounded, c.muted, 'En blanco')
            : (Icons.cancel_rounded, wrongColor, 'Incorrecta');
    final plain = Markup.toPlainText(snap.stem).replaceAll('\n', ' ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: ExpansionTile(
          leading: Icon(icon, color: color, semanticLabel: state),
          title: Text('${a.position + 1}. $plain', maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [
              state,
              if (a.flagged) 'marcada',
              if (a.confidence != null) a.confidence!.label.toLowerCase(),
              if (a.timeSpentMs > 0) formatDuration(a.timeSpentMs),
            ].join(' · '),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (snap.caseData != null) CasePanel(data: snap.caseData!, initiallyExpanded: false),
            MarkupView(snap.stem, style: const TextStyle(fontSize: 16.5)),
            const SizedBox(height: 12),
            for (var i = 0; i < a.optionsOrder.length; i++)
              if (snap.option(a.optionsOrder[i]) case final QuestionOption o)
                OptionTile(
                  letter: optionKeys[i],
                  text: o.text,
                  mark: o.key == snap.answer
                      ? (o.key == graded ? OptionMark.correct : OptionMark.missedCorrect)
                      : (o.key == graded ? OptionMark.wrong : OptionMark.none),
                ),
            if (a.firstSelectedKey != null && a.selectedKey != null && a.firstSelectedKey != a.selectedKey)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  r.session.config.feedback == EvalFeedback.immediate
                      ? 'Contó tu primer intento (${a.displayLetter(a.firstSelectedKey!)}).'
                      : 'Primero elegiste ${a.displayLetter(a.firstSelectedKey!)} y luego cambiaste a '
                          '${a.displayLetter(a.selectedKey!)}.',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
              ),
            ExplanationPanel(snapshot: snap, selectedKey: graded, letterOf: a.displayLetter),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              if (a.questionId != null)
                TextButton.icon(
                  onPressed: () async {
                    final q = await ref.read(databaseProvider).evaluation.question(a.questionId!);
                    if (!context.mounted) return;
                    if (q == null) {
                      showMessage(context, 'La pregunta ya no está en el Archivo; esta revisión usa la copia del examen.');
                      return;
                    }
                    await context.push('/evaluacion/pregunta/${q.id}');
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar pregunta'),
                ),
              if (a.questionId != null)
                TextButton.icon(
                  onPressed: () => context.push('/evaluacion/convertir?sesion=${a.sessionId}&pos=${a.position}'),
                  icon: const Icon(Icons.style_outlined, size: 18),
                  label: const Text('Convertir en tarjeta'),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
