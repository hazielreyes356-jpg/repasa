import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../game/boss_ui.dart';
import '../screens/extra_study.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'exam_providers.dart';

const _months = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic', //
];

/// "15 mar 2026".
String examDateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "faltan 5 días", "mañana", "hoy", "ya pasó".
String daysLeftLabel(int days) => switch (days) {
      < 0 => 'ya pasó',
      0 => 'es hoy',
      1 => 'es mañana',
      _ => 'faltan $days días',
    };

/// EXÁMENES: plan diario por examen, a partir del temario elegido.
/// No cambia la programación de FSRS: decide qué estudiar cada día.
class ExamsScreen extends ConsumerWidget {
  const ExamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(examPlansProvider);
    final c = DistrictColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'exams-fab',
        onPressed: () => showExamEditor(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo examen'),
      ),
      body: AsyncView(
        value: plans,
        builder: (list) {
          final upcoming = [for (final p in list) if (p.daysLeft >= 0) p];
          final past = [for (final p in list) if (p.daysLeft < 0) p];
          return ListView(
            padding: EdgeInsets.fromLTRB(width < 600 ? 12 : 24, 16, width < 600 ? 12 : 24, 96),
            children: [
              const SectionHeader('Exámenes', icon: Icons.event_note_rounded),
              const SizedBox(height: 6),
              Text(
                'Registra cada examen con su temario (mazos o etiquetas) y el tiempo que tienes al día. '
                'Repasa reparte las tarjetas nuevas hasta la víspera, te recuerda los repasos y, al '
                'acercarse la fecha, añade práctica de tus puntos débiles. FSRS sigue programando '
                'igual: el plan solo decide qué estudiar hoy.',
                style: TextStyle(color: c.muted),
              ),
              const SizedBox(height: 16),
              const EvaluationCenterCard(),
              const SizedBox(height: 16),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'Aún no tienes exámenes',
                  message: 'Pulsa «Nuevo examen» para crear tu primer plan.',
                  action: FilledButton.icon(
                    onPressed: () => showExamEditor(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo examen'),
                  ),
                ),
              for (final p in upcoming) ...[
                ExamPlanCard(plan: p),
                const SizedBox(height: 14),
              ],
              if (past.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Exámenes pasados', style: displayFont(size: 16, color: c.text)),
                const SizedBox(height: 8),
                for (final p in past) ...[
                  ExamPlanCard(plan: p),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Acceso al Centro de Evaluación (exámenes de opción múltiple).
class EvaluationCenterCard extends StatelessWidget {
  const EvaluationCenterCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return HoverLift(
      child: GlassPanel(
        highlighted: true,
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push('/evaluacion'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Icon(Icons.quiz_rounded, color: c.gold, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Centro de Evaluación', style: displayFont(size: 17, color: c.text)),
                  const SizedBox(height: 2),
                  Text(
                    'Simulacros, práctica guiada, casos clínicos y tu banco de preguntas. '
                    'No cambia tus tarjetas ni quita vidas.',
                    style: TextStyle(color: c.muted, fontSize: 13),
                  ),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Plan de hoy de un examen. [compact] para Inicio.
class ExamPlanCard extends ConsumerWidget {
  const ExamPlanCard({super.key, required this.plan, this.compact = false});

  final ExamPlan plan;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final e = plan.exam;
    final f = plan.facts;
    final finished = plan.phase == ExamPhase.finished;
    final study = plan.task(ExamTaskKind.learnNew) ?? plan.task(ExamTaskKind.review);
    final studyPending = (plan.task(ExamTaskKind.learnNew)?.remaining ?? 0) +
        (plan.task(ExamTaskKind.review)?.remaining ?? 0);
    final practice = plan.task(ExamTaskKind.practice);
    return GlassPanel(
      highlighted: plan.phase == ExamPhase.today,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(finished ? Icons.event_available_rounded : Icons.event_note_rounded,
              color: finished ? c.muted : c.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              compact ? 'Examen: ${e.subject}' : e.subject,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: displayFont(size: compact ? 16 : 18, color: c.text),
            ),
          ),
          if (!compact)
            PopupMenuButton<String>(
              tooltip: 'Opciones del examen',
              onSelected: (v) async {
                if (v == 'edit') await showExamEditor(context, ref, exam: e);
                if (v == 'result' && context.mounted) await showExamResultDialog(context, ref, e);
                if (v == 'delete' && context.mounted) await _delete(context, ref, e);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Editar')),
                if (plan.daysLeft <= 0)
                  PopupMenuItem(
                    value: 'result',
                    child: Text(e.result == null ? 'Registrar calificación' : 'Cambiar calificación'),
                  ),
                const PopupMenuItem(value: 'delete', child: Text('Borrar plan')),
              ],
            ),
        ]),
        const SizedBox(height: 2),
        Text(
          '${examDateLabel(e.date)} · ${daysLeftLabel(plan.daysLeft)} · prioridad ${e.priority.label.toLowerCase()}',
          style: TextStyle(color: c.muted, fontSize: 12.5),
        ),
        if (e.result case final r?) ...[
          const SizedBox(height: 4),
          Text('Calificación: ${r.text}', style: TextStyle(color: c.text, fontWeight: FontWeight.w600)),
        ],
        if (!finished) ...[
          const SizedBox(height: 10),
          if (f.total == 0)
            Text(
              'Este examen no tiene tarjetas: edítalo y elige mazos o etiquetas con tarjetas.',
              style: TextStyle(color: c.fire),
            )
          else ...[
            Wrap(spacing: 14, runSpacing: 6, children: [
              _Metric(
                icon: Icons.layers_outlined,
                text: 'Temario: ${f.total} · vistas ${(f.coverage * 100).round()} %',
              ),
              if (f.recallNow != null)
                _Metric(
                  icon: Icons.psychology_outlined,
                  text: 'Recuerdo estimado hoy: ${(f.recallNow! * 100).round()} %',
                  tooltip: 'Media de la probabilidad de recordar (FSRS) de las tarjetas ya estudiadas.',
                ),
              _Metric(
                icon: Icons.timer_outlined,
                text: plan.tasks.isEmpty
                    ? 'Hoy: nada pendiente'
                    : 'Hoy: ~${plan.estimatedMinutes} min de ${e.minutesPerDay}',
                warn: !plan.fitsBudget,
              ),
            ]),
            if (!plan.fitsBudget) ...[
              const SizedBox(height: 6),
              Text(
                'Con ${e.minutesPerDay} min al día no alcanza: hoy harían falta unos '
                '${plan.estimatedMinutes} min. Puedes dedicarle más tiempo, empezar antes o '
                'quitar parte del temario.',
                style: TextStyle(color: c.fire, fontSize: 12.5),
              ),
            ],
            if (plan.unseenWarning > 0) ...[
              const SizedBox(height: 6),
              Text(
                'Quedan ${plan.unseenWarning} tarjetas sin ver. A estas alturas conviene afianzar lo '
                'que ya estudiaste; si quieres verlas igualmente, usa «Seguir estudiando».',
                style: TextStyle(color: c.fire, fontSize: 12.5),
              ),
            ],
            for (final t in plan.tasks) ...[
              const SizedBox(height: 10),
              _TaskRow(task: t, compact: compact),
            ],
            if (plan.tasks.isEmpty) ...[
              const SizedBox(height: 8),
              Text('Nada pendiente hoy para este examen.', style: TextStyle(color: c.muted)),
            ] else if (plan.allDone) ...[
              const SizedBox(height: 8),
              Text('Plan de hoy completado.', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (study != null && studyPending > 0)
                FilledButton.icon(
                  onPressed: () => context.push(studyLocation(const [], examId: e.id)),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Estudiar para el examen'),
                ),
              if (practice != null && !practice.done)
                OutlinedButton.icon(
                  onPressed: () => startExamPractice(context, ref, plan),
                  icon: const Icon(Icons.fitness_center_rounded),
                  label: const Text('Practicar puntos débiles'),
                ),
              // Combate con las tarjetas ya estudiadas de los mazos del examen.
              if (!compact && e.deckIds.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => startBossBattle(context, ref, e.deckIds),
                  icon: const Icon(Icons.local_fire_department_rounded),
                  label: const Text('Combate de repaso'),
                ),
              if (compact)
                TextButton(onPressed: () => context.go('/examenes'), child: const Text('Ver plan')),
            ]),
          ],
        ] else ...[
          const SizedBox(height: 6),
          Text(
            'Este examen ya pasó. Puedes borrar el plan: tus tarjetas y tu historial no cambian.',
            style: TextStyle(color: c.muted, fontSize: 12.5),
          ),
        ],
      ]),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Exam e) async {
    final ok = await confirmDialog(
      context,
      title: 'Borrar el plan de «${e.subject}»',
      message: 'Se borra solo el plan del examen. Tus tarjetas, mazos e historial no cambian.',
      confirmLabel: 'Borrar plan',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(databaseProvider).exams.delete(e.id);
    if (context.mounted) showMessage(context, 'Plan borrado');
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.text, this.warn = false, this.tooltip});

  final IconData icon;
  final String text;
  final bool warn;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final color = warn ? c.fire : c.text;
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16, color: warn ? c.fire : c.gold),
      const SizedBox(width: 4),
      Flexible(child: Text(text, style: TextStyle(fontSize: 13, color: color))),
    ]);
    return tooltip == null ? row : Tooltip(message: tooltip, child: row);
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.compact});

  final ExamTask task;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final icon = switch (task.kind) {
      ExamTaskKind.learnNew => Icons.fiber_new_rounded,
      ExamTaskKind.review => Icons.replay_rounded,
      ExamTaskKind.practice => Icons.fitness_center_rounded,
    };
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(task.done ? Icons.check_circle_rounded : icon, color: task.done ? c.gold : c.accent, size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(task.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: c.text,
                    decoration: task.done ? TextDecoration.lineThrough : null,
                  )),
            ),
            Text('${task.progress}/${task.target}', style: TextStyle(color: c.muted, fontSize: 12.5)),
          ]),
          if (!compact) Text(task.description, style: TextStyle(color: c.muted, fontSize: 12.5)),
          const SizedBox(height: 4),
          AnimatedBar(
            value: task.fraction,
            color: task.done ? c.gold : c.accent,
            height: 6,
            semanticsLabel: '${task.title}: ${task.progress} de ${task.target}',
          ),
        ]),
      ),
    ]);
  }
}

/// Práctica de puntos débiles del examen: no cambia FSRS.
Future<void> startExamPractice(BuildContext context, WidgetRef ref, ExamPlan plan) async {
  final db = ref.read(databaseProvider);
  final prefs = await db.settings.study();
  final task = plan.task(ExamTaskKind.practice);
  final limit = task == null || task.remaining <= 0 ? ExamPlanner.practiceTarget : task.remaining;
  final ids = await db.exams.weakCardIds(plan.exam, prefs: prefs, limit: limit);
  if (!context.mounted) return;
  if (ids.isEmpty) {
    showMessage(context, 'No hay tarjetas débiles en este temario. ¡Bien!');
    return;
  }
  await context.push(
    '/estudiar',
    extra: CustomStudyRequest(
      cardIds: ids,
      title: 'Práctica · ${plan.exam.subject}',
      deckIds: plan.exam.deckIds,
    ),
  );
}

/// Crear o editar un examen. La ventana se abre al instante y carga mazos y
/// etiquetas dentro (en la web la base tarda un poco; así no parece que el
/// botón no responde ni se abren dos ventanas con dos toques).
Future<void> showExamEditor(BuildContext context, WidgetRef ref, {Exam? exam}) =>
    showDialog<void>(context: context, builder: (_) => _ExamEditor(exam: exam));

class _ExamEditor extends ConsumerStatefulWidget {
  const _ExamEditor({required this.exam});

  final Exam? exam;

  @override
  ConsumerState<_ExamEditor> createState() => _ExamEditorState();
}

class _ExamEditorState extends ConsumerState<_ExamEditor> {
  late final TextEditingController _subject = TextEditingController(text: widget.exam?.subject ?? '');
  late DateTime? _date = widget.exam?.date;
  late final Set<String> _decks = {...?widget.exam?.deckIds};
  late final Set<String> _tags = {...?widget.exam?.tags};
  late ExamPriority _priority = widget.exam?.priority ?? ExamPriority.medium;
  late double _minutes = (widget.exam?.minutesPerDay ?? 30).clamp(5, 180).toDouble();
  String? _error;
  bool _saving = false;
  DeckTree? _tree;
  List<String> _allTags = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    try {
      final tree = await db.decks.tree();
      final tags = (await db.notes.tagCounts()).keys.toList();
      if (mounted) {
        setState(() {
          _tree = tree;
          _allTags = tags;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => _error = 'No se pudieron cargar los mazos: $e');
    }
  }

  @override
  void dispose() {
    _subject.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _date;
    final initial = current == null
        ? today.add(const Duration(days: 7))
        : DateTime(current.year, current.month, current.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 3 * 365)),
      helpText: 'Fecha del examen',
    );
    if (picked != null) setState(() => _date = DateTime.utc(picked.year, picked.month, picked.day));
  }

  Future<void> _save() async {
    final subject = _subject.text.trim();
    final date = _date;
    final problem = subject.isEmpty
        ? 'Escribe la materia o el nombre del examen.'
        : date == null
            ? 'Elige la fecha del examen.'
            : _decks.isEmpty && _tags.isEmpty
                ? 'Elige al menos un mazo o una etiqueta: es el temario del examen.'
                : null;
    if (problem != null || date == null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final base = widget.exam;
      final exam = Exam(
        id: base?.id ?? '',
        subject: subject,
        date: date,
        deckIds: _decks.toList(),
        tags: _tags.toList(),
        priority: _priority,
        minutesPerDay: _minutes.round(),
        createdAtMs: base?.createdAtMs ?? 0,
      );
      await ref.read(databaseProvider).exams.save(exam);
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tree = _tree;
    final nodes = tree == null ? const <DeckNode>[] : tree.flatten().where((n) => !n.deck.archived).toList();
    final date = _date;
    final practiceStart = switch (_priority) {
      ExamPriority.high => 'una semana antes',
      ExamPriority.medium => '3 días antes',
      ExamPriority.low => 'el mismo día',
    };
    return AlertDialog(
      title: Text(widget.exam == null ? 'Nuevo examen' : 'Editar examen'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _subject,
              maxLength: Exam.maxSubject,
              decoration: const InputDecoration(labelText: 'Materia', hintText: 'Por ejemplo: Cardiología, final'),
            ),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(date == null ? 'Elegir fecha del examen' : 'Fecha: ${examDateLabel(date)}'),
            ),
            const SizedBox(height: 16),
            Text('Temario: mazos', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            if (tree == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))),
              )
            else if (nodes.isEmpty)
              const Text('Aún no tienes mazos.')
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView(shrinkWrap: true, children: [
                  for (final n in nodes)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.only(left: 12.0 * n.depth),
                      value: _decks.contains(n.deck.id),
                      title: Text(n.deck.name),
                      subtitle: n.depth == 0 ? null : const Text('Submazo'),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _decks.add(n.deck.id);
                        } else {
                          _decks.remove(n.deck.id);
                        }
                      }),
                    ),
                ]),
              ),
            const SizedBox(height: 12),
            Text('Temario: etiquetas (incluye sus subetiquetas)', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            if (tree == null)
              const SizedBox.shrink()
            else if (_allTags.isEmpty)
              const Text('Aún no tienes etiquetas.')
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: SingleChildScrollView(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in _allTags)
                      FilterChip(
                        label: Text(t),
                        selected: _tags.contains(t),
                        onSelected: (v) => setState(() {
                          if (v) {
                            _tags.add(t);
                          } else {
                            _tags.remove(t);
                          }
                        }),
                      ),
                  ]),
                ),
              ),
            const SizedBox(height: 16),
            Text('Prioridad', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            SegmentedButton<ExamPriority>(
              segments: [
                for (final p in ExamPriority.values) ButtonSegment(value: p, label: Text(p.label)),
              ],
              selected: {_priority},
              onSelectionChanged: (v) => setState(() => _priority = v.first),
            ),
            const SizedBox(height: 4),
            Text(
              'La práctica de puntos débiles empieza $practiceStart.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Tiempo disponible al día: ${_minutes.round()} min', style: theme.textTheme.titleSmall),
            Slider(
              value: _minutes,
              min: 5,
              max: 180,
              divisions: 35,
              label: '${_minutes.round()} min',
              onChanged: (v) => setState(() => _minutes = v),
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _saving || tree == null ? null : _save,
          child: Text(widget.exam == null ? 'Crear plan' : 'Guardar'),
        ),
      ],
    );
  }
}

/// Pide la calificación real de un examen (o la quita).
Future<void> showExamResultDialog(BuildContext context, WidgetRef ref, Exam exam) async {
  final out = await showDialog<(bool, ExamResult?)>(
    context: context,
    builder: (_) => _ExamResultDialog(exam: exam),
  );
  if (out == null || !out.$1) return;
  try {
    await ref.read(databaseProvider).exams.saveResult(exam.id, out.$2);
    if (context.mounted) showMessage(context, out.$2 == null ? 'Calificación quitada' : 'Calificación guardada');
  } on Object catch (err) {
    if (context.mounted) showMessage(context, 'No se pudo guardar: $err');
  }
}

class _ExamResultDialog extends StatefulWidget {
  const _ExamResultDialog({required this.exam});
  final Exam exam;

  @override
  State<_ExamResultDialog> createState() => _ExamResultDialogState();
}

class _ExamResultDialogState extends State<_ExamResultDialog> {
  late final _score = TextEditingController(text: _fmt(widget.exam.result?.score));
  late final _outOf = TextEditingController(text: _fmt(widget.exam.result?.outOf ?? 10.0));
  String? _error;

  static String _fmt(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());

  static double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _score.dispose();
    _outOf.dispose();
    super.dispose();
  }

  void _save() {
    final score = _parse(_score.text);
    final outOf = _parse(_outOf.text);
    final r = score == null || outOf == null ? null : ExamResult.tryCreate(score, outOf);
    if (r == null) {
      setState(() => _error = 'Escribe una calificación entre 0 y la escala (por ejemplo, 8.5 de 10).');
      return;
    }
    Navigator.of(context).pop((true, r));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Calificación de «${widget.exam.subject}»'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('La que obtuviste en el examen real. Solo se usa en tus estadísticas.'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _score,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Obtuve'),
              onSubmitted: (_) => _save(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _outOf,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'De (escala)'),
              onSubmitted: (_) => _save(),
            ),
          ),
        ]),
        if (_error case final e?) ...[
          const SizedBox(height: 8),
          Text(e, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ]),
      actions: [
        if (widget.exam.result != null)
          TextButton(onPressed: () => Navigator.of(context).pop((true, null)), child: const Text('Quitar')),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}

