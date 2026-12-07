import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'eval_common.dart';
import 'eval_providers.dart';

/// ARCHIVO DE ERRORES (Fase 4): cada pregunta que fallaste en un examen
/// terminado, con su estado de recuperación y tus notas.
class ErrorArchiveScreen extends ConsumerStatefulWidget {
  const ErrorArchiveScreen({super.key});

  @override
  ConsumerState<ErrorArchiveScreen> createState() => _ErrorArchiveScreenState();
}

class _ErrorArchiveScreenState extends ConsumerState<ErrorArchiveScreen> {
  /// `null` = todos.
  ErrorRecoveryState? _state;
  bool _confidentOnly = false;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final report = ref.watch(insightsReportProvider);
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Archivo de errores'),
        actions: [
          IconButton(
            tooltip: 'Informe de rendimiento',
            icon: const Icon(Icons.query_stats_rounded),
            onPressed: () => context.push('/evaluacion/informe'),
          ),
        ],
      ),
      body: report.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No se pudo leer el archivo de errores: $e'),
          ),
        ),
        data: (r) {
          final all = r.errors;
          int count(ErrorRecoveryState? s) => s == null ? all.length : all.where((e) => e.state == s).length;
          final shown = [
            for (final e in all)
              if ((_state == null || e.state == _state) && (!_confidentOnly || e.confidentError)) e,
          ];
          final unrecovered = all.where((e) => e.state != ErrorRecoveryState.recovered).length;
          return ListView(
            padding: EdgeInsets.fromLTRB(pad, 16, pad, 48),
            children: [
              ReadingWidth(
                maxWidth: 980,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(
                    'Cada pregunta que respondiste mal en un examen terminado (las que dejaste en blanco no '
                    'cuentan como error). Se da por recuperada cuando la aciertas en '
                    '${ExamErrorEntry.recoveredAfter} exámenes distintos seguidos después del último error; '
                    'una respuesta incorrecta o en blanco reinicia la cuenta.',
                    style: TextStyle(color: c.muted),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ChoiceChip(
                      label: Text('Todos (${count(null)})'),
                      selected: _state == null,
                      onSelected: (_) => setState(() => _state = null),
                    ),
                    for (final s in ErrorRecoveryState.values)
                      ChoiceChip(
                        avatar: Icon(_stateIcon(s), size: 18),
                        label: Text('${s.label} (${count(s)})'),
                        selected: _state == s,
                        onSelected: (_) => setState(() => _state = s),
                      ),
                    FilterChip(
                      label: const Text('Solo falladas estando seguro'),
                      selected: _confidentOnly,
                      onSelected: (v) => setState(() => _confidentOnly = v),
                    ),
                  ]),
                  if (unrecovered > 0) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        onPressed: () => context.push(
                          '/evaluacion/nuevo?modo=${EvalMode.recovery.id}',
                          extra: EvalSetupRequest(
                            config: EvalMode.recovery.defaults.copyWith(
                              recoveryKinds: const [RecoveryKind.incorrect],
                            ),
                            name: '${EvalMode.recovery.label}: falladas',
                          ),
                        ),
                        icon: Icon(modeIcon(EvalMode.recovery)),
                        label: const Text('Practicar las falladas en la Reconquista'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (all.isEmpty)
                    Text('No tienes errores en exámenes terminados.', style: TextStyle(color: c.muted))
                  else if (shown.isEmpty)
                    Text('Ningún error con este filtro.', style: TextStyle(color: c.muted))
                  else
                    for (final e in shown) _ErrorCard(entry: e),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

IconData _stateIcon(ErrorRecoveryState s) => switch (s) {
      ErrorRecoveryState.pending => Icons.radio_button_unchecked_rounded,
      ErrorRecoveryState.recovering => Icons.timelapse_rounded,
      ErrorRecoveryState.recovered => Icons.check_circle_outline_rounded,
    };

Color _stateColor(ErrorRecoveryState s, DistrictColors c) => switch (s) {
      ErrorRecoveryState.pending => c.crimson,
      ErrorRecoveryState.recovering => c.gold,
      ErrorRecoveryState.recovered => correctColor,
    };

String _plainStem(String markup) {
  final s = Markup.toPlainText(markup).replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.length > 180 ? '${s.substring(0, 180)}…' : s;
}

String _day(int ms) {
  final w = formatWhen(ms);
  final comma = w.indexOf(',');
  return comma < 0 ? w : w.substring(0, comma);
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.entry});

  final ExamErrorEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final e = entry;
    final tone = _stateColor(e.state, c);
    final note = e.note;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showErrorDetail(context, e),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(_stateIcon(e.state), color: tone, size: 20, semanticLabel: e.state.label),
                const SizedBox(width: 6),
                Text(e.state.label, style: TextStyle(color: tone, fontWeight: FontWeight.w700)),
                if (e.confidentError) ...[
                  const SizedBox(width: 10),
                  Icon(Icons.report_problem_outlined, size: 18, color: c.crimson),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text('Fallada estando seguro',
                        overflow: TextOverflow.ellipsis, style: TextStyle(color: c.crimson, fontSize: 12.5)),
                  ),
                ],
                const Spacer(),
                Icon(Icons.chevron_right_rounded, color: c.muted),
              ]),
              const SizedBox(height: 6),
              Text(_plainStem(e.snapshot.stem), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                [
                  if (e.snapshot.topicPath.isNotEmpty) e.snapshot.topicPath,
                  'Fallada ${e.timesFailed} ${e.timesFailed == 1 ? 'vez' : 'veces'}',
                  'último error: ${_day(e.lastErrorAt)}',
                  'tu respuesta: ${e.wrongKey} · correcta: ${e.correctKey}',
                ].join(' · '),
                style: TextStyle(color: c.muted, fontSize: 12.5),
              ),
              if (note != null) ...[
                const SizedBox(height: 4),
                Row(children: [
                  Icon(Icons.sticky_note_2_outlined, size: 16, color: c.gold),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      [
                        if (note.type != null) note.type!.label,
                        if (note.note.isNotEmpty) note.note.replaceAll('\n', ' '),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.gold, fontSize: 12.5),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Detalle de un error con el editor de notas. En pantallas estrechas ocupa
/// toda la pantalla.
Future<void> showErrorDetail(BuildContext context, ExamErrorEntry entry) {
  final narrow = MediaQuery.sizeOf(context).width < 640;
  return showDialog<void>(
    context: context,
    builder: (ctx) => narrow
        ? Dialog.fullscreen(child: ErrorDetailView(entry: entry))
        : Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
              child: ErrorDetailView(entry: entry),
            ),
          ),
  );
}

class ErrorDetailView extends ConsumerStatefulWidget {
  const ErrorDetailView({super.key, required this.entry});

  final ExamErrorEntry entry;

  @override
  ConsumerState<ErrorDetailView> createState() => _ErrorDetailViewState();
}

class _ErrorDetailViewState extends ConsumerState<ErrorDetailView> {
  late final TextEditingController _note =
      TextEditingController(text: widget.entry.note?.note ?? '');
  late ExamErrorType? _type = widget.entry.note?.type;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(databaseProvider).insights.saveErrorNote(
            questionId: widget.entry.questionId,
            cardId: widget.entry.cardId,
            type: _type,
            note: _note.text,
          );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Nota guardada.')));
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar la nota: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final e = widget.entry;
    final s = e.snapshot;
    final tone = _stateColor(e.state, c);
    final conf = e.lastErrorConfidence;
    final canSave = e.questionId != null || e.cardId != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Error'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Cerrar',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(children: [
            Icon(_stateIcon(e.state), color: tone),
            const SizedBox(width: 6),
            Text(e.state.label, style: TextStyle(color: tone, fontWeight: FontWeight.w700, fontSize: 16)),
          ]),
          const SizedBox(height: 6),
          Text(
            [
              'Fallada ${e.timesFailed} ${e.timesFailed == 1 ? 'vez' : 'veces'} de ${e.attempts} '
                  '${e.attempts == 1 ? 'intento' : 'intentos'}',
              'primer error: ${_day(e.firstErrorAt)}',
              'último error: ${_day(e.lastErrorAt)}',
              'último intento: ${_day(e.lastAttemptAt)} (${switch (e.lastOutcome) {
                AnswerOutcome.correct => 'correcta',
                AnswerOutcome.incorrect => 'incorrecta',
                AnswerOutcome.blank => 'en blanco',
              }})',
              'confianza en el último error: ${conf?.label ?? 'sin registrar'}',
              if (e.state != ErrorRecoveryState.recovered)
                'aciertos seguidos desde el último error: ${e.correctStreak} de ${ExamErrorEntry.recoveredAfter}',
            ].join(' · '),
            style: TextStyle(color: c.muted, fontSize: 13),
          ),
          if (s.topicPath.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(s.topicPath, style: TextStyle(color: c.muted, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          if (s.caseData != null) CasePanel(data: s.caseData!, initiallyExpanded: false),
          MarkupView(s.stem, style: const TextStyle(fontSize: 16.5)),
          const SizedBox(height: 12),
          for (final o in s.options)
            OptionTile(
              letter: o.key,
              text: o.text,
              mark: o.key == s.answer
                  ? OptionMark.missedCorrect
                  : (o.key == e.wrongKey ? OptionMark.wrong : OptionMark.none),
            ),
          ExplanationPanel(snapshot: s, selectedKey: e.wrongKey),
          const SizedBox(height: 18),
          const SectionHeader('Tus notas', icon: Icons.edit_note_rounded),
          const SizedBox(height: 6),
          Text(
            'Tipo de error: lo eliges tú; la app no asigna causas.',
            style: TextStyle(color: c.muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          LabeledDropdown<ExamErrorType?>(
            label: 'Tipo de error',
            value: _type,
            items: [
              const DropdownMenuItem<ExamErrorType?>(value: null, child: Text('Sin elegir')),
              for (final t in ExamErrorType.values)
                DropdownMenuItem<ExamErrorType?>(value: t, child: Text(t.label)),
            ],
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 8,
            maxLength: InsightsRepository.maxNoteLength,
            decoration: const InputDecoration(
              labelText: 'Nota',
              hintText: 'Por qué me equivoqué, qué confundí y qué debo recordar',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _saving || !canSave ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: const Text('Guardar nota'),
            ),
          ),
        ],
      ),
    );
  }
}
