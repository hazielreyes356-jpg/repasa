import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/flashcard_surface.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../widgets/card_view.dart';
import '../widgets/common.dart';
import 'mentor_providers.dart';
import 'mentor_widgets.dart';

/// MODO FEYNMAN (§9.9) sin IA: explicas el concepto sin mirar, lo comparas
/// con la tarjeta, te evalúas en los seis criterios y reconstruyes lo que
/// faltó. Solo se guardan tus marcas (y, si quieres, tu explicación en la
/// nota). No cambia la programación de FSRS.
class FeynmanScreen extends ConsumerStatefulWidget {
  const FeynmanScreen({super.key, required this.cardId});

  final String cardId;

  @override
  ConsumerState<FeynmanScreen> createState() => _FeynmanScreenState();
}

class _FeynmanScreenState extends ConsumerState<FeynmanScreen> {
  static const _steps = ['Concepto', 'Tu explicación', 'Comparar', 'Reconstruir'];

  StudyItem? _item;
  Object? _error;
  bool _loading = true;
  int _step = 0;
  bool _saving = false;
  bool _attemptSaved = false;
  bool _noteSaved = false;
  bool _appendToNote = true;

  final _explanation = TextEditingController();
  final _rebuilt = TextEditingController();
  final Map<FeynmanCriterion, FeynmanMark> _marks = {};

  @override
  void initState() {
    super.initState();
    _explanation.addListener(_onText);
    _load();
  }

  @override
  void dispose() {
    _explanation.removeListener(_onText);
    _explanation.dispose();
    _rebuilt.dispose();
    super.dispose();
  }

  void _onText() {
    if (mounted && _step == 1) setState(() {});
  }

  Future<void> _load() async {
    try {
      final item = await ref.read(databaseProvider).cards.studyItem(widget.cardId);
      if (item == null) throw StateError('Esa tarjeta ya no existe.');
      if (mounted) setState(() => _item = item);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _hasExplanationField => _item?.type.fieldDef('explanation') != null;

  bool get _canContinue => switch (_step) {
        1 => _explanation.text.trim().isNotEmpty,
        2 => _marks.length == FeynmanCriterion.values.length,
        _ => !_saving,
      };

  Future<void> _nextStep() async {
    if (_step == 2 && !_attemptSaved) {
      setState(() => _saving = true);
      try {
        await ref.read(databaseProvider).mentor.saveFeynman(cardId: widget.cardId, marks: _marks);
        _attemptSaved = true;
        _rebuilt.text = _explanation.text.trim();
      } on Object catch (e) {
        if (mounted) showMessage(context, 'No se pudo guardar tu evaluación: $e');
        return;
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    if (!mounted) return;
    if (_step < _steps.length - 1) {
      setState(() => _step++);
      return;
    }
    await _saveToNote();
    if (mounted) context.pop();
  }

  /// Añade la explicación reconstruida al final de la explicación de la nota
  /// (lo que ya había no se borra).
  Future<void> _saveToNote() async {
    final item = _item;
    final text = _rebuilt.text.trim();
    if (item == null || text.isEmpty || !_appendToNote || !_hasExplanationField || _noteSaved) return;
    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final note = await db.notes.byId(item.note.id) ?? item.note;
      final prev = note.field('explanation').trim();
      final added = '*Explicación Feynman:* $text';
      await db.notes.update(note, fields: {
        ...note.fields,
        'explanation': prev.isEmpty ? added : '$prev\n\n$added',
      });
      _noteSaved = true;
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar en la nota: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    ref.watch(mentorSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Modo Feynman')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyState(icon: Icons.error_outline, title: 'No se pudo abrir', message: '$_error')
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Row(children: [
                          for (var i = 0; i < _steps.length; i++) ...[
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Container(height: 4, color: i <= _step ? c.gold : c.muted.withValues(alpha: 0.3)),
                                const SizedBox(height: 4),
                                Text(
                                  '${i + 1}. ${_steps[i]}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: i == _step ? FontWeight.w700 : FontWeight.w400,
                                    color: i == _step ? c.text : c.muted,
                                  ),
                                ),
                              ]),
                            ),
                            if (i < _steps.length - 1) const SizedBox(width: 6),
                          ],
                        ]),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          children: [_body(context)],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: Row(children: [
                          if (_step > 0 && !(_step == 3 && _attemptSaved))
                            TextButton(onPressed: () => setState(() => _step--), child: const Text('Atrás')),
                          const Spacer(),
                          FilledButton(
                            onPressed: _canContinue && !_saving ? _nextStep : null,
                            child: Text(_step == _steps.length - 1 ? 'Terminar' : 'Siguiente'),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ),
    );
  }

  Widget _intro(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: TextStyle(color: DistrictColors.of(context).muted)),
      );

  Widget _surface(Widget child) => FlashcardSurface(style: personalizationOf(ref).cardStyle, child: child);

  Widget _body(BuildContext context) {
    final item = _item!;
    final c = DistrictColors.of(context);
    switch (_step) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _intro('Lee la pregunta. En el paso siguiente la explicarás sin mirar la respuesta, como si se la '
              'contaras a un compañero.'),
          _surface(CardFace(card: item.card, note: item.note, type: item.type, showBack: false)),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _intro('Escribe tu explicación. Estas preguntas te pueden guiar:'),
          for (final q in Mentor.socraticFor(item.card.id))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.help_outline_rounded, size: 18, color: c.gold),
                const SizedBox(width: 6),
                Expanded(child: Text(q)),
              ]),
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _explanation,
            minLines: 6,
            maxLines: 14,
            maxLength: 3000,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Mi explicación…',
              alignLabelWithHint: true,
            ),
          ),
        ]);
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _intro('Compara tu explicación con la tarjeta y evalúate con honestidad. Nadie más la ve.'),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tu explicación', style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 4),
                SelectableText(_explanation.text.trim()),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          _surface(CardFace(card: item.card, note: item.note, type: item.type, showBack: true)),
          const SizedBox(height: 16),
          for (final k in FeynmanCriterion.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(k.question, style: TextStyle(fontSize: 12.5, color: c.muted)),
                const SizedBox(height: 4),
                Wrap(spacing: 6, children: [
                  for (final m in FeynmanMark.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: _marks[k] == m,
                      onSelected: _attemptSaved ? null : (_) => setState(() => _marks[k] = m),
                    ),
                ]),
              ]),
            ),
        ]);
      default:
        final missing = [
          for (final k in FeynmanCriterion.values)
            if (_marks[k] != FeynmanMark.good) k,
        ];
        final settings = mentorSettingsOf(ref);
        final line = settings.frequency == MentorFrequency.off
            ? null
            : missing.isEmpty
                ? MentorLines.aplicalo.withDetail('Según tu autoevaluación, tu explicación cumple los seis criterios.')
                : _marks[FeynmanCriterion.causal] == FeynmanMark.weak
                    ? MentorLines.mecanismo.withDetail('Marcaste que te faltaron las relaciones causales.')
                    : MentorLines.errorAprender.withDetail(
                        'Marcaste ${missing.length} ${missing.length == 1 ? 'criterio' : 'criterios'} por mejorar.');
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (line != null) ...[MentorNote(line: line, speak: true), const SizedBox(height: 12)],
          if (missing.isNotEmpty) ...[
            Text('Qué reforzar', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final k in missing)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${k.label} (${_marks[k]!.label.toLowerCase()}): ${k.advice}'),
              ),
            const SizedBox(height: 8),
          ],
          _intro(missing.isEmpty
              ? 'Puedes pulir tu explicación o dejarla como está.'
              : 'Reescribe tu explicación corrigiendo lo que marcaste. Puedes volver a mirar la tarjeta.'),
          TextField(
            controller: _rebuilt,
            minLines: 6,
            maxLines: 14,
            maxLength: 3000,
            enabled: !_noteSaved,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Explicación corregida…',
              alignLabelWithHint: true,
            ),
          ),
          if (_hasExplanationField)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _appendToNote,
              onChanged: _noteSaved ? null : (v) => setState(() => _appendToNote = v ?? false),
              title: const Text('Añadirla a la explicación de la nota al terminar'),
              subtitle: const Text('Se añade al final; lo que ya había no se borra.'),
            )
          else
            _intro('Este tipo de nota no tiene campo de explicación, así que no se guarda en la nota.'),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () async {
                      await _saveToNote();
                      if (!context.mounted) return;
                      unawaited(context.pushReplacement(
                        '/estudiar',
                        extra: CustomStudyRequest(cardIds: [item.card.id], title: 'Práctica de una tarjeta'),
                      ));
                    },
              icon: const Icon(Icons.fitness_center_rounded),
              label: const Text('Practicarla ahora sin afectar a FSRS'),
            ),
          ),
        ]);
    }
  }
}
