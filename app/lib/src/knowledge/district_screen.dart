import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/subject_art.dart';
import '../game/boss_ui.dart';
import '../screens/extra_study.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'knowledge_providers.dart';
import 'map_screen.dart';

/// Un distrito: su estado y su ÁRBOL DE HABILIDADES (mazos, submazos y
/// temas por etiqueta), con accesos para estudiar cada rama.
class DistrictScreen extends ConsumerWidget {
  const DistrictScreen({super.key, required this.districtId});

  final String districtId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final map = ref.watch(districtMapProvider).value;
    final entry = map?.byId(districtId);
    final tree = ref.watch(deckTreeProvider).value;
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    return Scaffold(
      appBar: AppBar(
        title: Text(entry?.name ?? 'Distrito'),
        actions: [
          if (entry != null)
            IconButton(
              tooltip: 'Editar el distrito',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showDistrictEditor(context, ref, entry: entry),
            ),
        ],
      ),
      body: AsyncView(
        value: ref.watch(districtTreeProvider(districtId)),
        builder: (root) {
          if (root == null || entry == null) {
            return EmptyState(
              icon: Icons.wrong_location_outlined,
              title: 'Este distrito ya no está en el mapa',
              message: 'Sus mazos y tarjetas siguen igual.',
              action: FilledButton(onPressed: () => context.pop(), child: const Text('Volver al mapa')),
            );
          }
          final s = root.stats;
          final deckIds = [for (final n in root.children) if (n.deckId != null) n.deckId!];
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
            GlassPanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  SubjectBadge(subject: districtSubject(entry, tree, visuals), size: 60),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SkillStateChip(root.state),
                      const SizedBox(height: 6),
                      Text(skillSummary(s), style: TextStyle(color: c.text)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(root.state.rule, style: TextStyle(color: c.muted, fontSize: 12.5)),
                if (deckIds.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.icon(
                      onPressed: () => context.push(studyLocation(deckIds)),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Estudiar el distrito'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => startBossBattle(context, ref, deckIds),
                      icon: const Icon(Icons.local_fire_department_rounded),
                      label: const Text('Combate'),
                    ),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 20),
            const SectionHeader('Habilidades', icon: Icons.account_tree_rounded),
            const SizedBox(height: 6),
            Text(
              'Cada rama es un mazo o submazo; en los mazos sin submazos, los temas salen de la primera '
              'parte de tus etiquetas (por ejemplo «cardio::arritmias» → «cardio»).',
              style: TextStyle(color: c.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            if (root.children.isEmpty)
              Text('Este distrito no tiene mazos. Edítalo para elegir alguno.', style: TextStyle(color: c.muted)),
            for (final n in root.children) SkillBranch(node: n),
            const SizedBox(height: 24),
            const SkillLegend(),
          ]);
        },
      ),
    );
  }
}

/// Un nodo y sus ramas, con una línea a la izquierda que las une.
class SkillBranch extends StatelessWidget {
  const SkillBranch({super.key, required this.node});

  final SkillNode node;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _SkillTile(node: node),
      if (node.children.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(left: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: c.gold.withValues(alpha: 0.35), width: 2)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final child in node.children) SkillBranch(node: child),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _SkillTile extends ConsumerWidget {
  const _SkillTile({required this.node});

  final SkillNode node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final s = node.stats;
    final color = skillColor(node.state, c);
    final deckId = node.deckId;
    final isTag = node.kind == SkillNodeKind.tag;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(children: [
          Tooltip(
            message: '${node.state.label}: ${node.state.rule}',
            child: CircleAvatar(
              radius: 17,
              backgroundColor: color.withValues(alpha: 0.18),
              child: Icon(skillIcon(node.state), size: 19, color: color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (isTag) ...[Icon(Icons.sell_outlined, size: 14, color: c.muted), const SizedBox(width: 4)],
                Flexible(
                  child: Text(node.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: s.total == 0 ? 0 : s.coverage,
                  minHeight: 5,
                  color: color,
                  backgroundColor: c.muted.withValues(alpha: 0.2),
                  semanticsLabel: 'Vistas de ${node.title}',
                ),
              ),
              const SizedBox(height: 4),
              Text('${node.state.label} · ${skillSummary(s)}', style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
          if (deckId != null)
            PopupMenuButton<String>(
              tooltip: 'Opciones de ${node.title}',
              onSelected: (v) {
                switch (v) {
                  case 'study':
                    context.push(studyLocation([deckId]));
                  case 'practice':
                    context.push(
                      '/estudiar',
                      extra: CustomStudyRequest(cardIds: node.cardIds, title: 'Tema: ${node.title}', deckIds: [deckId]),
                    );
                  case 'boss':
                    startBossBattle(context, ref, [deckId]);
                  case 'cards':
                    context.go(isTag
                        ? '/explorar?deck=${Uri.encodeQueryComponent(deckId)}&tag=${Uri.encodeQueryComponent(node.tag!)}'
                        : '/explorar?deck=${Uri.encodeQueryComponent(deckId)}');
                }
              },
              itemBuilder: (_) => [
                if (isTag)
                  const PopupMenuItem(value: 'practice', child: Text('Practicar este tema (sin afectar a FSRS)'))
                else ...[
                  const PopupMenuItem(value: 'study', child: Text('Estudiar')),
                  const PopupMenuItem(value: 'boss', child: Text('Combate')),
                ],
                const PopupMenuItem(value: 'cards', child: Text('Ver tarjetas')),
              ],
            ),
        ]),
      ),
    );
  }
}
