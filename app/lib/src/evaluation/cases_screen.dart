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
import 'eval_common.dart';
import 'eval_providers.dart';

/// Casos clínicos del banco (los del Tribunal Clínico). Los escribes tú;
/// Repasa no genera contenido clínico.
class QuestionCasesScreen extends ConsumerWidget {
  const QuestionCasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final counts = ref.watch(caseQuestionCountsProvider).value ?? const <String, int>{};
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    return Scaffold(
      appBar: AppBar(title: const Text('Casos clínicos')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'cases-fab',
        onPressed: () => context.push('/evaluacion/caso/nuevo'),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo caso'),
      ),
      body: AsyncView(
        value: ref.watch(questionCasesProvider),
        builder: (cases) => cases.isEmpty
            ? const EmptyState(
                icon: Icons.folder_shared_outlined,
                title: 'Sin casos todavía',
                message: 'Un caso agrupa varias preguntas sobre el mismo paciente ficticio. '
                    'Créalo aquí o impórtalo en un archivo JSON junto con sus preguntas.',
              )
            : ListView(
                padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
                children: [
                  ReadingWidth(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final x in cases)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: GlassPanel(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading: Icon(
                                x.isOfficial ? Icons.verified_rounded : Icons.folder_shared_rounded,
                                color: c.gold,
                              ),
                              title: Text(x.title),
                              subtitle: Text(
                                [
                                  if (x.isOfficial) 'Caso del Distrito',
                                  if (x.specialty.isNotEmpty) x.specialty,
                                  if (x.topic.isNotEmpty) x.topic,
                                  '${counts[x.id] ?? 0} preguntas',
                                  if (x.progressive) '${x.stages.length + 1} etapas',
                                ].join(' · '),
                              ),
                              onTap: () => context.push('/evaluacion/caso/${x.id}'),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Editor de un caso clínico.
class CaseEditorScreen extends ConsumerStatefulWidget {
  const CaseEditorScreen({super.key, this.caseId});

  final String? caseId;

  @override
  ConsumerState<CaseEditorScreen> createState() => _CaseEditorScreenState();
}

class _CaseEditorScreenState extends ConsumerState<CaseEditorScreen> {
  static const _fields = [
    ('title', 'Título'),
    ('specialty', 'Especialidad'),
    ('topic', 'Tema'),
    ('description', 'Presentación'),
    ('history', 'Antecedentes'),
    ('physical_exam', 'Exploración física'),
    ('vital_signs', 'Signos vitales'),
    ('labs', 'Laboratorio y gabinete'),
    ('images', 'Imágenes'),
  ];

  final Map<String, TextEditingController> _c = {
    for (final (k, _) in _fields) k: TextEditingController(),
  };

  /// Etapas del caso progresivo (información que se revela después).
  final List<_StageFields> _stages = [];
  QuestionCase? _original;
  bool _loaded = false;
  bool _saving = false;
  bool _busyImage = false;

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
    for (final s in _stages) {
      s.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.caseId;
    if (id != null) {
      final x = await ref.read(databaseProvider).evaluation.caseById(id);
      if (!mounted) return;
      if (x != null) {
        _original = x;
        _c['title']!.text = x.title;
        _c['specialty']!.text = x.specialty;
        _c['topic']!.text = x.topic;
        _c['description']!.text = x.description;
        _c['history']!.text = x.history;
        _c['physical_exam']!.text = x.physicalExam;
        _c['vital_signs']!.text = x.vitalSigns;
        _c['labs']!.text = x.labs;
        _c['images']!.text = x.images;
        _stages.addAll([for (final s in x.stages) _StageFields(s)]);
      }
    }
    setState(() => _loaded = true);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final input = QuestionCase(
        id: _original?.id ?? '',
        title: _c['title']!.text,
        specialty: _c['specialty']!.text,
        topic: _c['topic']!.text,
        description: _c['description']!.text.trim(),
        history: _c['history']!.text.trim(),
        physicalExam: _c['physical_exam']!.text.trim(),
        vitalSigns: _c['vital_signs']!.text.trim(),
        labs: _c['labs']!.text.trim(),
        images: _c['images']!.text.trim(),
        stages: [
          for (final s in _stages)
            if (!s.isBlank) s.value,
        ],
      );
      final saved = await ref.read(databaseProvider).evaluation.saveCase(input);
      if (!mounted) return;
      setState(() => _original = saved);
      showMessage(context, 'Caso guardado');
    } on QuestionValidationException catch (e) {
      if (mounted) showMessage(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final x = _original;
    if (x == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Borrar caso',
      message: 'Se borrará «${x.title}». Sus preguntas siguen en el Archivo, sin caso. '
          'Los exámenes ya hechos conservan su copia.',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(databaseProvider).evaluation.deleteCase(x.id);
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/evaluacion/casos');
    }
  }

  /// Copia de un caso oficial: solo se lee.
  bool get _readOnly => _original?.isOfficial ?? false;

  Future<void> _addImage(TextEditingController c, {int? replaceIndex}) async {
    final file = await pickFile(image: true);
    if (file == null || !mounted) return;
    setState(() => _busyImage = true);
    try {
      final rec = await ImageIntake(ref.read(databaseProvider)).add(file.bytes, fileName: file.name, hd: false);
      c.text = replaceIndex != null
          ? Markup.replaceImageAt(c.text, replaceIndex, mediaId: rec.id)
          : Markup.appendImage(c.text, Markup.imageRef(rec.id));
    } on MediaValidationException catch (e) {
      if (mounted) showMessage(context, e.message);
    } on Object {
      if (mounted) showMessage(context, 'No se pudo agregar la imagen.');
    } finally {
      if (mounted) setState(() => _busyImage = false);
    }
  }

  Future<void> _imageAction(TextEditingController c, int index, FieldImageAction action) async {
    final images = Markup.images(c.text);
    if (index < 0 || index >= images.length) return;
    if (_readOnly && action != FieldImageAction.view) return;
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
        await _addImage(c, replaceIndex: index);
      case FieldImageAction.delete:
        c.text = Markup.removeImageAt(c.text, index);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    if (!_loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final x = _original;
    final ro = _readOnly;
    return Scaffold(
      appBar: AppBar(
        title: Text(x == null ? 'Nuevo caso' : (ro ? 'Caso del Distrito' : 'Editar caso')),
        actions: [
          if (x != null && !ro)
            IconButton(tooltip: 'Borrar', icon: const Icon(Icons.delete_outline), onPressed: () => unawaited(_delete())),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 32),
        children: [
          ReadingWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (ro)
                GlassPanel(
                  highlighted: true,
                  child: Row(children: [
                    Icon(Icons.verified_rounded, color: c.gold),
                    const SizedBox(width: 10),
                    const Expanded(child: Text(EvaluationRepository.officialReadOnly)),
                  ]),
                )
              else
                Text('Usa datos ficticios. Las secciones vacías no se muestran.',
                    style: TextStyle(color: c.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              for (final (key, label) in _fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextField(
                      controller: _c[key],
                      readOnly: ro,
                      minLines: key == 'title' || key == 'specialty' || key == 'topic' ? 1 : 2,
                      maxLines: key == 'title' || key == 'specialty' || key == 'topic' ? 1 : null,
                      decoration: InputDecoration(
                        labelText: label,
                        alignLabelWithHint: true,
                        suffixIcon: ro || key == 'title' || key == 'specialty' || key == 'topic'
                            ? null
                            : IconButton(
                                tooltip: 'Agregar imagen',
                                icon: const Icon(Icons.add_photo_alternate_outlined),
                                onPressed: _busyImage ? null : () => unawaited(_addImage(_c[key]!)),
                              ),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: _c[key]!,
                      builder: (context, _) => FieldImageStrip(
                        text: _c[key]!.text,
                        onAction: (i, a) => unawaited(_imageAction(_c[key]!, i, a)),
                      ),
                    ),
                  ]),
                ),
              ..._stagesSection(context, ro),
              if (x != null && !ro)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push('/evaluacion/pregunta/nueva?caso=${x.id}'),
                    icon: const Icon(Icons.add),
                    label: const Text('Nueva pregunta de este caso'),
                  ),
                ),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: ro
          ? null
          : SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(pad, 8, pad, 12),
                child: ReadingWidth(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : () => unawaited(_save()),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Guardar caso'),
                  ),
                ),
              ),
            ),
    );
  }

  /// Etapas: información que el examen revela después, en orden.
  List<Widget> _stagesSection(BuildContext context, bool ro) {
    final c = DistrictColors.of(context);
    if (ro && _stages.isEmpty) return const [];
    void move(int i, int to) => setState(() {
          final s = _stages.removeAt(i);
          _stages.insert(to, s);
        });
    return [
      const SizedBox(height: 4),
      Text('Etapas del caso', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      if (!ro)
        Text(
          'Opcional. Información que llega después (estudios, evolución…). En el examen se muestra al '
          'pulsar «Continuar el caso»; en cada pregunta eliges en qué etapa va.',
          style: TextStyle(color: c.muted, fontSize: 12.5),
        ),
      const SizedBox(height: 8),
      for (var i = 0; i < _stages.length; i++)
        Padding(
          key: ObjectKey(_stages[i]),
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassPanel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text('Etapa ${i + 2}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (!ro) ...[
                  IconButton(
                    tooltip: 'Subir',
                    onPressed: i == 0 ? null : () => move(i, i - 1),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Bajar',
                    onPressed: i == _stages.length - 1 ? null : () => move(i, i + 1),
                    icon: const Icon(Icons.arrow_downward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Quitar etapa',
                    onPressed: () {
                      final removed = _stages.removeAt(i);
                      setState(() {});
                      // Se libera cuando el campo ya salió de la pantalla.
                      WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ]),
              TextField(
                controller: _stages[i].title,
                readOnly: ro,
                decoration: const InputDecoration(labelText: 'Título de la etapa (opcional)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _stages[i].content,
                readOnly: ro,
                minLines: 2,
                maxLines: null,
                decoration: InputDecoration(
                  labelText: 'Información de la etapa',
                  alignLabelWithHint: true,
                  suffixIcon: ro
                      ? null
                      : IconButton(
                          tooltip: 'Agregar imagen',
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          onPressed: _busyImage ? null : () => unawaited(_addImage(_stages[i].content)),
                        ),
                ),
              ),
              ListenableBuilder(
                listenable: _stages[i].content,
                builder: (context, _) => FieldImageStrip(
                  text: _stages[i].content.text,
                  onAction: (k, a) => unawaited(_imageAction(_stages[i].content, k, a)),
                ),
              ),
            ]),
          ),
        ),
      if (!ro && _stages.length < QuestionCase.maxStages)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _stages.add(_StageFields(const CaseStage()))),
            icon: const Icon(Icons.add),
            label: const Text('Agregar etapa'),
          ),
        ),
      const SizedBox(height: 8),
    ];
  }
}

/// Campos de una etapa en el editor.
class _StageFields {
  _StageFields(CaseStage s)
      : title = TextEditingController(text: s.title),
        content = TextEditingController(text: s.content);

  final TextEditingController title;
  final TextEditingController content;

  bool get isBlank => title.text.trim().isEmpty && content.text.trim().isEmpty;

  CaseStage get value => CaseStage(title: title.text.trim(), content: content.text.trim());

  void dispose() {
    title.dispose();
    content.dispose();
  }
}
