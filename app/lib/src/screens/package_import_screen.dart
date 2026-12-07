import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import 'deck_actions.dart' show safeFileName;

/// Exporta un paquete .zip (Fase 5): los mazos [deckIds] con sus submazos,
/// o todo el contenido. Nunca incluye el progreso.
Future<void> exportContentPackage(
  BuildContext context,
  WidgetRef ref, {
  Set<String>? deckIds,
  required String title,
}) async {
  final db = ref.read(databaseProvider);
  final out = await ContentPackageExporter(db).export(deckIds: deckIds, title: title);
  final saved = await saveBytes('${safeFileName(title)}.zip', out.bytes, mime: 'application/zip');
  if (!context.mounted || !saved) return;
  final parts = [
    '${out.notes} ${out.notes == 1 ? 'tarjeta' : 'tarjetas'}',
    if (out.questions > 0) '${out.questions} ${out.questions == 1 ? 'pregunta' : 'preguntas'}',
    if (out.media > 0) '${out.media} ${out.media == 1 ? 'imagen' : 'imágenes'}',
  ];
  final missing = out.missingMedia == 0
      ? ''
      : '. ${out.missingMedia} ${out.missingMedia == 1 ? 'imagen no se incluyó porque aún no se descarga' : 'imágenes no se incluyeron porque aún no se descargan'} '
          'en este dispositivo';
  showMessage(context, 'Paquete exportado: ${parts.join(', ')}$missing.');
}

/// Importar un paquete .zip de Repasa con vista previa (Fase 5).
class PackageImportScreen extends ConsumerStatefulWidget {
  const PackageImportScreen({super.key, this.initialBytes});

  /// Solo para pruebas: un paquete ya elegido.
  final Uint8List? initialBytes;

  @override
  ConsumerState<PackageImportScreen> createState() => _PackageImportScreenState();
}

class _PackageImportScreenState extends ConsumerState<PackageImportScreen> {
  String? _fileName;
  ContentPackage? _package;
  PackagePreview? _preview;
  PackageImportReport? _report;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final bytes = widget.initialBytes;
    if (bytes != null) unawaited(_load('paquete.zip', bytes));
  }

  Future<void> _pick() async {
    final f = await pickFile(extensions: ['zip']);
    if (f == null) return;
    await _load(f.name, f.bytes);
  }

  Future<void> _load(String name, Uint8List bytes) async {
    setState(() {
      _busy = true;
      _fileName = name;
      _package = null;
      _preview = null;
      _report = null;
      _error = null;
    });
    try {
      final pkg = ContentPackageReader.read(bytes);
      final preview = await ContentPackageImporter(ref.read(databaseProvider)).preview(pkg);
      if (!mounted) return;
      setState(() {
        _package = pkg;
        _preview = preview;
      });
    } on ContentPackageException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      if (mounted) setState(() => _error = 'No se pudo abrir el paquete: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final pkg = _package;
    if (pkg == null) return;
    setState(() => _busy = true);
    try {
      final report = await ContentPackageImporter(ref.read(databaseProvider)).run(pkg);
      if (mounted) setState(() => _report = report);
    } on Object catch (e) {
      if (mounted) setState(() => _error = 'La importación se detuvo: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    final r = _report;
    return Scaffold(
      appBar: AppBar(title: const Text('Importar paquete')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.folder_zip_outlined),
                    title: Text(_fileName ?? 'Elige un paquete .zip de Repasa'),
                    subtitle: const Text(
                        'Trae tarjetas, preguntas e imágenes. Nunca trae el progreso de nadie: '
                        'las tarjetas llegan como nuevas.'),
                    trailing: FilledButton(
                      onPressed: _busy ? null : () => unawaited(_pick()),
                      child: const Text('Elegir'),
                    ),
                  ),
                ),
                if (_busy) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_error case final String e) ...[
                  const SizedBox(height: 16),
                  _Notice(icon: Icons.error_outline, text: e, error: true),
                ],
                if (r != null) ...[
                  const SizedBox(height: 16),
                  _ReportCard(report: r),
                ] else if (p != null) ...[
                  const SizedBox(height: 16),
                  _PreviewCard(preview: p),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy || p.isEmpty ? null : () => unawaited(_import()),
                    icon: const Icon(Icons.download_done),
                    label: Text(p.isEmpty ? 'No hay nada nuevo que importar' : 'Importar'),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.error = false});

  final IconData icon;
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: error ? scheme.errorContainer : null,
      child: ListTile(
        leading: Icon(icon, color: error ? scheme.onErrorContainer : null),
        title: Text(text, style: TextStyle(color: error ? scheme.onErrorContainer : null)),
      ),
    );
  }
}

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview});

  final PackagePreview preview;

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final q = p.questions;
    final text = Theme.of(context).textTheme;
    final invalidQuestions = q?.invalid ?? const <ImportProblem>[];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.title, style: text.titleMedium),
          const SizedBox(height: 12),
          _line(Icons.folder_outlined, [
            if (p.newDecks.isNotEmpty) '${_plural(p.newDecks.length, 'mazo nuevo', 'mazos nuevos')}: ${p.newDecks.join(', ')}',
            if (p.existingDecks.isNotEmpty)
              '${_plural(p.existingDecks.length, 'mazo que ya tienes', 'mazos que ya tienes')} (ahí entran las tarjetas nuevas): '
                  '${p.existingDecks.join(', ')}',
          ]),
          _line(Icons.style_outlined, [
            _plural(p.notesNew, 'tarjeta nueva', 'tarjetas nuevas'),
            if (p.notesDuplicate > 0) '${_plural(p.notesDuplicate, 'repetida', 'repetidas')} (se saltan)',
            if (p.notesInvalid.isNotEmpty) _plural(p.notesInvalid.length, 'no válida', 'no válidas'),
          ]),
          if (q != null)
            _line(Icons.quiz_outlined, [
              _plural(q.valid.length, 'pregunta nueva', 'preguntas nuevas'),
              if (q.duplicates.isNotEmpty) '${_plural(q.duplicates.length, 'repetida', 'repetidas')} (se saltan)',
              if (invalidQuestions.isNotEmpty) _plural(invalidQuestions.length, 'no válida', 'no válidas'),
            ]),
          _line(Icons.image_outlined, [
            _plural(p.mediaNew, 'imagen nueva', 'imágenes nuevas'),
            if (p.mediaReused > 0) '${_plural(p.mediaReused, 'que ya tienes', 'que ya tienes')} (no se duplican)',
          ]),
          if (p.notesInvalid.isNotEmpty || invalidQuestions.isNotEmpty || p.warnings.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Detalles'),
              children: [
                for (final m in [
                  ...p.notesInvalid,
                  for (final i in invalidQuestions) '${i.label}: ${i.reasons.join(' ')}',
                  ...p.warnings,
                ].take(50))
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $m')),
                  ),
              ],
            ),
        ]),
      ),
    );
  }

  Widget _line(IconData icon, List<String> parts) => parts.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(parts.join(' · '))),
          ]),
        );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final PackageImportReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final lines = [
      'Tarjetas nuevas: ${r.notesCreated}',
      if (r.notesDuplicate > 0) 'Tarjetas repetidas que se saltaron: ${r.notesDuplicate}',
      if (r.notesFailed > 0) 'Tarjetas que no se pudieron importar: ${r.notesFailed}',
      'Preguntas nuevas: ${r.questionsCreated}',
      if (r.questionsDuplicate > 0) 'Preguntas repetidas que se saltaron: ${r.questionsDuplicate}',
      if (r.casesCreated > 0) 'Casos: ${r.casesCreated}',
      'Imágenes nuevas: ${r.mediaAdded}',
      if (r.mediaReused > 0) 'Imágenes que ya tenías: ${r.mediaReused}',
      if (r.decksCreated > 0) 'Mazos creados: ${r.decksCreated}',
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Importación terminada', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final l in lines) Text(l),
          for (final w in r.warnings.take(20))
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $w')),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(onPressed: () => context.go('/mazos'), child: const Text('Ver mazos')),
          ),
        ]),
      ),
    );
  }
}
