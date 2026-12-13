import 'dart:async';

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

/// ARCHIVO DEL DISTRITO: el banco de preguntas. Búsqueda, filtros, lista
/// paginada, acciones en lote y estadística de cada pregunta.
class QuestionBankScreen extends ConsumerStatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  ConsumerState<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends ConsumerState<QuestionBankScreen> {
  static const _page = 40;
  final _search = TextEditingController();
  Timer? _debounce;
  String _text = '';
  String? _specialty;
  String? _topic;
  String? _tag;
  int? _difficulty;
  QuestionReviewStatus? _status;
  QuestionOrigin? _origin;
  QuestionArchiveFilter _archive = QuestionArchiveFilter.active;
  QuestionSort _sort = QuestionSort.newest;

  final List<BankQuestion> _items = [];
  int _total = 0;
  bool _loading = false;
  bool _hasMore = true;
  int _version = 0;
  final Set<String> _selected = {};

  QuestionQuery _query({int offset = 0}) => QuestionQuery(
        text: _text,
        specialty: _specialty,
        topic: _topic,
        tag: _tag,
        difficulty: _difficulty,
        reviewStatus: _status,
        origin: _origin,
        archive: _archive,
        sort: _sort,
        limit: _page,
        offset: offset,
      );

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload({bool keepCount = false}) async {
    final v = ++_version;
    final want = keepCount && _items.length > _page ? _items.length : _page;
    setState(() => _loading = true);
    final ev = ref.read(databaseProvider).evaluation;
    final q = _query();
    final list = await ev.questions(q.copyWith(limit: want));
    final total = await ev.countQuestions(q);
    if (!mounted || v != _version) return;
    setState(() {
      _items
        ..clear()
        ..addAll(list);
      _total = total;
      _hasMore = list.length < total;
      _loading = false;
      _selected.removeWhere((id) => !_items.any((q) => q.id == id));
    });
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    final v = _version;
    setState(() => _loading = true);
    final list = await ref.read(databaseProvider).evaluation.questions(_query(offset: _items.length));
    if (!mounted || v != _version) return;
    setState(() {
      _items.addAll(list);
      _hasMore = _items.length < _total && list.isNotEmpty;
      _loading = false;
    });
  }

  void _changed(VoidCallback f) {
    setState(f);
    unawaited(_reload());
  }

  Future<void> _bulk(String action) async {
    final ids = _selected.toList();
    if (ids.isEmpty) return;
    final ev = ref.read(databaseProvider).evaluation;
    switch (action) {
      case 'tag':
      case 'untag':
        final tag = await askText(context,
            title: action == 'tag' ? 'Añadir etiqueta' : 'Quitar etiqueta',
            label: 'Etiqueta',
            confirm: action == 'tag' ? 'Añadir' : 'Quitar');
        if (tag == null) return;
        final n = await ev.editTags(ids, [tag], remove: action == 'untag');
        if (mounted) showMessage(context, '$n ${n == 1 ? 'pregunta cambiada' : 'preguntas cambiadas'}');
      case 'archive':
        await ev.setArchived(ids, true);
      case 'unarchive':
        await ev.setArchived(ids, false);
      case 'reviewed':
        await ev.setReviewStatus(ids, QuestionReviewStatus.reviewed);
      case 'pending':
        await ev.setReviewStatus(ids, QuestionReviewStatus.pending);
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: 'Borrar preguntas',
          message: 'Se borrarán ${ids.length} ${ids.length == 1 ? 'pregunta' : 'preguntas'} del Archivo. '
              'Los exámenes ya hechos las conservan en su historial.',
          confirmLabel: 'Borrar',
          destructive: true,
        );
        if (!ok) return;
        await ev.deleteQuestions(ids);
        if (mounted) {
          showMessage(
            context,
            'Preguntas borradas',
            action: SnackBarAction(label: 'Deshacer', onPressed: () => unawaited(ev.restoreQuestions(ids))),
          );
        }
    }
    if (mounted) setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    // Si la base cambia (sincronización, edición), se recarga la lista.
    ref.listen(dbRevisionProvider, (_, _) => unawaited(_reload(keepCount: true)));
    final c = DistrictColors.of(context);
    final facets = ref.watch(questionFacetsProvider).value ?? const QuestionFacets();
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final selecting = _selected.isNotEmpty;

    DropdownMenuItem<String?> any(String label) => DropdownMenuItem<String?>(value: null, child: Text(label));

    return Scaffold(
      appBar: AppBar(
        title: Text(selecting ? '${_selected.length} elegidas' : 'Archivo del Distrito'),
        leading: selecting
            ? IconButton(
                tooltip: 'Cancelar selección',
                icon: const Icon(Icons.close),
                onPressed: () => setState(_selected.clear),
              )
            : null,
        actions: selecting
            ? [
                PopupMenuButton<String>(
                  tooltip: 'Acciones',
                  icon: const Icon(Icons.more_vert),
                  onSelected: (v) => unawaited(_bulk(v)),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'tag', child: Text('Añadir etiqueta…')),
                    PopupMenuItem(value: 'untag', child: Text('Quitar etiqueta…')),
                    PopupMenuItem(value: 'reviewed', child: Text('Marcar como revisadas')),
                    PopupMenuItem(value: 'pending', child: Text('Marcar como pendientes')),
                    PopupMenuItem(value: 'archive', child: Text('Archivar')),
                    PopupMenuItem(value: 'unarchive', child: Text('Desarchivar')),
                    PopupMenuItem(value: 'delete', child: Text('Borrar…')),
                  ],
                ),
              ]
            : [
                IconButton(
                  tooltip: 'Importar JSON',
                  icon: const Icon(Icons.upload_file_rounded),
                  onPressed: () => context.push('/evaluacion/importar'),
                ),
                IconButton(
                  tooltip: 'Casos clínicos',
                  icon: const Icon(Icons.folder_shared_outlined),
                  onPressed: () => context.push('/evaluacion/casos'),
                ),
              ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'bank-fab',
        onPressed: () => context.push('/evaluacion/pregunta/nueva'),
        icon: const Icon(Icons.add),
        label: const Text('Nueva pregunta'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
        children: [
          ReadingWidth(
            maxWidth: 960,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Buscar en enunciados, opciones, temas y etiquetas',
                  suffixIcon: _text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpiar',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _search.clear();
                            _changed(() => _text = '');
                          },
                        ),
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 300), () => _changed(() => _text = v));
                },
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                SizedBox(
                  width: 220,
                  child: LabeledDropdown<String?>(
                    label: 'Especialidad',
                    value: facets.specialties.contains(_specialty) ? _specialty : null,
                    items: [any('Todas'), for (final s in facets.specialties) DropdownMenuItem(value: s, child: Text(s))],
                    onChanged: (v) => _changed(() => _specialty = v),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: LabeledDropdown<String?>(
                    label: 'Tema',
                    value: facets.topics.contains(_topic) ? _topic : null,
                    items: [any('Todos'), for (final s in facets.topics) DropdownMenuItem(value: s, child: Text(s))],
                    onChanged: (v) => _changed(() => _topic = v),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: LabeledDropdown<String?>(
                    label: 'Etiqueta',
                    value: facets.tags.contains(_tag) ? _tag : null,
                    items: [any('Todas'), for (final s in facets.tags) DropdownMenuItem(value: s, child: Text(s))],
                    onChanged: (v) => _changed(() => _tag = v),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: LabeledDropdown<int?>(
                    label: 'Dificultad',
                    value: _difficulty,
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Todas')),
                      for (final d in QuestionDifficulty.values)
                        DropdownMenuItem<int?>(value: d.level, child: Text(d.label)),
                    ],
                    onChanged: (v) => _changed(() => _difficulty = v),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: LabeledDropdown<QuestionReviewStatus?>(
                    label: 'Revisión',
                    value: _status,
                    items: [
                      const DropdownMenuItem<QuestionReviewStatus?>(value: null, child: Text('Todas')),
                      for (final s in QuestionReviewStatus.values)
                        DropdownMenuItem<QuestionReviewStatus?>(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) => _changed(() => _status = v),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: LabeledDropdown<QuestionOrigin?>(
                    label: 'Origen',
                    value: _origin,
                    items: [
                      const DropdownMenuItem<QuestionOrigin?>(value: null, child: Text('Todos')),
                      for (final o in QuestionOrigin.values)
                        DropdownMenuItem<QuestionOrigin?>(value: o, child: Text(o.label)),
                    ],
                    onChanged: (v) => _changed(() => _origin = v),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: LabeledDropdown<QuestionArchiveFilter>(
                    label: 'Mostrar',
                    value: _archive,
                    items: const [
                      DropdownMenuItem(value: QuestionArchiveFilter.active, child: Text('Activas')),
                      DropdownMenuItem(value: QuestionArchiveFilter.archived, child: Text('Archivadas')),
                      DropdownMenuItem(value: QuestionArchiveFilter.all, child: Text('Todas')),
                    ],
                    onChanged: (v) {
                      if (v != null) _changed(() => _archive = v);
                    },
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: LabeledDropdown<QuestionSort>(
                    label: 'Orden',
                    value: _sort,
                    items: [
                      for (final s in QuestionSort.values) DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) _changed(() => _sort = v);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: Text(
                    _total == 1 ? '1 pregunta' : '$_total preguntas',
                    style: TextStyle(color: c.muted),
                  ),
                ),
                if (_items.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      if (_selected.length == _items.length) {
                        _selected.clear();
                      } else {
                        _selected.addAll(_items.map((q) => q.id));
                      }
                    }),
                    child: Text(_selected.length == _items.length ? 'Quitar selección' : 'Elegir las mostradas'),
                  ),
              ]),
              const SizedBox(height: 6),
              if (_items.isEmpty && !_loading)
                EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: _total == 0 && _text.isEmpty ? 'El Archivo está vacío' : 'Sin resultados',
                  message: _total == 0 && _text.isEmpty
                      ? 'Escribe tu primera pregunta o importa un archivo JSON.'
                      : 'Prueba con otra búsqueda o quita filtros.',
                ),
              for (final q in _items)
                _QuestionTile(
                  question: q,
                  selected: _selected.contains(q.id),
                  selecting: selecting,
                  onToggle: () => setState(() {
                    if (!_selected.remove(q.id)) _selected.add(q.id);
                  }),
                ),
              if (_loading)
                const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              if (_hasMore && !_loading)
                Center(
                  child: TextButton.icon(
                    onPressed: () => unawaited(_more()),
                    icon: const Icon(Icons.expand_more_rounded),
                    label: Text('Cargar más (${_total - _items.length} restantes)'),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _QuestionTile extends ConsumerWidget {
  const _QuestionTile({
    required this.question,
    required this.selected,
    required this.selecting,
    required this.onToggle,
  });

  final BankQuestion question;
  final bool selected;
  final bool selecting;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final q = question;
    final plain = Markup.toPlainText(q.stem).replaceAll('\n', ' ');
    final meta = [
      if (q.topicPath.isNotEmpty) q.topicPath,
      if (q.difficulty != null) q.difficulty!.label,
      if (q.reviewStatus == QuestionReviewStatus.reviewed) 'revisada' else 'pendiente',
      if (q.origin != QuestionOrigin.manual) q.origin.label.toLowerCase(),
      if (q.archived) 'archivada',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: EdgeInsets.zero,
        highlighted: selected,
        child: ListTile(
          leading: Checkbox(value: selected, onChanged: (_) => onToggle()),
          title: Text(plain, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [meta, if (q.tags.isNotEmpty) q.tags.map((t) => '#$t').join(' ')].where((s) => s.isNotEmpty).join('\n'),
            style: TextStyle(color: c.muted, fontSize: 12.5),
          ),
          onTap: selecting ? onToggle : () => _preview(context, ref),
          onLongPress: onToggle,
          trailing: PopupMenuButton<String>(
            tooltip: 'Más',
            onSelected: (v) async {
              final ev = ref.read(databaseProvider).evaluation;
              switch (v) {
                case 'preview':
                  await _preview(context, ref);
                case 'edit':
                  await context.push('/evaluacion/pregunta/${q.id}');
                case 'duplicate':
                  final copy = await ev.duplicateQuestion(q.id);
                  if (context.mounted) await context.push('/evaluacion/pregunta/${copy.id}');
                case 'archive':
                  await ev.setArchived([q.id], !q.archived);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'preview', child: Text('Vista previa y estadística')),
              PopupMenuItem(value: 'edit', child: Text(q.isOfficial ? 'Ver' : 'Editar')),
              const PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
              PopupMenuItem(value: 'archive', child: Text(q.archived ? 'Desarchivar' : 'Archivar')),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _preview(BuildContext context, WidgetRef ref) async {
    final stats = await ref.read(databaseProvider).evaluation.questionStats(question.id);
    QuestionCase? qc;
    if (question.caseId != null) qc = await ref.read(databaseProvider).evaluation.caseById(question.caseId!);
    if (!context.mounted) return;
    final snap = QuestionSnapshot.of(question, questionCase: qc);
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final c = DistrictColors.of(ctx);
        return AlertDialog(
          title: const Text('Vista previa'),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Text(
                  stats.attempts == 0
                      ? 'Aún no aparece en ningún examen terminado.'
                      : 'En exámenes: ${stats.correct} de ${stats.attempts} correctas (${formatScore(stats.rate)})'
                          '${stats.lastAnsweredAt == null ? '' : ' · última vez ${formatWhen(stats.lastAnsweredAt!)}'}',
                  style: TextStyle(color: c.muted),
                ),
                const SizedBox(height: 12),
                if (snap.caseData != null) CasePanel(data: snap.caseData!, initiallyExpanded: false),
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
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                unawaited(context.push('/evaluacion/pregunta/${question.id}'));
              },
              child: Text(question.isOfficial ? 'Abrir' : 'Editar'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          ],
        );
      },
    );
  }
}
