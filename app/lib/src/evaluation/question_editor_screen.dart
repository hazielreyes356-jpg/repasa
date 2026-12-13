import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../media/image_intake.dart';
import '../screens/editor_images.dart';
import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'eval_common.dart';
import 'eval_providers.dart';

/// Editor de una pregunta del banco. Editar no cambia el historial: los
/// exámenes ya hechos conservan la copia que se presentó.
class QuestionEditorScreen extends ConsumerStatefulWidget {
  const QuestionEditorScreen({super.key, this.questionId, this.initialCaseId});

  final String? questionId;
  final String? initialCaseId;

  @override
  ConsumerState<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _RefFields {
  _RefFields([QuestionReference r = const QuestionReference()])
      : text = TextEditingController(text: r.text),
        doi = TextEditingController(text: r.doi),
        pmid = TextEditingController(text: r.pmid),
        url = TextEditingController(text: r.url),
        year = TextEditingController(text: r.year?.toString() ?? '');

  final TextEditingController text;
  final TextEditingController doi;
  final TextEditingController pmid;
  final TextEditingController url;
  final TextEditingController year;

  QuestionReference get value => QuestionReference(
        text: text.text.trim(),
        doi: doi.text.trim(),
        pmid: pmid.text.trim(),
        url: url.text.trim(),
        year: int.tryParse(year.text.trim()),
      );

  void dispose() {
    text.dispose();
    doi.dispose();
    pmid.dispose();
    url.dispose();
    year.dispose();
  }
}

class _QuestionEditorScreenState extends ConsumerState<QuestionEditorScreen> {
  BankQuestion? _original;
  bool _loaded = false;
  String? _loadError;
  bool _dirty = false;
  bool _saving = false;
  String? _imageStatus;

  final Map<String, TextEditingController> _c = {};
  final List<_RefFields> _refs = [];
  List<String> _keys = ['A', 'B', 'C', 'D'];
  String _answer = 'A';
  String? _caseId;

  /// Etapa del caso progresivo (0 = presentación).
  int _stage = 0;
  String? _deckId;
  QuestionDifficulty? _difficulty;
  CognitiveLevel? _level;
  QuestionReviewStatus _status = QuestionReviewStatus.pending;
  List<String> _problems = const [];

  TextEditingController _ctl(String key) => _c.putIfAbsent(key, () {
        final c = TextEditingController();
        c.addListener(_markDirty);
        return c;
      });

  void _markDirty() {
    if (!_dirty && _loaded && mounted) setState(() => _dirty = true);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final r in _refs) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.questionId;
    BankQuestion? q;
    if (id != null) {
      q = await ref.read(databaseProvider).evaluation.question(id);
      if (!mounted) return;
      if (q == null) {
        setState(() => _loadError = 'Esta pregunta ya no está en el Archivo.');
        return;
      }
    }
    _original = q;
    _caseId = q?.caseId ?? widget.initialCaseId;
    _stage = q?.caseStage ?? 0;
    _deckId = q?.deckId;
    if (q != null) {
      _keys = [for (final o in q.options) o.key];
      _answer = q.answer;
      _ctl('stem').text = q.stem;
      for (final o in q.options) {
        _ctl('opt_${o.key}').text = o.text;
      }
      for (final e in q.distractorExplanations.entries) {
        _ctl('dist_${e.key}').text = e.value;
      }
      _ctl('explanation').text = q.explanation;
      _ctl('justification').text = q.justification;
      _ctl('pearl').text = q.clinicalPearl;
      _ctl('specialty').text = q.specialty;
      _ctl('subject').text = q.subject;
      _ctl('topic').text = q.topic;
      _ctl('subtopic').text = q.subtopic;
      _ctl('tags').text = q.tags.join(' ');
      _difficulty = q.difficulty;
      _level = q.cognitiveLevel;
      _status = q.reviewStatus;
      _refs.addAll([for (final r in q.references) _RefFields(r)]);
    }
    setState(() => _loaded = true);
  }

  BankQuestion _build() {
    final base = _original ?? const BankQuestion(id: '', stem: '', options: [], answer: 'A');
    return base.copyWith(
      stem: _ctl('stem').text,
      options: [for (final k in _keys) QuestionOption(k, _ctl('opt_$k').text)],
      answer: _answer,
      caseId: () => _caseId,
      caseStage: _caseId == null ? 0 : _stage,
      deckId: () => _deckId,
      explanation: _ctl('explanation').text,
      justification: _ctl('justification').text.trim(),
      distractorExplanations: {
        for (final k in _keys)
          if (k != _answer && _ctl('dist_$k').text.trim().isNotEmpty) k: _ctl('dist_$k').text.trim(),
      },
      clinicalPearl: _ctl('pearl').text.trim(),
      references: [for (final r in _refs) if (!r.value.isEmpty) r.value],
      specialty: _ctl('specialty').text,
      subject: _ctl('subject').text,
      topic: _ctl('topic').text,
      subtopic: _ctl('subtopic').text,
      tags: NotesRepository.normalizeTags([_ctl('tags').text]),
      difficulty: () => _difficulty,
      cognitiveLevel: () => _level,
      reviewStatus: _status,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final q = _build();
    final problems = q.validate();
    if (problems.isNotEmpty) {
      setState(() => _problems = problems);
      showMessage(context, problems.first);
      return;
    }
    setState(() {
      _saving = true;
      _problems = const [];
    });
    try {
      final saved = await ref.read(databaseProvider).evaluation.saveQuestion(q);
      if (!mounted) return;
      setState(() {
        _original = saved;
        _dirty = false;
      });
      showMessage(context, 'Pregunta guardada');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/evaluacion/archivo');
      }
    } on QuestionValidationException catch (e) {
      if (mounted) setState(() => _problems = e.problems);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final q = _original;
    if (q == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Borrar pregunta',
      message: 'Se borrará del Archivo. Los exámenes ya hechos conservan su copia en el historial.',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(databaseProvider).evaluation.deleteQuestions([q.id]);
    if (!mounted) return;
    _dirty = false;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/evaluacion/archivo');
    }
  }

  Future<void> _addImage(String field, {int? replaceIndex}) async {
    final file = await pickFile(image: true);
    if (file == null || !mounted) return;
    setState(() => _imageStatus = 'Procesando imagen…');
    try {
      final rec = await ImageIntake(ref.read(databaseProvider)).add(file.bytes, fileName: file.name, hd: false);
      final c = _ctl(field);
      c.text = replaceIndex != null
          ? Markup.replaceImageAt(c.text, replaceIndex, mediaId: rec.id)
          : Markup.appendImage(c.text, Markup.imageRef(rec.id));
    } on MediaValidationException catch (e) {
      if (mounted) showMessage(context, e.message);
    } on Object {
      if (mounted) showMessage(context, 'No se pudo agregar la imagen.');
    } finally {
      if (mounted) setState(() => _imageStatus = null);
    }
  }

  Future<void> _imageAction(String field, int index, FieldImageAction action) async {
    final c = _ctl(field);
    final images = Markup.images(c.text);
    if (index < 0 || index >= images.length) return;
    switch (action) {
      case FieldImageAction.view:
        viewFieldImages(context, c.text, index);
      case FieldImageAction.left:
        c.text = Markup.swapImages(c.text, index, index - 1);
      case FieldImageAction.right:
        c.text = Markup.swapImages(c.text, index, index + 1);
      case FieldImageAction.text:
        final res = await editImageTexts(context, alt: images[index].alt, caption: images[index].caption);
        if (res == null || !mounted) return;
        c.text = Markup.replaceImageAt(c.text, index, alt: res.alt, caption: res.caption);
      case FieldImageAction.replace:
        await _addImage(field, replaceIndex: index);
      case FieldImageAction.delete:
        c.text = Markup.removeImageAt(c.text, index);
    }
    if (mounted) setState(() {});
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    return confirmDialog(
      context,
      title: 'Descartar cambios',
      message: 'Tienes cambios sin guardar en esta pregunta.',
      confirmLabel: 'Descartar',
      destructive: true,
    );
  }

  void _preview() {
    final snap = QuestionSnapshot.of(_build());
    unawaited(showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vista previa'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              MarkupView(snap.stem, style: const TextStyle(fontSize: 16.5)),
              const SizedBox(height: 12),
              for (final o in snap.options)
                OptionTile(
                  letter: o.key,
                  text: o.text,
                  mark: o.key == snap.answer ? OptionMark.missedCorrect : OptionMark.none,
                ),
              ExplanationPanel(snapshot: snap),
            ]),
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    ));
  }

  Widget _field(String key, String label, {int minLines = 1, bool images = false, String? hint}) {
    final c = _ctl(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: c,
          minLines: minLines,
          maxLines: minLines > 1 ? null : 1,
          keyboardType: minLines > 1 ? TextInputType.multiline : TextInputType.text,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            alignLabelWithHint: minLines > 1,
            suffixIcon: images
                ? IconButton(
                    tooltip: 'Agregar imagen',
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    onPressed: _imageStatus != null ? null : () => unawaited(_addImage(key)),
                  )
                : null,
          ),
        ),
        if (images)
          ListenableBuilder(
            listenable: c,
            builder: (context, _) => FieldImageStrip(
              text: c.text,
              onAction: (i, a) => unawaited(_imageAction(key, i, a)),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pregunta')),
        body: EmptyState(icon: Icons.help_outline, title: 'No encontrada', message: _loadError),
      );
    }
    if (!_loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final cases = ref.watch(questionCasesProvider).value ?? const <QuestionCase>[];
    final tree = ref.watch(deckTreeProvider).value;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final editing = _original != null;
    // Copia de un caso oficial: solo se lee.
    final official = _original?.isOfficial ?? false;
    QuestionCase? selectedCase;
    for (final x in cases) {
      if (x.id == _caseId) selectedCase = x;
    }
    final stageCount = selectedCase?.stages.length ?? 0;

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Text(t, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
        );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && mounted) {
          setState(() => _dirty = false);
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(official ? 'Pregunta del Distrito' : (editing ? 'Editar pregunta' : 'Nueva pregunta')),
          actions: [
            IconButton(tooltip: 'Vista previa', icon: const Icon(Icons.visibility_outlined), onPressed: _preview),
            if (editing && !official)
              IconButton(
                tooltip: 'Borrar',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => unawaited(_delete()),
              ),
          ],
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(pad, 12, pad, 32),
          children: [
            if (official)
              ReadingWidth(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassPanel(
                    highlighted: true,
                    child: Row(children: [
                      Icon(Icons.verified_rounded, color: c.gold),
                      const SizedBox(width: 10),
                      const Expanded(child: Text(EvaluationRepository.officialReadOnly)),
                    ]),
                  ),
                ),
              ),
            IgnorePointer(
              ignoring: official,
              child: ReadingWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (editing)
                  Text(
                    '${_original!.origin.label} · revisión ${_original!.revision}. '
                    'Los exámenes ya hechos conservan la versión que se presentó.',
                    style: TextStyle(color: c.muted, fontSize: 12.5),
                  ),
                if (_problems.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: GlassPanel(
                      highlighted: true,
                      glow: wrongColor,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final p in _problems) Text('• $p'),
                      ]),
                    ),
                  ),
                if (_imageStatus != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 8),
                      Text(_imageStatus!),
                    ]),
                  ),
                title('Pregunta'),
                LabeledDropdown<String?>(
                  label: 'Caso clínico',
                  value: cases.any((x) => x.id == _caseId) ? _caseId : null,
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Sin caso')),
                    for (final x in cases)
                      if (!x.isOfficial || x.id == _caseId)
                        DropdownMenuItem<String?>(value: x.id, child: Text(x.title)),
                  ],
                  onChanged: (v) => setState(() {
                    _caseId = v;
                    _stage = 0;
                    _dirty = true;
                  }),
                ),
                if (selectedCase != null && stageCount > 0) ...[
                  const SizedBox(height: 12),
                  LabeledDropdown<int>(
                    label: 'Etapa del caso',
                    value: _stage > stageCount ? stageCount : _stage,
                    items: [
                      for (var st = 0; st <= stageCount; st++)
                        DropdownMenuItem<int>(value: st, child: Text(selectedCase.stageLabel(st))),
                    ],
                    onChanged: (v) => setState(() {
                      _stage = v ?? 0;
                      _dirty = true;
                    }),
                  ),
                ],
                const SizedBox(height: 12),
                _field('stem', 'Enunciado', minLines: 3, images: true),
                title('Opciones (marca la correcta)'),
                for (final k in _keys)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: IconButton(
                        tooltip: k == _answer ? 'Respuesta correcta' : 'Marcar como correcta',
                        icon: Icon(
                          k == _answer ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          color: k == _answer ? correctColor : c.muted,
                        ),
                        onPressed: () => setState(() {
                          _answer = k;
                          _dirty = true;
                        }),
                      ),
                    ),
                    Expanded(child: _field('opt_$k', 'Opción $k', minLines: 1, images: true)),
                  ]),
                Wrap(spacing: 8, children: [
                  if (_keys.length < 5)
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _keys = [..._keys, optionKeys[_keys.length]];
                        _dirty = true;
                      }),
                      icon: const Icon(Icons.add),
                      label: Text('Añadir opción ${optionKeys[_keys.length]}'),
                    ),
                  if (_keys.length > 4)
                    TextButton.icon(
                      onPressed: () => setState(() {
                        final removed = _keys.last;
                        _keys = _keys.sublist(0, _keys.length - 1);
                        if (_answer == removed) _answer = _keys.first;
                        _dirty = true;
                      }),
                      icon: const Icon(Icons.remove),
                      label: Text('Quitar opción ${_keys.last}'),
                    ),
                ]),
                title('Explicación'),
                _field('explanation', 'Explicación de la respuesta', minLines: 3, images: true),
                _field('justification', 'Justificación (opcional)', minLines: 2),
                for (final k in _keys)
                  if (k != _answer) _field('dist_$k', 'Por qué la $k es incorrecta (opcional)', minLines: 1),
                _field('pearl', 'Perla clínica (opcional)', minLines: 2),
                title('Referencias'),
                Text(
                  'Escribe tus fuentes (formato Vancouver, DOI, PMID o enlace). Repasa no las inventa ni las verifica.',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _refs.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassPanel(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: Text('Referencia ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          IconButton(
                            tooltip: 'Quitar referencia',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              _refs.removeAt(i).dispose();
                              _dirty = true;
                            }),
                          ),
                        ]),
                        TextField(
                          controller: _refs[i].text,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(labelText: 'Referencia (Vancouver)'),
                          onChanged: (_) => _markDirty(),
                        ),
                        Wrap(spacing: 10, children: [
                          SizedBox(
                            width: 200,
                            child: TextField(
                              controller: _refs[i].doi,
                              decoration: const InputDecoration(labelText: 'DOI'),
                              onChanged: (_) => _markDirty(),
                            ),
                          ),
                          SizedBox(
                            width: 130,
                            child: TextField(
                              controller: _refs[i].pmid,
                              decoration: const InputDecoration(labelText: 'PMID'),
                              onChanged: (_) => _markDirty(),
                            ),
                          ),
                          SizedBox(
                            width: 90,
                            child: TextField(
                              controller: _refs[i].year,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Año'),
                              onChanged: (_) => _markDirty(),
                            ),
                          ),
                        ]),
                        TextField(
                          controller: _refs[i].url,
                          decoration: const InputDecoration(labelText: 'Enlace'),
                          onChanged: (_) => _markDirty(),
                        ),
                      ]),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _refs.add(_RefFields());
                      _dirty = true;
                    }),
                    icon: const Icon(Icons.add),
                    label: const Text('Añadir referencia'),
                  ),
                ),
                title('Clasificación'),
                Wrap(spacing: 10, children: [
                  SizedBox(width: 340, child: _field('specialty', 'Especialidad')),
                  SizedBox(width: 340, child: _field('subject', 'Materia')),
                  SizedBox(width: 340, child: _field('topic', 'Tema')),
                  SizedBox(width: 340, child: _field('subtopic', 'Subtema')),
                ]),
                _field('tags', 'Etiquetas (separadas por espacios)'),
                LabeledDropdown<String?>(
                  label: 'Mazo (opcional)',
                  value: tree?.deck(_deckId ?? '') != null ? _deckId : null,
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Sin mazo')),
                    if (tree != null)
                      for (final n in tree.flatten())
                        DropdownMenuItem<String?>(value: n.deck.id, child: Text(tree.fullName(n.deck.id))),
                  ],
                  onChanged: (v) => setState(() {
                    _deckId = v;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: LabeledDropdown<QuestionDifficulty?>(
                      label: 'Dificultad',
                      value: _difficulty,
                      items: [
                        const DropdownMenuItem<QuestionDifficulty?>(value: null, child: Text('Sin indicar')),
                        for (final d in QuestionDifficulty.values)
                          DropdownMenuItem<QuestionDifficulty?>(value: d, child: Text(d.label)),
                      ],
                      onChanged: (v) => setState(() {
                        _difficulty = v;
                        _dirty = true;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LabeledDropdown<CognitiveLevel?>(
                      label: 'Nivel cognitivo',
                      value: _level,
                      items: [
                        const DropdownMenuItem<CognitiveLevel?>(value: null, child: Text('Sin indicar')),
                        for (final l in CognitiveLevel.values)
                          DropdownMenuItem<CognitiveLevel?>(value: l, child: Text(l.label)),
                      ],
                      onChanged: (v) => setState(() {
                        _level = v;
                        _dirty = true;
                      }),
                    ),
                  ),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Revisada'),
                  subtitle: const Text('Márcala cuando hayas comprobado la pregunta y sus fuentes'),
                  value: _status == QuestionReviewStatus.reviewed,
                  onChanged: (v) => setState(() {
                    _status = v ? QuestionReviewStatus.reviewed : QuestionReviewStatus.pending;
                    _dirty = true;
                  }),
                ),
              ]),
            ),
            ),
          ],
        ),
        bottomNavigationBar: official
            ? null
            : SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(pad, 8, pad, 12),
            child: ReadingWidth(
              child: FilledButton.icon(
                onPressed: _saving ? null : () => unawaited(_save()),
                icon: const Icon(Icons.save_outlined),
                label: const Text('Guardar'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
