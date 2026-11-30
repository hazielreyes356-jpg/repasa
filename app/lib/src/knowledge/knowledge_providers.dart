import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../state/providers.dart';

/// Mapa guardado o automático.
final districtMapProvider = FutureProvider.autoDispose<DistrictMap>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).districts.load();
});

/// Distritos con sus cifras.
final districtOverviewProvider = FutureProvider.autoDispose<List<DistrictOverview>>((ref) async {
  final map = await ref.watch(districtMapProvider.future);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).skills.overview(map, prefs: prefs);
});

/// Árbol de habilidades de un distrito (null = ya no está en el mapa).
final districtTreeProvider = FutureProvider.autoDispose.family<SkillNode?, String>((ref, id) async {
  final map = await ref.watch(districtMapProvider.future);
  final prefs = await ref.watch(studyPrefsProvider.future);
  final entry = map.byId(id);
  if (entry == null) return null;
  return ref.watch(databaseProvider).skills.districtTree(entry, prefs: prefs);
});

/// Color de cada estado.
Color skillColor(SkillState s, DistrictColors c) => switch (s) {
      SkillState.empty => c.muted.withValues(alpha: 0.6),
      SkillState.unexplored => c.muted,
      SkillState.learning => const Color(0xFF5B8DEF),
      SkillState.progressing => c.gold,
      SkillState.mastered => const Color(0xFF3FA66B),
      SkillState.atRisk => DistrictPalette.veryHard,
    };

IconData skillIcon(SkillState s) => switch (s) {
      SkillState.empty => Icons.remove_circle_outline,
      SkillState.unexplored => Icons.explore_outlined,
      SkillState.learning => Icons.auto_stories_outlined,
      SkillState.progressing => Icons.trending_up_rounded,
      SkillState.mastered => Icons.workspace_premium_rounded,
      SkillState.atRisk => Icons.warning_amber_rounded,
    };

/// "12 tarjetas · vistas 40 % · recuerdo 88 %".
String skillSummary(SkillStats s) {
  final parts = [
    s.total == 1 ? '1 tarjeta' : '${s.total} tarjetas',
    if (s.total > 0) 'vistas ${(s.coverage * 100).round()} %',
    if (s.recall != null) 'recuerdo ${(s.recall! * 100).round()} %',
    if (s.due > 0) '${s.due} para hoy',
  ];
  return parts.join(' · ');
}

/// Chip con el estado.
class SkillStateChip extends StatelessWidget {
  const SkillStateChip(this.state, {super.key});

  final SkillState state;

  @override
  Widget build(BuildContext context) {
    final color = skillColor(state, DistrictColors.of(context));
    return Tooltip(
      message: state.rule,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(skillIcon(state), size: 14, color: color),
          const SizedBox(width: 4),
          Text(state.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ]),
      ),
    );
  }
}

/// Leyenda de los estados con su regla.
class SkillLegend extends StatelessWidget {
  const SkillLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Cómo se calcula cada estado', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      Text(
        'Sale de tus repasos reales y de FSRS. Es solo una lectura de tu progreso: ningún estado bloquea '
        'el estudio ni cambia tus intervalos.',
        style: TextStyle(color: c.muted, fontSize: 12.5),
      ),
      const SizedBox(height: 8),
      for (final s in SkillState.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(skillIcon(s), size: 18, color: skillColor(s, c)),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${s.label}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: s.rule),
              ]), style: const TextStyle(fontSize: 12.5)),
            ),
          ]),
        ),
    ]);
  }
}
