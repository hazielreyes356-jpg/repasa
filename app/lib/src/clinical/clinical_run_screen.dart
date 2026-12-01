import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../mentor/mentor_providers.dart';
import '../mentor/mentor_voice.dart';
import '../mentor/mentor_widgets.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'clinical_providers.dart';
import 'clinical_screen.dart';

/// Casos por guardia (los de Investigación van de uno en uno).
const kCasesPerShift = 3;

/// Recorrido del simulador: Guardia médica (con tiempo por decisión) o
/// Investigación (pedir estudios e interpretarlos). Solo usa casos que el
/// estudiante aprobó.
class ClinicalRunScreen extends ConsumerStatefulWidget {
  const ClinicalRunScreen({super.key, required this.mode, this.caseId});

  final ClinicalMode mode;

  /// Un caso concreto (desde su revisión) o null para elegir al azar.
  final String? caseId;

  @override
  ConsumerState<ClinicalRunScreen> createState() => _ClinicalRunScreenState();
}

class _ClinicalRunScreenState extends ConsumerState<ClinicalRunScreen> {
  ClinicalRun? _run;
  String? _error;
  bool _saved = false;
  ClinicalResult? _result;

  // Paso actual
  ClinicalAnswer? _answer;
  ClinicalOrders? _orders;

  /// Comentario del mentor sobre la última decisión (null = calla).
  MentorLine? _mentorLine;
  final _mentorMemory = MentorMemory();
  final Set<String> _selected = {};
  final Set<String> _requested = {};
  List<ClinicalOption> _shuffled = const [];
  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    stopMentorVoice();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final pack = await ref.read(clinicalPackProvider.future);
      final db = ref.read(databaseProvider);
      var cases = await db.clinical.approved(pack, widget.mode);
      final only = widget.caseId;
      if (only != null) cases = cases.where((c) => c.id == only).toList();
      if (cases.isEmpty) {
        setState(() => _error = 'No hay casos aprobados de ${widget.mode.label}. Revisa y aprueba alguno primero.');
        return;
      }
      cases = [...cases]..shuffle(math.Random());
      final n = widget.mode == ClinicalMode.guardia ? kCasesPerShift : 1;
      if (!mounted) return;
      setState(() => _run = ClinicalRun(mode: widget.mode, cases: cases.take(n).toList()));
      _enterStep();
    } on Object catch (e) {
      if (mounted) setState(() => _error = 'No se pudo preparar: $e');
    }
  }

  void _enterStep() {
    final run = _run!;
    _ticker?.cancel();
    _answer = null;
    _orders = null;
    _mentorLine = null;
    _selected.clear();
    _requested.clear();
    final step = run.currentStep;
    _shuffled = [...step.options]..shuffle(math.Random());
    _watch
      ..reset()
      ..start();
    final secs = run.mode == ClinicalMode.guardia ? step.seconds : null;
    if (step.kind == ClinicalStepKind.question && secs != null) {
      _left = secs;
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _left--);
        if (_left <= 0) _choose(null);
      });
    }
    setState(() {});
  }

  void _choose(String? optionId) {
    final run = _run;
    if (run == null || _answer != null) return;
    _ticker?.cancel();
    _watch.stop();
    final a = run.answer(optionId, ms: _watch.elapsedMilliseconds);
    final settings = ref.read(mentorSettingsProvider).value ?? const MentorSettings();
    final line = Mentor.onClinical(a, settings, _mentorMemory);
    if (line != null && settings.voice) speakMentor(line.text);
    setState(() {
      _answer = a;
      _mentorLine = line;
    });
  }

  void _confirmOrders() {
    final run = _run;
    if (run == null || _orders != null) return;
    _watch.stop();
    setState(() => _orders = run.order({..._requested}));
  }

  Future<void> _next() async {
    final run = _run;
    if (run == null) return;
    if (run.next()) {
      _enterStep();
      return;
    }
    _ticker?.cancel();
    setState(() {});
    if (_saved) return;
    _saved = true;
    try {
      final r = await ref.read(databaseProvider).clinical.save(run);
      if (mounted) setState(() => _result = r);
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar el resultado: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = _run;
    // Ajustes del mentor listos para la primera decisión.
    ref.watch(mentorSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.mode.label)),
      body: _error != null
          ? EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'Sin casos para empezar',
              message: _error!,
              action: FilledButton(onPressed: () => context.pop(), child: const Text('Volver')),
            )
          : run == null
              ? const Center(child: CircularProgressIndicator())
              : run.finished
                  ? _Summary(run: run, result: _result)
                  : _stepView(context, run),
    );
  }

  Widget _stepView(BuildContext context, ClinicalRun run) {
    final c = DistrictColors.of(context);
    final x = run.currentCase;
    final step = run.currentStep;
    final timed = run.mode == ClinicalMode.guardia && step.seconds != null && step.kind == ClinicalStepKind.question;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
      const SimulationBanner(),
      const SizedBox(height: 12),
      Text(
        'Caso ${run.caseIndex + 1} de ${run.cases.length} · paso ${run.stepIndex + 1} de ${x.steps.length}',
        style: TextStyle(color: c.muted, fontSize: 12.5),
      ),
      Text(x.title, style: Theme.of(context).textTheme.titleLarge),
      Text(x.specialty, style: TextStyle(color: c.muted)),
      if (timed && _answer == null) ...[
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.timer_outlined, size: 18),
          const SizedBox(width: 6),
          Text('$_left s'),
          const SizedBox(width: 8),
          Expanded(
            child: LinearProgressIndicator(
              value: (_left / step.seconds!).clamp(0.0, 1.0),
              color: _left <= 10 ? DistrictPalette.veryHard : c.gold,
              backgroundColor: c.muted.withValues(alpha: 0.2),
            ),
          ),
        ]),
      ],
      const SizedBox(height: 12),
      Text(step.text, style: const TextStyle(fontSize: 16)),
      if (step.findings.isNotEmpty) ...[
        const SizedBox(height: 6),
        for (final f in step.findings) Text('• $f'),
      ],
      const SizedBox(height: 14),
      if (step.kind == ClinicalStepKind.orders) ..._ordersView(context, run, step) else ..._questionView(context, run, step),
    ]);
  }

  List<Widget> _questionView(BuildContext context, ClinicalRun run, ClinicalStep step) {
    final c = DistrictColors.of(context);
    final a = _answer;
    final out = <Widget>[
      Text(step.question, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      const SizedBox(height: 8),
      for (final o in _shuffled)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: a == null
              ? OutlinedButton(
                  style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.all(12)),
                  onPressed: () => _choose(o.id),
                  child: Text(o.text),
                )
              : Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: o.correct
                          ? const Color(0xFF3FA66B)
                          : (o.id == a.optionId ? DistrictPalette.veryHard : c.muted.withValues(alpha: 0.4)),
                      width: o.correct || o.id == a.optionId ? 2 : 1,
                    ),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.text),
                    if (o.correct || o.id == a.optionId) ...[
                      const SizedBox(height: 4),
                      Text(o.feedback, style: TextStyle(color: c.muted, fontSize: 13)),
                    ],
                  ]),
                ),
        ),
    ];
    if (a != null) {
      out.addAll([
        Text(
          a.timedOut ? 'Se acabó el tiempo.' : (a.correct ? 'Decisión correcta.' : 'Decisión incorrecta.'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: a.correct ? const Color(0xFF3FA66B) : DistrictPalette.veryHard,
          ),
        ),
        const SizedBox(height: 6),
        Text(step.explanation),
        const SizedBox(height: 8),
        CaseReferences(clinicalCase: run.currentCase, only: step.refs),
        if (_mentorLine case final m?) ...[
          const SizedBox(height: 8),
          MentorNote(key: ValueKey('${run.caseIndex}-${run.stepIndex}'), line: m),
        ],
        const SizedBox(height: 8),
        FilledButton(onPressed: _next, child: const Text('Siguiente')),
      ]);
    }
    return out;
  }

  List<Widget> _ordersView(BuildContext context, ClinicalRun run, ClinicalStep step) {
    final c = DistrictColors.of(context);
    final o = _orders;
    return [
      for (final st in step.studies)
        Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CheckboxListTile(
              value: _selected.contains(st.id) || _requested.contains(st.id),
              onChanged: _requested.contains(st.id) || o != null
                  ? null
                  : (v) => setState(() {
                        if (v ?? false) {
                          _selected.add(st.id);
                        } else {
                          _selected.remove(st.id);
                        }
                      }),
              title: Text(st.name),
              subtitle: _requested.contains(st.id)
                  ? Text('Resultado: ${st.result}', style: const TextStyle(fontWeight: FontWeight.w600))
                  : null,
            ),
            if (o != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Text(
                  st.useful
                      ? (_requested.contains(st.id) ? '✓ Necesario y lo pediste.' : 'Necesario: faltó pedirlo.')
                      : (_requested.contains(st.id) ? 'No era necesario.' : 'Bien: no hacía falta.'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: st.useful == _requested.contains(st.id) ? const Color(0xFF3FA66B) : DistrictPalette.veryHard,
                  ),
                ),
              ),
          ]),
        ),
      const SizedBox(height: 6),
      if (o == null)
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: _selected.isEmpty
                ? null
                : () => setState(() {
                      _requested.addAll(_selected);
                      _selected.clear();
                    }),
            icon: const Icon(Icons.send_outlined),
            label: const Text('Solicitar'),
          ),
          FilledButton(
            onPressed: _requested.isEmpty ? null : _confirmOrders,
            child: const Text('Terminé de pedir estudios'),
          ),
        ])
      else ...[
        Text(
          'Pediste ${o.useful} necesarios, ${o.extra} innecesarios y te faltaron ${o.missed}.',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(step.explanation),
        const SizedBox(height: 8),
        CaseReferences(clinicalCase: run.currentCase, only: step.refs),
        const SizedBox(height: 8),
        FilledButton(onPressed: _next, child: const Text('Siguiente')),
      ],
      if (o == null && _requested.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Marca los estudios y pulsa «Solicitar» para ver sus resultados.',
              style: TextStyle(color: c.muted, fontSize: 12.5)),
        ),
    ];
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.run, required this.result});
  final ClinicalRun run;
  final ClinicalResult? result;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final total = run.answers.length;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
      const SimulationBanner(),
      const SizedBox(height: 16),
      Text(
        run.mode == ClinicalMode.guardia ? 'Guardia terminada' : 'Investigación terminada',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 6),
      Text('$total ${total == 1 ? 'decisión' : 'decisiones'}: ${run.correct} correctas.'),
      if (run.answers.any((a) => a.timedOut))
        Text('Se te acabó el tiempo en ${run.answers.where((a) => a.timedOut).length}.'),
      for (final o in run.orders)
        Text('Estudios: ${o.useful} necesarios, ${o.extra} innecesarios, ${o.missed} faltantes.'),
      const SizedBox(height: 8),
      Text(
        result == null
            ? 'Guardando el resultado…'
            : 'Resultado guardado. Cuenta para el atributo «Toma de decisiones clínicas simuladas».',
        style: TextStyle(color: c.muted, fontSize: 12.5),
      ),
      const SizedBox(height: 16),
      for (final x in run.cases)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(x.title),
            subtitle: Text(
              '${run.answers.where((a) => a.caseId == x.id && a.correct).length} de '
              '${run.answers.where((a) => a.caseId == x.id).length} correctas',
            ),
          ),
        ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(onPressed: () => context.pop(), child: const Text('Volver al simulador')),
      ),
    ]);
  }
}
