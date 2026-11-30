import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/scenes.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'world_providers.dart';

/// CAMPAMENTO: la base de cada día. Plan con tus datos reales, consejo de
/// un compañero (por reglas), clima de estudio y la campaña opcional.
class CampScreen extends ConsumerWidget {
  const CampScreen({super.key});

  static IconData _icon(CampActionKind k) => switch (k) {
        CampActionKind.overdue => Icons.history_toggle_off_rounded,
        CampActionKind.today => Icons.today_rounded,
        CampActionKind.riskDistrict => Icons.warning_amber_rounded,
        CampActionKind.exam => Icons.event_note_rounded,
        CampActionKind.recovery => Icons.healing_rounded,
        CampActionKind.classify => Icons.psychology_alt_outlined,
        CampActionKind.rest => Icons.nights_stay_outlined,
      };

  static void _go(BuildContext context, CampAction a) {
    switch (a.kind) {
      case CampActionKind.overdue || CampActionKind.today:
        context.push('/estudiar');
      case CampActionKind.riskDistrict:
        context.push('/mapa/${Uri.encodeComponent(a.targetId!)}');
      case CampActionKind.exam:
        context.go('/examenes');
      case CampActionKind.recovery || CampActionKind.classify:
        context.push('/errores');
      case CampActionKind.rest:
        context.push('/mapa');
    }
  }

  static String _button(CampActionKind k) => switch (k) {
        CampActionKind.overdue || CampActionKind.today => 'Estudiar',
        CampActionKind.riskDistrict => 'Ver distrito',
        CampActionKind.exam => 'Ver plan',
        CampActionKind.recovery || CampActionKind.classify => 'Abrir registro',
        CampActionKind.rest => 'Ver el mapa',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final look = personalizationOf(ref);
    final atmosphere = atmosphereNow(ref);
    final campaignOn = ref.watch(campaignEnabledProvider).value ?? true;
    return Scaffold(
      appBar: AppBar(title: const Text('Campamento')),
      body: AsyncView(
        value: ref.watch(campPlanProvider),
        builder: (plan) {
          final companion = companionById(ref.watch(companionsProvider), plan.advice.companionId);
          return ListView(padding: EdgeInsets.zero, children: [
            SizedBox(
              height: 200,
              child: Stack(fit: StackFit.expand, children: [
                if (c.cinematic)
                  CinematicScene(background: look.background, particles: true, atmosphere: atmosphere)
                else
                  ColoredBox(color: Theme.of(context).colorScheme.primaryContainer),
                Positioned(
                  left: 16,
                  bottom: 12,
                  right: 16,
                  child: Wrap(spacing: 8, runSpacing: 6, children: [
                    if (atmosphere.phase case final p?) _Pill(icon: Icons.schedule_rounded, text: p.label),
                    if (atmosphere.weather case final w?) _Pill(icon: Icons.cloud_outlined, text: w.label),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                GlassPanel(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CompanionFace(spec: companion, size: 52),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${companion.name} · ${companion.role}',
                            style: TextStyle(fontSize: 12.5, color: c.muted)),
                        const SizedBox(height: 4),
                        Text('«${plan.advice.text}»', style: TextStyle(color: c.text)),
                      ]),
                    ),
                  ]),
                ),
                if (atmosphere.reason case final r?) ...[
                  const SizedBox(height: 8),
                  Text('Clima de estudio: $r Se calcula con tus repasos, no con el clima de tu ciudad.',
                      style: TextStyle(fontSize: 12, color: c.muted)),
                ],
                const SizedBox(height: 20),
                const SectionHeader('Plan de hoy', icon: Icons.checklist_rounded),
                const SizedBox(height: 8),
                for (final a in plan.actions)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(_icon(a.kind), color: c.gold),
                      title: Text(a.title),
                      subtitle: Text(a.detail),
                      trailing: TextButton(onPressed: () => _go(context, a), child: Text(_button(a.kind))),
                    ),
                  ),
                const SizedBox(height: 20),
                const SectionHeader('Campaña', icon: Icons.auto_stories_rounded),
                const SizedBox(height: 8),
                if (campaignOn) const _CampaignSummary() else
                  Row(children: [
                    Expanded(
                      child: Text('La campaña está oculta.', style: TextStyle(color: c.muted)),
                    ),
                    TextButton(
                      onPressed: () => ref.read(databaseProvider).campaign.setEnabled(true),
                      child: const Text('Mostrarla'),
                    ),
                  ]),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
        ]),
      );
}

/// Capítulo actual de la campaña, para el campamento.
class _CampaignSummary extends ConsumerWidget {
  const _CampaignSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    return AsyncView(
      value: ref.watch(campaignProgressProvider),
      builder: (chapters) {
        final done = chapters.where((p) => p.status == ChapterStatus.done).length;
        ChapterProgress? current;
        for (final p in chapters) {
          if (p.status == ChapterStatus.active) {
            current = p;
            break;
          }
        }
        return GlassPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              current == null
                  ? 'Campaña completa: $done de ${chapters.length} capítulos.'
                  : 'Capítulo ${chapters.indexOf(current) + 1} de ${chapters.length}: ${current.chapter.title}',
              style: displayFont(size: 15, color: c.text),
            ),
            if (current != null) ...[
              const SizedBox(height: 4),
              Text(current.chapter.objective, style: TextStyle(color: c.muted)),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: current.value / current.chapter.goal,
                color: c.gold,
                backgroundColor: c.muted.withValues(alpha: 0.2),
              ),
              const SizedBox(height: 4),
              Text('${current.value} de ${current.chapter.goal}', style: TextStyle(fontSize: 12, color: c.muted)),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => context.push('/campana'),
                icon: const Icon(Icons.menu_book_rounded),
                label: const Text('Abrir la campaña'),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// CAMPAÑA: capítulos breves que avanzan con tu estudio real. No da XP ni
/// cambia nada: es solo historia. Se puede ocultar.
class CampaignScreen extends ConsumerWidget {
  const CampaignScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final on = ref.watch(campaignEnabledProvider).value ?? true;
    final companions = ref.watch(companionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Campaña')),
      body: AsyncView(
        value: ref.watch(campaignProgressProvider),
        builder: (chapters) => ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
          Text(
            'Una historia breve y opcional con los compañeros de la Academia. Cada capítulo se completa '
            'con algo que ya haces al estudiar. No da XP ni cambia tus tarjetas ni FSRS.',
            style: TextStyle(color: c.muted),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mostrar la campaña en el campamento'),
            value: on,
            onChanged: (v) => ref.read(databaseProvider).campaign.setEnabled(v),
          ),
          const SizedBox(height: 8),
          for (final (i, p) in chapters.indexed)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Icon(
                      switch (p.status) {
                        ChapterStatus.done => Icons.check_circle_rounded,
                        ChapterStatus.active => Icons.play_circle_outline_rounded,
                        ChapterStatus.locked => Icons.lock_outline_rounded,
                      },
                      color: p.status == ChapterStatus.locked ? c.muted : c.gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Capítulo ${i + 1}: ${p.chapter.title}',
                          style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  if (p.status == ChapterStatus.locked)
                    Text('Se abre al terminar el capítulo anterior.', style: TextStyle(color: c.muted))
                  else ...[
                    Text('Objetivo: ${p.chapter.objective} (${p.value} de ${p.chapter.goal})',
                        style: TextStyle(color: c.muted, fontSize: 13)),
                    const SizedBox(height: 8),
                    for (final line in p.chapter.briefing) _Line(line: line, companions: companions),
                    if (p.status == ChapterStatus.done) ...[
                      const Divider(height: 20),
                      for (final line in p.chapter.ending) _Line(line: line, companions: companions),
                    ],
                  ],
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.line, required this.companions});
  final StoryLine line;
  final List<CompanionSpec> companions;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final speaker = line.speaker;
    if (speaker == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(line.text, style: TextStyle(fontStyle: FontStyle.italic, color: c.muted)),
      );
    }
    final spec = companionById(companions, speaker);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CompanionFace(spec: spec, size: 30),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '${spec.name}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: line.text),
          ])),
        ),
      ]),
    );
  }
}
