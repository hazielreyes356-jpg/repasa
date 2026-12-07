import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import 'eval_common.dart';

/// Qué hacer con un mazo que el archivo nombra y no existe.
enum _DeckChoice { create, existing, none }

/// Importar preguntas desde JSON (formato en docs/formato-importacion.md):
/// vista previa con válidas, inválidas (con motivo), duplicadas y avisos;
/// nada se guarda hasta confirmar.
class QuestionImportScreen extends ConsumerStatefulWidget {
  const QuestionImportScreen({super.key});

  @override
  ConsumerState<QuestionImportScreen> createState() => _QuestionImportScreenState();
}

class _QuestionImportScreenState extends ConsumerState<QuestionImportScreen> {
  final _paste = TextEditingController();
  QuestionImportPreview? _preview;
  String? _error;
  String? _fileName;
  bool _busy = false;
  bool _includeDuplicates = false;
  Map<String, String> _matched = const {};
  final Map<String, _DeckChoice> _choice = {};
  final Map<String, String?> _chosenDeck = {};
  ImportOutcome? _done;

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final f = await pickFile(extensions: const ['json']);
    if (f == null || !mounted) return;
    String text;
    try {
      text = utf8.decode(f.bytes);
    } on FormatException {
      setState(() => _error = 'El archivo no está en UTF-8.');
      return;
    }
    _fileName = f.name;
    await _analyze(text);
  }

  Future<void> _analyze(String text) async {
    setState(() {
      _busy = true;
      _error = null;
      _preview = null;
      _done = null;
    });
    try {
      final ev = ref.read(databaseProvider).evaluation;
      final p = await ev.previewImport(text);
      final matched = await ev.matchDecks(p.deckNames);
      if (!mounted) return;
      setState(() {
        _preview = p;
        _matched = matched;
        _choice.clear();
        _chosenDeck.clear();
        for (final name in p.deckNames) {
          if (!matched.containsKey(name)) _choice[name] = _DeckChoice.create;
        }
      });
    } on QuestionImportException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final p = _preview;
    if (p == null) return;
    for (final e in _choice.entries) {
      if (e.value == _DeckChoice.existing && _chosenDeck[e.key] == null) {
        showMessage(context, 'Elige el mazo para «${e.key}».');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      final deckIds = <String, String?>{..._matched};
      final create = <String>{};
      for (final e in _choice.entries) {
        switch (e.value) {
          case _DeckChoice.create:
            create.add(e.key);
          case _DeckChoice.existing:
            deckIds[e.key] = _chosenDeck[e.key];
          case _DeckChoice.none:
            deckIds[e.key] = null;
        }
      }
      final out = await ref.read(databaseProvider).evaluation.applyImport(
            p,
            deckIds: deckIds,
            createDecks: create,
            includeDuplicates: _includeDuplicates,
          );
      if (!mounted) return;
      setState(() => _done = out);
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo importar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final p = _preview;
    final done = _done;
    final tree = ref.watch(deckTreeProvider).value;
    final importable = p == null ? 0 : p.valid.length + (_includeDuplicates ? p.duplicates.length : 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Importar preguntas')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 32),
        children: [
          ReadingWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                'Archivo JSON con "schema_version": 1 (o la lista simple antigua). El formato está en '
                'docs/formato-importacion.md del repositorio. Primero verás una vista previa: no se guarda nada '
                'hasta que confirmes.',
                style: TextStyle(color: c.muted),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton.icon(
                  onPressed: _busy ? null : () => unawaited(_pickFile()),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('Elegir archivo JSON'),
                ),
              ]),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('O pega el JSON aquí'),
                children: [
                  TextField(
                    controller: _paste,
                    minLines: 4,
                    maxLines: 12,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                    decoration: const InputDecoration(hintText: '{"schema_version": 1, "questions": [ … ]}'),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () {
                              _fileName = null;
                              unawaited(_analyze(_paste.text));
                            },
                      child: const Text('Analizar'),
                    ),
                  ),
                ],
              ),
              if (_busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: GlassPanel(highlighted: true, glow: wrongColor, child: Text(_error!)),
                ),
              if (done != null) ...[
                const SizedBox(height: 16),
                GlassPanel(
                  highlighted: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      'Importadas ${done.questions} preguntas'
                      '${done.cases > 0 ? ', ${done.cases} casos' : ''}'
                      '${done.decksCreated > 0 ? ' y ${done.decksCreated} mazos nuevos' : ''}.',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text('Quedan como «pendiente de revisar» salvo que el archivo diga otra cosa.',
                        style: TextStyle(color: c.muted)),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => context.pushReplacement('/evaluacion/archivo'),
                      child: const Text('Ver el Archivo'),
                    ),
                  ]),
                ),
              ],
              if (p != null && done == null) ...[
                const SizedBox(height: 16),
                Text(
                  '${_fileName ?? 'Texto pegado'}${p.legacyFormat ? ' (lista simple antigua)' : ''}: '
                  '${p.total} preguntas en el archivo.',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _Count(label: 'Válidas', value: p.valid.length, color: correctColor),
                  _Count(label: 'Inválidas', value: p.invalid.length, color: wrongColor),
                  _Count(label: 'Duplicadas', value: p.duplicates.length, color: c.gold),
                  _Count(label: 'Casos', value: p.cases.length, color: c.muted),
                ]),
                if (p.warnings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Avisos', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
                  for (final w in p.warnings) Text('• $w'),
                ],
                if (_choice.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Mazos que no existen', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (final name in _choice.keys)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassPanel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text('«$name»', style: const TextStyle(fontWeight: FontWeight.w700)),
                          RadioGroup<_DeckChoice>(
                            groupValue: _choice[name],
                            onChanged: (v) {
                              if (v != null) setState(() => _choice[name] = v);
                            },
                            child: Column(children: [
                              RadioListTile<_DeckChoice>(
                                contentPadding: EdgeInsets.zero,
                                value: _DeckChoice.create,
                                title: const Text('Crearlo'),
                              ),
                              RadioListTile<_DeckChoice>(
                                contentPadding: EdgeInsets.zero,
                                value: _DeckChoice.existing,
                                title: const Text('Usar otro mazo'),
                              ),
                              RadioListTile<_DeckChoice>(
                                contentPadding: EdgeInsets.zero,
                                value: _DeckChoice.none,
                                title: const Text('Importar sin mazo'),
                              ),
                            ]),
                          ),
                          if (_choice[name] == _DeckChoice.existing)
                            LabeledDropdown<String?>(
                              label: 'Mazo',
                              value: _chosenDeck[name],
                              items: [
                                const DropdownMenuItem<String?>(value: null, child: Text('Elige un mazo')),
                                if (tree != null)
                                  for (final n in tree.flatten())
                                    DropdownMenuItem<String?>(value: n.deck.id, child: Text(tree.fullName(n.deck.id))),
                              ],
                              onChanged: (v) => setState(() => _chosenDeck[name] = v),
                            ),
                        ]),
                      ),
                    ),
                ],
                if (p.duplicates.isNotEmpty)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Importar también las duplicadas'),
                    subtitle: const Text('Se crearán como preguntas nuevas aunque ya existan'),
                    value: _includeDuplicates,
                    onChanged: (v) => setState(() => _includeDuplicates = v),
                  ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _busy || importable == 0 ? null : () => unawaited(_import()),
                  icon: const Icon(Icons.download_done_rounded),
                  label: Text('Importar $importable ${importable == 1 ? 'pregunta' : 'preguntas'}'),
                ),
                const SizedBox(height: 18),
                if (p.invalid.isNotEmpty) ...[
                  Text('Inválidas (no se importan)', style: TextStyle(color: wrongColor, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (final i in p.invalid)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${i.label}: ${i.reasons.join(' ')}'),
                    ),
                  const SizedBox(height: 12),
                ],
                if (p.duplicates.isNotEmpty) ...[
                  Text('Duplicadas', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (final d in p.duplicates)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${d.label}: ${d.duplicateOf}'),
                    ),
                  const SizedBox(height: 12),
                ],
                if (p.valid.isNotEmpty) ...[
                  Text('Válidas', style: TextStyle(color: correctColor, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (final v in p.valid.take(200))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '${v.label}: ${Markup.toPlainText(v.question.stem).replaceAll('\n', ' ')}'
                        '${v.warnings.isEmpty ? '' : '  ⚠ ${v.warnings.join(' ')}'}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (p.valid.length > 200) Text('… y ${p.valid.length - 200} más.', style: TextStyle(color: c.muted)),
                ],
              ],
            ]),
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$value', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 12)),
        ]),
      );
}
