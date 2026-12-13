import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'eval_common.dart';
import 'eval_providers.dart';

/// CENTRO DE EVALUACIÓN: exámenes de opción múltiple con un solo motor y
/// varios modos. No cambia la programación FSRS ni quita vidas.
class EvaluationHomeScreen extends ConsumerWidget {
  const EvaluationHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final open = ref.watch(openExamsProvider);
    final openList = open.value ?? const <EvalSession>[];
    final bank = ref.watch(bankCountProvider).value;
    final stats = ref.watch(evalHistoryStatsProvider).value;
    final templates = ref.watch(evalTemplatesProvider).value ?? const <EvalTemplate>[];
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Centro de Evaluación'),
        actions: [
          IconButton(
            tooltip: 'Informe de rendimiento',
            icon: const Icon(Icons.query_stats_rounded),
            onPressed: () => context.push('/evaluacion/informe'),
          ),
          IconButton(
            tooltip: 'Historial',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.push('/evaluacion/historial'),
          ),
          IconButton(
            tooltip: 'Archivo del Distrito (banco de preguntas)',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => context.push('/evaluacion/archivo'),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(pad, 16, pad, 48),
        children: [
          ReadingWidth(
            maxWidth: 980,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                'Exámenes de opción múltiple con tus preguntas o con preguntas generadas desde tus tarjetas. '
                'Los exámenes no cambian la programación de tus tarjetas ni quitan vidas.',
                style: TextStyle(color: c.muted),
              ),
              const SizedBox(height: 16),
              if (open.hasError) Text('No se pudieron leer los exámenes abiertos: ${open.error}'),
              if (openList.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Tienes ${openList.length} exámenes abiertos (se empezaron en dispositivos distintos sin conexión). '
                    'Elige cuál continuar y abandona los demás.',
                    style: TextStyle(color: c.gold),
                  ),
                ),
              for (final s in openList) _OpenExamCard(session: s),
              if (openList.isNotEmpty) const SizedBox(height: 8),
              const SectionHeader('Elige un modo', icon: Icons.quiz_outlined),
              const SizedBox(height: 10),
              LayoutBuilder(builder: (context, box) {
                final cols = box.maxWidth >= 900 ? 3 : (box.maxWidth >= 560 ? 2 : 1);
                final w = (box.maxWidth - (cols - 1) * 12) / cols;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final m in EvalMode.values) SizedBox(width: w, child: _ModeCard(mode: m)),
                ]);
              }),
              const SizedBox(height: 22),
              const SectionHeader('Archivo del Distrito', icon: Icons.inventory_2_outlined),
              const SizedBox(height: 8),
              Text(
                bank == null
                    ? 'Tu banco de preguntas.'
                    : bank == 0
                        ? 'Tu banco de preguntas está vacío: escribe preguntas o importa un archivo JSON.'
                        : 'Tienes $bank ${bank == 1 ? 'pregunta' : 'preguntas'} en el banco.',
                style: TextStyle(color: c.muted),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton.tonalIcon(
                  onPressed: () => context.push('/evaluacion/archivo'),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Abrir el banco'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/evaluacion/pregunta/nueva'),
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva pregunta'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/evaluacion/importar'),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('Importar JSON'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/evaluacion/casos'),
                  icon: const Icon(Icons.folder_shared_outlined),
                  label: const Text('Casos clínicos'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/evaluacion/distrito'),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Casos del Distrito'),
                ),
              ]),
              if (templates.isNotEmpty) ...[
                const SizedBox(height: 22),
                const SectionHeader('Plantillas', icon: Icons.bookmarks_outlined),
                const SizedBox(height: 6),
                for (final t in templates)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(modeIcon(t.config.mode), color: c.gold),
                    title: Text(t.name),
                    subtitle: Text('${t.config.mode.label} · ${t.config.count} preguntas'),
                    onTap: () => context.push(
                      '/evaluacion/nuevo?modo=${t.config.mode.id}',
                      extra: EvalSetupRequest(config: t.config, name: t.name),
                    ),
                    trailing: IconButton(
                      tooltip: 'Borrar plantilla',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await confirmDialog(
                          context,
                          title: 'Borrar plantilla',
                          message: 'Se borrará la plantilla «${t.name}». Tus exámenes no cambian.',
                          confirmLabel: 'Borrar',
                          destructive: true,
                        );
                        if (ok) await ref.read(databaseProvider).evaluation.deleteTemplate(t.id);
                      },
                    ),
                  ),
              ],
              const SizedBox(height: 22),
              SectionHeader(
                'Historial',
                icon: Icons.history_rounded,
                trailing: TextButton(
                  onPressed: () => context.push('/evaluacion/historial'),
                  child: const Text('Ver todo'),
                ),
              ),
              const SizedBox(height: 6),
              if (stats == null)
                const SizedBox.shrink()
              else if (stats.finished == 0)
                Text('Aún no has terminado ningún examen.', style: TextStyle(color: c.muted))
              else
                Wrap(spacing: 12, runSpacing: 12, children: [
                  _Stat(label: 'Exámenes', value: '${stats.finished}'),
                  _Stat(label: 'Preguntas', value: '${stats.questions}'),
                  _Stat(label: 'Aciertos', value: '${stats.correct}'),
                  _Stat(label: 'Promedio', value: formatScore(stats.averageScore)),
                  if (stats.abandoned > 0) _Stat(label: 'Abandonados (no cuentan)', value: '${stats.abandoned}'),
                ]),
              const SizedBox(height: 22),
              const SectionHeader('Inteligencia académica', icon: Icons.query_stats_rounded),
              const SizedBox(height: 8),
              Text(
                'Tu rendimiento por área, confianza frente a precisión, comparaciones y recomendaciones con '
                'reglas visibles. El archivo de errores guarda cada pregunta fallada con tus notas.',
                style: TextStyle(color: c.muted),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                FilledButton.tonalIcon(
                  onPressed: () => context.push('/evaluacion/informe'),
                  icon: const Icon(Icons.query_stats_rounded),
                  label: const Text('Informe de rendimiento'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/evaluacion/errores'),
                  icon: const Icon(Icons.assignment_late_outlined),
                  label: const Text('Archivo de errores'),
                ),
              ]),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
        Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
      ]),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.mode});

  final EvalMode mode;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return HoverLift(
      child: GlassPanel(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push(
            '/evaluacion/nuevo?modo=${mode.id}',
            extra: EvalSetupRequest(config: mode.defaults),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(modeIcon(mode), color: c.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(mode.label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                ),
                Icon(Icons.chevron_right_rounded, color: c.muted),
              ]),
              const SizedBox(height: 6),
              Text(mode.description, style: TextStyle(color: c.muted, fontSize: 13)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _OpenExamCard extends ConsumerWidget {
  const _OpenExamCard({required this.session});

  final EvalSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final s = session;
    final remaining = s.remainingMs(ref.read(databaseProvider).nowMs());
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        highlighted: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(modeIcon(s.mode), color: c.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Examen en curso: ${s.name}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
            '${s.mode.label} · ibas en la pregunta ${s.currentPosition + 1} de ${s.total}'
            '${remaining == null ? '' : ' · quedan ${formatDuration(remaining)}'}',
            style: TextStyle(color: c.muted),
          ),
          if (remaining != null)
            Text('El tiempo sigue corriendo aunque cierres la app.',
                style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.end, children: [
            TextButton(
              onPressed: () async {
                final ok = await confirmDialog(
                  context,
                  title: 'Abandonar examen',
                  message: 'El examen «${s.name}» quedará como abandonado: se guarda en el historial, '
                      'pero no cuenta en tus estadísticas.',
                  confirmLabel: 'Abandonar',
                  destructive: true,
                );
                if (ok) await ref.read(databaseProvider).evaluation.abandon(s.id);
              },
              child: const Text('Abandonar'),
            ),
            FilledButton.icon(
              onPressed: () => context.push('/evaluacion/examen/${s.id}'),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Continuar'),
            ),
          ]),
        ]),
      ),
    );
  }
}
