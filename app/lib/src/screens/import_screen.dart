import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';

/// Importación de CSV: elegir archivo → vista previa y validación →
/// asignar columnas → importar → informe.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key, this.initialDeckId});
  final String? initialDeckId;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  String? _fileName;
  String? _text;
  String? _encodingWarning;
  NoteType _type = BuiltinNoteTypes.basic;
  String? _delimiter;
  bool? _hasHeader;
  CsvPreview? _preview;
  Map<int, String> _mapping = {};
  late String? _deckId = widget.initialDeckId;
  DuplicatePolicy _duplicates = DuplicatePolicy.skip;
  final _extraTags = TextEditingController();
  double? _progress;
  CsvImportReport? _report;

  @override
  void dispose() {
    _extraTags.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await pickFile(extensions: ['csv', 'tsv', 'txt']);
    if (f == null) return;
    final (text, warning) = Csv.decodeBytes(f.bytes);
    setState(() {
      _fileName = f.name;
      _text = text;
      _encodingWarning = warning;
      _delimiter = null;
      _hasHeader = null;
      _report = null;
    });
    _refreshPreview(resetMapping: true);
  }

  void _refreshPreview({bool resetMapping = false}) {
    final text = _text;
    if (text == null) return;
    final importer = CsvImporter(ref.read(databaseProvider));
    final p = importer.preview(text, type: _type, delimiter: _delimiter, hasHeader: _hasHeader);
    setState(() {
      _preview = p;
      _delimiter = p.delimiter;
      _hasHeader = p.hasHeader;
      if (resetMapping) _mapping = Map.of(p.suggestedMapping);
    });
  }

  Future<void> _import() async {
    final text = _text;
    final deckId = _deckId;
    if (text == null || deckId == null) return;
    setState(() => _progress = 0);
    final report = await CsvImporter(ref.read(databaseProvider)).run(
      text,
      CsvImportOptions(
        noteTypeId: _type.id,
        defaultDeckId: deckId,
        mapping: _mapping,
        delimiter: _delimiter,
        hasHeader: _hasHeader ?? true,
        duplicates: _duplicates,
        extraTags: [_extraTags.text],
      ),
      onProgress: (done, total) {
        if (mounted) setState(() => _progress = total == 0 ? 1 : done / total);
      },
    );
    if (mounted) {
      setState(() {
        _report = report;
        _progress = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tree = ref.watch(deckTreeProvider).value;
    final p = _preview;
    final mainField = _type.kind == NoteKind.cloze ? (_type.clozeField ?? 'text') : 'front';
    final canImport = p != null &&
        p.totalRows > 0 &&
        _deckId != null &&
        _mapping.values.contains(mainField) &&
        _progress == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Importar CSV')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(_fileName ?? 'Elige un archivo CSV (UTF-8)'),
                    subtitle: const Text(
                        'Una fila por nota. Columnas típicas: pregunta, respuesta, explicación, fuente, etiquetas, mazo.'),
                    trailing: FilledButton(onPressed: _pick, child: const Text('Elegir')),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.folder_zip_outlined),
                    title: const Text('¿Es un paquete .zip de Repasa?'),
                    subtitle: const Text('Trae tarjetas, preguntas e imágenes, y crea sus mazos solo.'),
                    trailing: TextButton(
                      onPressed: () => context.push('/importar/paquete'),
                      child: const Text('Importar paquete'),
                    ),
                  ),
                ),
                if (_encodingWarning != null) _warning(context, _encodingWarning!),
                if (p != null) ...[
                  const SizedBox(height: 16),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    SizedBox(
                      width: 240,
                      child: LabeledDropdown<String>(
                        label: 'Tipo de nota',
                        value: _type.id,
                        items: [
                          for (final t in BuiltinNoteTypes.all) DropdownMenuItem(value: t.id, child: Text(t.name)),
                        ],
                        onChanged: (v) {
                          _type = BuiltinNoteTypes.byId(v ?? '') ?? BuiltinNoteTypes.basic;
                          _refreshPreview(resetMapping: true);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: LabeledDropdown<String>(
                        label: 'Separador',
                        value: _delimiter,
                        items: const [
                          DropdownMenuItem(value: ',', child: Text('Coma ( , )')),
                          DropdownMenuItem(value: ';', child: Text('Punto y coma ( ; )')),
                          DropdownMenuItem(value: '\t', child: Text('Tabulador')),
                        ],
                        onChanged: (v) {
                          _delimiter = v;
                          _refreshPreview(resetMapping: true);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 300,
                      child: LabeledDropdown<String>(
                        label: 'Mazo de destino',
                        value: tree?.deck(_deckId ?? '') == null ? null : _deckId,
                        items: [
                          for (final n in tree?.flatten() ?? const <DeckNode>[])
                            DropdownMenuItem(value: n.deck.id, child: Text('${'   ' * n.depth}${n.deck.name}')),
                        ],
                        onChanged: (v) => setState(() => _deckId = v),
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: LabeledDropdown<DuplicatePolicy>(
                        label: 'Duplicadas',
                        value: _duplicates,
                        items: [
                          for (final d in DuplicatePolicy.values) DropdownMenuItem(value: d, child: Text(d.label)),
                        ],
                        onChanged: (v) => setState(() => _duplicates = v ?? DuplicatePolicy.skip),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextField(
                        controller: _extraTags,
                        decoration: const InputDecoration(labelText: 'Etiquetas para todas (opcional)'),
                      ),
                    ),
                  ]),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('La primera fila es la cabecera'),
                    value: _hasHeader ?? false,
                    onChanged: (v) {
                      _hasHeader = v;
                      _refreshPreview();
                    },
                  ),
                  if (_tree(tree)) _warning(context, 'Crea primero un mazo de destino.'),
                  for (final w in p.warnings) _warning(context, w),
                  if (!_mapping.values.contains(mainField))
                    _warning(context,
                        'Asigna una columna a "${_type.fieldDef(mainField)?.label}" para poder importar.'),
                  const SizedBox(height: 8),
                  Text('${p.totalRows} filas · vista previa de las primeras ${p.rows.length}',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _previewTable(context, p),
                  const SizedBox(height: 16),
                  if (_progress != null) LinearProgressIndicator(value: _progress),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: canImport ? _import : null,
                    icon: const Icon(Icons.download_done),
                    label: Text('Importar ${p.totalRows} filas'),
                  ),
                ],
                if (_report != null) ...[
                  const SizedBox(height: 16),
                  _reportCard(context, _report!),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  bool _tree(DeckTree? tree) => tree != null && tree.roots.isEmpty;

  Widget _warning(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 18, color: Theme.of(context).colorScheme.tertiary),
          const SizedBox(width: 6),
          Expanded(child: Text(text)),
        ]),
      );

  Widget _previewTable(BuildContext context, CsvPreview p) {
    final targets = <(String, String)>[
      (CsvTarget.ignore, 'Ignorar'),
      for (final f in _type.fields) (f.key, f.label),
      (CsvTarget.tags, 'Etiquetas'),
      (CsvTarget.deck, 'Mazo (ruta A::B)'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: [
          for (var c = 0; c < p.columnCount; c++)
            DataColumn(
              label: SizedBox(
                width: 180,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c < p.headers.length ? p.headers[c] : 'Columna ${c + 1}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  DropdownButton<String>(
                    isDense: true,
                    isExpanded: true,
                    value: _mapping[c] ?? CsvTarget.ignore,
                    items: [
                      for (final t in targets) DropdownMenuItem(value: t.$1, child: Text(t.$2)),
                    ],
                    onChanged: (v) => setState(() {
                      if (v == null || v == CsvTarget.ignore) {
                        _mapping.remove(c);
                      } else {
                        _mapping.removeWhere((_, value) => value == v && v != CsvTarget.tags);
                        _mapping[c] = v;
                      }
                    }),
                  ),
                ]),
              ),
            ),
        ],
        dataRowMaxHeight: 72,
        headingRowHeight: 72,
        rows: [
          for (final r in p.rows)
            DataRow(cells: [
              for (var c = 0; c < p.columnCount; c++)
                DataCell(SizedBox(
                  width: 180,
                  child: Text(c < r.length ? r[c] : '', maxLines: 3, overflow: TextOverflow.ellipsis),
                )),
            ]),
        ],
      ),
    );
  }

  Widget _reportCard(BuildContext context, CsvImportReport r) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Importación terminada', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('Notas nuevas: ${r.created}'),
          Text('Actualizadas: ${r.updated}'),
          Text('Duplicadas omitidas: ${r.skippedDuplicates}'),
          Text('Filas con errores: ${r.failed}'),
          if (r.errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final e in r.errors.take(20))
              Text('• $e', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: () => context.go('/mazos'), child: const Text('Ver mazos')),
        ]),
      ),
    );
  }
}
