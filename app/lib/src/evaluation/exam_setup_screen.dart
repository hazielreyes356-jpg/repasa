import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_voice.dart';
import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'eval_common.dart';
import 'eval_providers.dart';
import 'exam_companion.dart';

const _countChoices = [5, 10, 15, 20, 25, 30, 40, 50, 60, 75, 100, 120, 150, 200, 250, 300];
const _minuteChoices = [10, 15, 20, 30, 45, 60, 75, 90, 120, 150, 180, 240, 300];
const _secondChoices = [15, 20, 30, 45, 60, 90, 120, 180];
const _lengthChoices = [80, 150, 250, 400];

/// Configuración de un examen: origen, filtros, número de preguntas,
/// tiempo y presentación. Muestra cuántas preguntas reales hay (nunca se
/// rellena).
class ExamSetupScreen extends ConsumerStatefulWidget {
  const ExamSetupScreen({super.key, required this.initial});

  final EvalSetupRequest initial;

  @override
  ConsumerState<ExamSetupScreen> createState() => _ExamSetupScreenState();
}

class _ExamSetupScreenState extends ConsumerState<ExamSetupScreen> {
  /// Elige la frase del acompañante una vez por pantalla.
  late final int _voiceSeed = ref.read(companionRandomProvider).nextInt(1 << 20);

  late EvalConfig _config = widget.initial.config.normalized();
  late final TextEditingController _name = TextEditingController(text: widget.initial.name);
  final _random = math.Random();
  CandidatePool? _pool;
  String? _poolError;
  bool _loading = true;
  bool _starting = false;
  int _version = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    super.dispose();
  }

  void _update(EvalConfig next) {
    setState(() => _config = next);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => unawaited(_refresh()));
  }

  Future<void> _refresh() async {
    final v = ++_version;
    setState(() => _loading = true);
    try {
      final pool = await ref.read(databaseProvider).evaluation.candidates(_config.normalized(), random: _random);
      if (!mounted || v != _version) return;
      setState(() {
        _pool = pool;
        _poolError = null;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted || v != _version) return;
      setState(() {
        _pool = null;
        _poolError = '$e';
        _loading = false;
      });
    }
  }

  void _changeMode(EvalMode m) {
    final d = m.defaults;
    _update(d.copyWith(
      deckIds: _config.deckIds,
      specialties: _config.specialties,
      topics: _config.topics,
      tags: _config.tags,
      difficulties: _config.difficulties,
      cognitiveLevels: _config.cognitiveLevels,
      reviewedOnly: _config.reviewedOnly,
    ));
  }

  Future<void> _start() async {
    final pool = _pool;
    if (pool == null || _starting) return;
    final cfg = _config.normalized();
    final plan = ExamBuilder.build(pool.candidates, cfg, random: _random);
    if (plan.items.isEmpty) {
      showMessage(context, 'No hay preguntas que cumplan los filtros.');
      return;
    }
    if (plan.isShort || plan.notes.isNotEmpty) {
      final ok = await confirmDialog(
        context,
        title: 'Hay menos preguntas de las pedidas',
        message: '${plan.notes.join('\n')}\n\nEl examen tendrá ${plan.items.length} preguntas.',
        confirmLabel: 'Empezar con ${plan.items.length}',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _starting = true);
    try {
      await startExamWith(context, ref, name: _name.text, config: cfg, items: plan.items, replace: true);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _saveTemplate() async {
    final name = await askText(context,
        title: 'Guardar como plantilla', label: 'Nombre', initial: _name.text.trim());
    if (name == null || !mounted) return;
    try {
      await ref.read(databaseProvider).evaluation.saveTemplate(name, _config);
      if (mounted) showMessage(context, 'Plantilla «$name» guardada');
    } on QuestionValidationException catch (e) {
      if (mounted) showMessage(context, e.toString());
    }
  }

  Future<void> _reviewGenerated() async {
    final gen = _pool?.generation;
    if (gen == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => _GeneratedDialog(result: gen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final cfg = _config;
    final facets = ref.watch(questionFacetsProvider).value ?? const QuestionFacets();
    final tree = ref.watch(deckTreeProvider).value;
    final cases = ref.watch(questionCasesProvider).value ?? const <QuestionCase>[];
    final caseCounts = ref.watch(caseQuestionCountsProvider).value ?? const <String, int>{};
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final recovery = cfg.mode == EvalMode.recovery;
    final casesMode = cfg.mode == EvalMode.cases;

    Widget chips<T>(List<T> values, Set<T> selected, String Function(T) label, void Function(Set<T>) onChanged) =>
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final v in values)
            FilterChip(
              label: Text(label(v)),
              selected: selected.contains(v),
              onSelected: (on) {
                final next = {...selected};
                if (on) {
                  next.add(v);
                } else {
                  next.remove(v);
                }
                onChanged(next);
              },
            ),
        ]);

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Text(t, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
        );

    final pool = _pool;
    // Mismo cálculo que al empezar (el tamaño no depende del azar).
    final preview = pool == null ? null : ExamBuilder.build(pool.candidates, cfg.normalized(), random: math.Random(1));
    final available = preview?.available;

    return Scaffold(
      appBar: AppBar(
        title: Text(cfg.mode.label),
        actions: [
          IconButton(
            tooltip: 'Guardar como plantilla',
            icon: const Icon(Icons.bookmark_add_outlined),
            onPressed: _saveTemplate,
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 24),
        children: [
          ReadingWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LabeledDropdown<EvalMode>(
                label: 'Modo',
                value: cfg.mode,
                items: [
                  for (final m in EvalMode.values) DropdownMenuItem(value: m, child: Text(m.label)),
                ],
                onChanged: (m) {
                  if (m != null) _changeMode(m);
                },
              ),
              const SizedBox(height: 6),
              Text(cfg.mode.description, style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 12),
              ExamCompanionNote(
                expression: CompanionExpression.welcome,
                message: examStartLineFor(ref.watch(companionProvider), cfg.mode, _voiceSeed),
              ),
              TextField(
                controller: _name,
                maxLength: 200,
                decoration: InputDecoration(labelText: 'Nombre (opcional)', hintText: cfg.mode.label),
              ),

              if (!recovery && !casesMode) ...[
                title('Origen de las preguntas'),
                LabeledDropdown<EvalSource>(
                  label: 'Origen',
                  value: cfg.source,
                  items: [
                    for (final s in EvalSource.values) DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (s) {
                    if (s == null) return;
                    _update(cfg.copyWith(source: s, includeGenerated: s.usesCards));
                  },
                ),
                if (cfg.source.usesCards) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Las tarjetas se convierten en preguntas: el frente es la pregunta, el reverso la respuesta y '
                    'los distractores salen de otros reversos del mismo mazo o tema. No cambian tus tarjetas.',
                    style: TextStyle(color: c.muted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 8),
                  LabeledDropdown<int>(
                    label: 'Largo máximo de la respuesta de una tarjeta',
                    value: _lengthChoices.contains(cfg.maxGeneratedAnswerLength) ? cfg.maxGeneratedAnswerLength : null,
                    items: [
                      for (final n in _lengthChoices) DropdownMenuItem(value: n, child: Text('$n caracteres')),
                    ],
                    onChanged: (n) {
                      if (n != null) _update(cfg.copyWith(maxGeneratedAnswerLength: n));
                    },
                  ),
                ],
              ],

              if (recovery) ...[
                title('Qué recuperar de tu historial'),
                chips<RecoveryKind>(
                  RecoveryKind.values,
                  cfg.recoveryKinds.toSet(),
                  (k) => k.label,
                  (s) => _update(cfg.copyWith(recoveryKinds: [for (final k in RecoveryKind.values) if (s.contains(k)) k])),
                ),
                const SizedBox(height: 4),
                Text('Se usa tu último intento de cada pregunta en exámenes terminados.',
                    style: TextStyle(color: c.muted, fontSize: 12.5)),
              ],

              title('Número de preguntas'),
              LabeledDropdown<int>(
                label: 'Preguntas',
                value: cfg.count,
                items: [
                  for (final n in {..._countChoices, cfg.count}.toList()..sort())
                    DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (n) {
                  if (n != null) _update(cfg.copyWith(count: n));
                },
              ),

              title('Filtros'),
              Row(children: [
                Expanded(
                  child: Text(
                    cfg.deckIds.isEmpty
                        ? 'Todos los mazos'
                        : [for (final id in cfg.deckIds) tree?.fullName(id) ?? 'Mazo'].join(' · '),
                    style: TextStyle(color: cfg.deckIds.isEmpty ? c.muted : c.text),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await pickDecks(context, ref, cfg.deckIds);
                    if (picked != null && mounted) _update(_config.copyWith(deckIds: picked));
                  },
                  icon: const Icon(Icons.layers_outlined),
                  label: const Text('Mazos'),
                ),
              ]),
              if (facets.specialties.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Especialidades', style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 4),
                chips<String>(facets.specialties, cfg.specialties.toSet(), (s) => s,
                    (s) => _update(cfg.copyWith(specialties: s.toList()))),
              ],
              if (facets.topics.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Temas', style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 4),
                chips<String>(facets.topics, cfg.topics.toSet(), (s) => s,
                    (s) => _update(cfg.copyWith(topics: s.toList()))),
              ],
              if (facets.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Etiquetas', style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 4),
                chips<String>(facets.tags, cfg.tags.toSet(), (s) => s, (s) => _update(cfg.copyWith(tags: s.toList()))),
              ],
              if (!recovery) ...[
                const SizedBox(height: 8),
                Text('Dificultad', style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 4),
                chips<QuestionDifficulty>(
                  QuestionDifficulty.values,
                  {for (final d in cfg.difficulties) ?QuestionDifficulty.fromLevel(d)},
                  (d) => d.label,
                  (s) => _update(cfg.copyWith(difficulties: [for (final d in s) d.level])),
                ),
                const SizedBox(height: 8),
                Text('Nivel cognitivo', style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 4),
                chips<CognitiveLevel>(
                  CognitiveLevel.values,
                  {for (final l in cfg.cognitiveLevels) ?CognitiveLevel.fromLevel(l)},
                  (l) => l.label,
                  (s) => _update(cfg.copyWith(cognitiveLevels: [for (final l in s) l.level])),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Solo preguntas revisadas'),
                  subtitle: const Text('Las que marcaste como revisadas en el Archivo'),
                  value: cfg.reviewedOnly,
                  onChanged: (v) => _update(cfg.copyWith(reviewedOnly: v)),
                ),
              ],
              if (casesMode) ...[
                title('Casos clínicos'),
                if (cases.isEmpty)
                  Text('Aún no tienes casos. Créalos en «Casos clínicos» o impórtalos con sus preguntas.',
                      style: TextStyle(color: c.muted))
                else
                  chips<QuestionCase>(
                    [for (final x in cases) if (x.archivedAt == null) x],
                    {for (final x in cases) if (cfg.caseIds.contains(x.id)) x},
                    (x) => '${x.title} (${caseCounts[x.id] ?? 0})',
                    (s) => _update(cfg.copyWith(caseIds: [for (final x in s) x.id])),
                  ),
                const SizedBox(height: 4),
                Text('Sin elegir, entran todos. Cada caso entra completo, con sus preguntas en orden.',
                    style: TextStyle(color: c.muted, fontSize: 12.5)),
              ],

              if (!casesMode && !recovery) ...[
                title('Reparto'),
                LabeledDropdown<EvalDistribution>(
                  label: 'Cómo repartir las preguntas',
                  value: cfg.distribution,
                  items: [
                    for (final d in EvalDistribution.values) DropdownMenuItem(value: d, child: Text(d.label)),
                  ],
                  onChanged: (d) {
                    if (d != null) _update(cfg.copyWith(distribution: d));
                  },
                ),
                if (cfg.distribution == EvalDistribution.bySpecialty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Pon un peso a cada especialidad (por ejemplo 30, 25, 20…). Tú decides el reparto: '
                    'Repasa no usa ni inventa la distribución de un examen oficial.',
                    style: TextStyle(color: c.muted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 6),
                  if (facets.specialties.isEmpty)
                    Text('Tus preguntas aún no tienen especialidad.', style: TextStyle(color: c.muted)),
                  for (final sp in facets.specialties)
                    _WeightRow(
                      key: ValueKey('peso-$sp'),
                      label: sp,
                      value: cfg.specialtyWeights[sp] ?? 0,
                      onChanged: (w) {
                        final next = {...cfg.specialtyWeights};
                        if (w <= 0) {
                          next.remove(sp);
                        } else {
                          next[sp] = w;
                        }
                        _update(_config.copyWith(specialtyWeights: next));
                      },
                    ),
                ],
              ],

              title('Tiempo'),
              LabeledDropdown<int>(
                label: 'Tiempo total',
                value: cfg.timeLimitMinutes ?? 0,
                items: [
                  const DropdownMenuItem(value: 0, child: Text('Sin límite')),
                  for (final m in {..._minuteChoices, ?cfg.timeLimitMinutes}.toList()..sort())
                    DropdownMenuItem(value: m, child: Text('$m minutos')),
                ],
                onChanged: (m) => _update(cfg.copyWith(timeLimitMinutes: () => m == null || m == 0 ? null : m)),
              ),
              const SizedBox(height: 10),
              LabeledDropdown<int>(
                label: 'Tiempo por pregunta',
                value: cfg.perQuestionSeconds ?? 0,
                items: [
                  const DropdownMenuItem(value: 0, child: Text('Sin límite')),
                  for (final s in {..._secondChoices, ?cfg.perQuestionSeconds}.toList()..sort())
                    DropdownMenuItem(value: s, child: Text('$s segundos')),
                ],
                onChanged: (s) => _update(cfg.copyWith(perQuestionSeconds: () => s == null || s == 0 ? null : s)),
              ),
              if (cfg.perQuestionSeconds != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Al acabarse el tiempo de una pregunta, se pasa a la siguiente y ya no se puede responder.',
                      style: TextStyle(color: c.muted, fontSize: 12.5)),
                ),

              title('Presentación'),
              LabeledDropdown<EvalFeedback>(
                label: 'Ver si acertaste',
                value: cfg.feedback,
                items: [
                  for (final f in EvalFeedback.values) DropdownMenuItem(value: f, child: Text(f.label)),
                ],
                onChanged: (f) {
                  if (f != null) _update(cfg.copyWith(feedback: f));
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Barajar el orden de las preguntas'),
                value: cfg.shuffleQuestions,
                onChanged: casesMode ? null : (v) => _update(cfg.copyWith(shuffleQuestions: v)),
                subtitle: casesMode ? const Text('Los casos se barajan; sus preguntas mantienen su orden') : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Barajar las opciones'),
                subtitle: const Text('La respuesta correcta se conserva'),
                value: cfg.shuffleOptions,
                onChanged: (v) => _update(cfg.copyWith(shuffleOptions: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Escala de confianza'),
                subtitle: const Text('Antes de ver la respuesta: al azar, con dudas, seguro o completamente seguro. '
                    'No cambia la calificación ni tus tarjetas.'),
                value: cfg.confidenceEnabled,
                onChanged: (v) => _update(cfg.copyWith(confidenceEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Navegación libre'),
                subtitle: const Text('Volver a preguntas anteriores y saltar entre ellas'),
                value: cfg.freeNavigation,
                onChanged: (v) => _update(cfg.copyWith(freeNavigation: v)),
              ),

              title('Disponibles'),
              GlassPanel(
                child: _loading && pool == null
                    ? const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
                    : _poolError != null
                        ? Text('No se pudieron contar las preguntas: $_poolError')
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              available == 0
                                  ? 'Ninguna pregunta cumple los filtros.'
                                  : '$available ${available == 1 ? 'pregunta cumple' : 'preguntas cumplen'} los filtros; '
                                      'el examen tendrá ${preview?.items.length ?? 0}.',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (pool != null && pool.generation != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Del Archivo: ${pool.bankCount} · generadas desde tarjetas: ${pool.generatedCount}',
                                style: TextStyle(color: c.muted),
                              ),
                              if (pool.generation!.excluded.isNotEmpty)
                                Text(
                                  'Tarjetas que no se pudieron convertir: '
                                  '${[for (final e in pool.generation!.summary.entries) '${e.key.label} (${e.value})'].join(', ')}',
                                  style: TextStyle(color: c.muted, fontSize: 12.5),
                                ),
                              if (pool.generatedCount > 0)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: _reviewGenerated,
                                    icon: const Icon(Icons.visibility_outlined),
                                    label: const Text('Ver las preguntas generadas'),
                                  ),
                                ),
                            ],
                            if (_loading)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: LinearProgressIndicator(),
                              ),
                          ]),
              ),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(pad, 8, pad, 12),
          child: ReadingWidth(
            child: FilledButton.icon(
              onPressed: _starting || _loading || (preview?.items.isEmpty ?? true) ? null : _start,
              icon: _starting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.play_arrow_rounded),
              label: const Text('Empezar'),
            ),
          ),
        ),
      ),
    );
  }
}

/// Peso de una especialidad (0 = no entra).
class _WeightRow extends StatefulWidget {
  const _WeightRow({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_WeightRow> createState() => _WeightRowState();
}

class _WeightRowState extends State<_WeightRow> {
  late final TextEditingController _c =
      TextEditingController(text: widget.value == 0 ? '' : '${widget.value}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(widget.label)),
          SizedBox(
            width: 90,
            child: TextField(
              controller: _c,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.end,
              decoration: const InputDecoration(hintText: '0', isDense: true),
              onChanged: (v) => widget.onChanged(int.tryParse(v.trim()) ?? 0),
            ),
          ),
        ]),
      );
}

/// Preguntas generadas desde tarjetas: se pueden revisar y guardar en el
/// Archivo (para editarlas después). Las que no se guardan solo se usan en
/// este examen.
class _GeneratedDialog extends ConsumerStatefulWidget {
  const _GeneratedDialog({required this.result});

  final GenerationResult result;

  @override
  ConsumerState<_GeneratedDialog> createState() => _GeneratedDialogState();
}

class _GeneratedDialogState extends ConsumerState<_GeneratedDialog> {
  final _saved = <String>{};
  bool _busy = false;

  Future<void> _save(List<GeneratedQuestion> list) async {
    setState(() => _busy = true);
    final ev = ref.read(databaseProvider).evaluation;
    var n = 0;
    for (final g in list) {
      if (_saved.contains(g.cardId)) continue;
      try {
        await ev.saveGenerated(g.question);
        _saved.add(g.cardId);
        n++;
      } on QuestionValidationException {
        // Una pregunta que no cumple los límites simplemente no se guarda.
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showMessage(context, n == 1 ? '1 pregunta guardada en el Archivo' : '$n preguntas guardadas en el Archivo');
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final list = widget.result.questions;
    return AlertDialog(
      title: Text('Preguntas generadas (${list.length})'),
      content: SizedBox(
        width: 560,
        height: 480,
        child: ListView.separated(
          itemCount: list.length,
          separatorBuilder: (_, _) => const Divider(height: 18),
          itemBuilder: (_, i) {
            final q = list[i].question;
            final saved = _saved.contains(list[i].cardId);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MarkupView(q.stem, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              for (final o in q.options)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(o.key == q.answer ? Icons.check_circle_rounded : Icons.circle_outlined,
                      size: 16, color: o.key == q.answer ? correctColor : c.muted),
                  const SizedBox(width: 6),
                  Expanded(child: MarkupView(o.text)),
                ]),
              Align(
                alignment: Alignment.centerRight,
                child: saved
                    ? Text('Guardada en el Archivo', style: TextStyle(color: c.muted, fontSize: 12.5))
                    : TextButton(
                        onPressed: _busy ? null : () => _save([list[i]]),
                        child: const Text('Guardar en el Archivo'),
                      ),
              ),
            ]);
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => _save(list),
          child: const Text('Guardar todas'),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
      ],
    );
  }
}
