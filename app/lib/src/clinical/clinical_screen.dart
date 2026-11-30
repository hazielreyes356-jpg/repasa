import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'clinical_providers.dart';

/// Franja fija de «SIMULACIÓN» en todas las pantallas de casos.
class SimulationBanner extends StatelessWidget {
  const SimulationBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: DistrictPalette.veryHard.withValues(alpha: 0.14),
          border: Border.all(color: DistrictPalette.veryHard.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.science_outlined, size: 18),
          const SizedBox(width: 8),
          const Expanded(child: Text(kSimulationNotice, style: TextStyle(fontSize: 12.5))),
        ]),
      );
}

Color reviewColor(ReviewStatus s, DistrictColors c) => switch (s) {
      ReviewStatus.approved => const Color(0xFF3FA66B),
      ReviewStatus.flagged => DistrictPalette.veryHard,
      ReviewStatus.outdated => c.gold,
      ReviewStatus.pending => c.muted,
    };

/// SIMULADOR CLÍNICO: modos, casos con su revisión y resultados.
class ClinicalScreen extends ConsumerWidget {
  const ClinicalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final reviews = ref.watch(clinicalReviewsProvider).value ?? const <String, ClinicalReview>{};
    return Scaffold(
      appBar: AppBar(title: const Text('Simulador clínico')),
      body: AsyncView(
        value: ref.watch(clinicalPackProvider),
        builder: (pack) {
          int approved(ClinicalMode m) => pack.cases
              .where((x) => x.mode == m && ClinicalRepository.statusOf(x, reviews) == ReviewStatus.approved)
              .length;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
            const SimulationBanner(),
            const SizedBox(height: 10),
            Text(
              'Los casos se usan solo después de que TÚ los revisas y apruebas: lee cada uno con sus fuentes y '
              'márcalo si encuentras un problema. Si un caso cambia, vuelve a pedir tu revisión.',
              style: TextStyle(color: c.muted),
            ),
            if (pack.problems.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Problemas en el paquete (los casos afectados no se cargaron):',
                  style: TextStyle(color: DistrictPalette.veryHard, fontWeight: FontWeight.w600)),
              for (final p in pack.problems) Text('• $p', style: const TextStyle(fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            for (final m in ClinicalMode.values)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Icon(m == ClinicalMode.guardia ? Icons.local_hospital_outlined : Icons.biotech_outlined,
                          color: c.gold),
                      const SizedBox(width: 8),
                      Expanded(child: Text(m.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                    ]),
                    const SizedBox(height: 4),
                    Text(m.description, style: TextStyle(color: c.muted)),
                    const SizedBox(height: 4),
                    Text(
                      '${approved(m)} de ${pack.cases.where((x) => x.mode == m).length} casos aprobados.',
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: approved(m) == 0
                            ? null
                            : () => context.push('/simulador/jugar?modo=${m.name}'),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(approved(m) == 0 ? 'Primero aprueba algún caso' : 'Empezar'),
                      ),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
            const SectionHeader('Casos', icon: Icons.fact_check_outlined),
            const SizedBox(height: 8),
            for (final x in pack.cases)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(x.title),
                  subtitle: Text('${x.mode.label} · ${x.specialty} · ${x.questions.length} preguntas'),
                  trailing: _StatusChip(status: ClinicalRepository.statusOf(x, reviews)),
                  onTap: () => context.push('/simulador/caso/${Uri.encodeComponent(x.id)}'),
                ),
              ),
            const SizedBox(height: 12),
            const SectionHeader('Resultados', icon: Icons.history_rounded),
            const SizedBox(height: 8),
            AsyncView(
              value: ref.watch(clinicalHistoryProvider),
              builder: (list) => list.isEmpty
                  ? Text('Aún no has hecho ningún caso.', style: TextStyle(color: c.muted))
                  : Column(children: [
                      for (final r in list.take(8))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(r.mode == ClinicalMode.guardia
                              ? Icons.local_hospital_outlined
                              : Icons.biotech_outlined),
                          title: Text('${r.mode.label}: ${r.correct} de ${r.answers.length} decisiones correctas'),
                          subtitle: Text('${r.caseIds.length == 1 ? '1 caso' : '${r.caseIds.length} casos'} · '
                              '${DateTime.fromMillisecondsSinceEpoch(r.atMs).day}/'
                              '${DateTime.fromMillisecondsSinceEpoch(r.atMs).month}'),
                        ),
                    ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final ReviewStatus status;

  @override
  Widget build(BuildContext context) {
    final color = reviewColor(status, DistrictColors.of(context));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status.label, style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

/// Referencias numeradas de un caso (enlaces seleccionables para copiarlos).
class CaseReferences extends StatelessWidget {
  const CaseReferences({super.key, required this.clinicalCase, this.only});

  final ClinicalCase clinicalCase;

  /// Números a mostrar (null = todas).
  final List<int>? only;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final refs = clinicalCase.references;
    final nums = only ?? [for (var i = 1; i <= refs.length; i++) i];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final n in nums)
        if (n >= 1 && n <= refs.length)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n. ', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SelectableText(refs[n - 1].vancouver, style: const TextStyle(fontSize: 12.5)),
                  Row(children: [
                    Expanded(
                      child: SelectableText(refs[n - 1].url, style: TextStyle(fontSize: 12, color: c.gold)),
                    ),
                    IconButton(
                      tooltip: 'Copiar enlace',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: refs[n - 1].url));
                        if (context.mounted) showMessage(context, 'Enlace copiado');
                      },
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
    ]);
  }
}

/// REVISIÓN de un caso: todo su contenido, la respuesta correcta y las
/// fuentes. El estudiante lo aprueba o lo marca con un problema.
class CaseReviewScreen extends ConsumerStatefulWidget {
  const CaseReviewScreen({super.key, required this.caseId});
  final String caseId;

  @override
  ConsumerState<CaseReviewScreen> createState() => _CaseReviewScreenState();
}

class _CaseReviewScreenState extends ConsumerState<CaseReviewScreen> {
  final _note = TextEditingController();
  bool _loadedNote = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _review(ClinicalCase x, {required bool approved}) async {
    if (!approved && _note.text.trim().isEmpty) {
      showMessage(context, 'Escribe qué problema encontraste.');
      return;
    }
    try {
      await ref.read(databaseProvider).clinical.review(x, approved: approved, note: _note.text);
      if (mounted) showMessage(context, approved ? 'Caso aprobado' : 'Caso marcado con problemas');
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final reviews = ref.watch(clinicalReviewsProvider).value ?? const <String, ClinicalReview>{};
    return Scaffold(
      appBar: AppBar(title: const Text('Revisar caso')),
      body: AsyncView(
        value: ref.watch(clinicalPackProvider),
        builder: (pack) {
          final x = pack.byId(widget.caseId);
          if (x == null) {
            return const EmptyState(icon: Icons.search_off, title: 'Caso no encontrado', message: 'Ya no está en el paquete.');
          }
          final review = reviews[x.id];
          final status = ClinicalRepository.statusOf(x, reviews);
          if (!_loadedNote && review != null) {
            _note.text = review.note;
            _loadedNote = true;
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
            const SimulationBanner(),
            const SizedBox(height: 12),
            Text(x.title, style: Theme.of(context).textTheme.titleLarge),
            Text('${x.mode.label} · ${x.specialty} · versión ${x.version} · fuentes revisadas: ${x.updated}',
                style: TextStyle(color: c.muted, fontSize: 12.5)),
            const SizedBox(height: 6),
            Text(x.summary),
            const SizedBox(height: 8),
            Row(children: [const Text('Estado: '), _StatusChip(status: status)]),
            for (final (i, s) in x.steps.indexed) ...[
              const Divider(height: 28),
              Text('Paso ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(s.text),
              for (final f in s.findings) Text('• $f', style: TextStyle(color: c.muted)),
              const SizedBox(height: 6),
              if (s.kind == ClinicalStepKind.orders) ...[
                const Text('Estudios disponibles:', style: TextStyle(fontWeight: FontWeight.w600)),
                for (final st in s.studies)
                  Text('${st.useful ? '✓ útil' : '✗ innecesario'} · ${st.name}: ${st.result}'),
              ] else ...[
                Text('${s.question}  (${s.skill.label}${s.seconds == null ? '' : ' · ${s.seconds} s'})',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                for (final o in s.options)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${o.correct ? '✓' : '✗'} ${o.text}\n    ${o.feedback}',
                      style: TextStyle(color: o.correct ? const Color(0xFF3FA66B) : null),
                    ),
                  ),
              ],
              const SizedBox(height: 6),
              Text('Explicación: ${s.explanation}'),
              Text('Fuentes: ${s.refs.join(', ')}', style: TextStyle(color: c.muted, fontSize: 12.5)),
            ],
            const Divider(height: 28),
            const Text('Referencias', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            CaseReferences(clinicalCase: x),
            const Divider(height: 28),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 6,
              maxLength: ClinicalReview.maxNote,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Nota de revisión (obligatoria si marcas un problema)',
              ),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: () => _review(x, approved: true),
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Aprobar para usar'),
              ),
              OutlinedButton.icon(
                onPressed: () => _review(x, approved: false),
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Marcar con problema'),
              ),
              if (status == ReviewStatus.approved)
                TextButton(
                  onPressed: () => context.push('/simulador/jugar?modo=${x.mode.name}&caso=${Uri.encodeQueryComponent(x.id)}'),
                  child: const Text('Hacer este caso'),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
