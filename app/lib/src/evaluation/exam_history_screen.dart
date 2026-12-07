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
import 'eval_providers.dart';

typedef _HistoryKey = (String, EvalMode?, HistorySort);

final _historyProvider = FutureProvider.autoDispose.family<List<EvalSession>, _HistoryKey>((ref, key) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).evaluation.history(query: key.$1, mode: key.$2, sort: key.$3);
});

/// Historial de exámenes: buscar, filtrar, ordenar, reabrir, repetir,
/// exportar y borrar (con confirmación). Los abandonados van aparte.
class ExamHistoryScreen extends ConsumerStatefulWidget {
  const ExamHistoryScreen({super.key});

  @override
  ConsumerState<ExamHistoryScreen> createState() => _ExamHistoryScreenState();
}

class _ExamHistoryScreenState extends ConsumerState<ExamHistoryScreen> {
  final _search = TextEditingController();
  String _query = '';
  EvalMode? _mode;
  HistorySort _sort = HistorySort.newest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _exportCsv(List<EvalSession> list) async {
    final ok = await saveTextFile('repasa_examenes.csv', EvaluationRepository.historyCsv(list), mime: 'text/csv');
    if (mounted && ok) showMessage(context, 'Historial exportado (CSV)');
  }

  Future<void> _exportJson(List<EvalSession> list) async {
    final json = await ref.read(databaseProvider).evaluation.exportJson([for (final s in list) s.id]);
    final ok = await saveTextFile('repasa_examenes.json', json, mime: 'application/json');
    if (mounted && ok) showMessage(context, 'Historial exportado (JSON)');
  }

  Future<void> _delete(EvalSession s) async {
    final ok = await confirmDialog(
      context,
      title: 'Borrar del historial',
      message: 'Se borrará «${s.name}» con todas sus respuestas, en todos tus dispositivos. '
          'Tus preguntas y tus tarjetas no cambian.',
      confirmLabel: 'Borrar',
      destructive: true,
      typeToConfirm: 'BORRAR',
    );
    if (!ok) return;
    await ref.read(databaseProvider).evaluation.deleteSessions([s.id]);
    if (mounted) showMessage(context, 'Examen borrado del historial');
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final value = ref.watch(_historyProvider((_query, _mode, _sort)));
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de exámenes'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Exportar',
            icon: const Icon(Icons.download_rounded),
            onSelected: (v) {
              final list = value.value ?? const <EvalSession>[];
              if (list.isEmpty) {
                showMessage(context, 'No hay exámenes que exportar.');
              } else if (v == 'csv') {
                _exportCsv(list);
              } else {
                _exportJson(list);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'csv', child: Text('Exportar lo mostrado (CSV)')),
              PopupMenuItem(value: 'json', child: Text('Exportar lo mostrado con respuestas (JSON)')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 40),
        children: [
          ReadingWidth(
            maxWidth: 900,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Buscar por nombre',
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpiar',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: LabeledDropdown<EvalMode?>(
                    label: 'Modo',
                    value: _mode,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos')),
                      for (final m in EvalMode.values) DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (m) => setState(() => _mode = m),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LabeledDropdown<HistorySort>(
                    label: 'Orden',
                    value: _sort,
                    items: [
                      for (final s in HistorySort.values) DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (s) {
                      if (s != null) setState(() => _sort = s);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              AsyncView(
                value: value,
                builder: (list) {
                  final finished = [for (final s in list) if (s.status == EvalStatus.finished) s];
                  final abandoned = [for (final s in list) if (s.status == EvalStatus.abandoned) s];
                  if (list.isEmpty) {
                    return const EmptyState(
                      icon: Icons.history_toggle_off_rounded,
                      title: 'Sin exámenes',
                      message: 'Cuando termines un examen aparecerá aquí.',
                    );
                  }
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final s in finished) _SessionTile(session: s, onDelete: () => _delete(s)),
                    if (abandoned.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text('Abandonados (no cuentan en las estadísticas)',
                          style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      for (final s in abandoned) _SessionTile(session: s, onDelete: () => _delete(s)),
                    ],
                  ]);
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.onDelete});

  final EvalSession session;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final s = session;
    final abandoned = s.status == EvalStatus.abandoned;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: Icon(modeIcon(s.mode), color: abandoned ? c.muted : c.gold),
          title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${s.mode.label} · ${formatWhen(s.startedAt)}\n'
            '${abandoned ? 'Abandonado' : '${s.correctCount} correctas, ${s.incorrectCount} incorrectas, ${s.blankCount} en blanco de ${s.total}'}',
          ),
          isThreeLine: true,
          onTap: () => context.push('/evaluacion/resultado/${s.id}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (!abandoned)
              Text(formatScore(s.score), style: TextStyle(fontWeight: FontWeight.w800, color: c.text)),
            PopupMenuButton<String>(
              tooltip: 'Más',
              onSelected: (v) {
                switch (v) {
                  case 'open':
                    context.push('/evaluacion/resultado/${s.id}');
                  case 'config':
                    context.push(
                      '/evaluacion/nuevo?modo=${s.mode.id}',
                      extra: EvalSetupRequest(config: s.config, name: s.name),
                    );
                  case 'delete':
                    onDelete();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'open', child: Text('Abrir y revisar')),
                PopupMenuItem(value: 'config', child: Text('Repetir la configuración')),
                PopupMenuItem(value: 'delete', child: Text('Borrar del historial…')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}
