import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../widgets/common.dart';
import '../world/camp_screen.dart';
import 'mentor_providers.dart';
import 'mentor_voice.dart';
import 'mentor_widgets.dart';

/// MENTOR: un profesor paciente y exigente que habla por tu compañero. Todo
/// sale de reglas fijas y de tus datos reales (sin IA): el plan de hoy, tus
/// lagunas, el modo Feynman y cuándo quieres que intervenga.
class MentorScreen extends ConsumerStatefulWidget {
  const MentorScreen({super.key});

  @override
  ConsumerState<MentorScreen> createState() => _MentorScreenState();
}

class _MentorScreenState extends ConsumerState<MentorScreen> {
  bool _spoken = false;

  @override
  void dispose() {
    stopMentorVoice();
    super.dispose();
  }

  void _speakOnce(MentorLine line) {
    if (_spoken) return;
    _spoken = true;
    if (ref.read(mentorSettingsProvider).value?.voice ?? false) speakMentor(line.text);
  }

  static String? _insightButton(MentorInsightKind k) => switch (k) {
        MentorInsightKind.recovery || MentorInsightKind.errorType => 'Abrir registro',
        MentorInsightKind.district => 'Ver distrito',
        MentorInsightKind.clinical => 'Simulador',
        MentorInsightKind.feynman => null,
      };

  static IconData _insightIcon(MentorInsightKind k) => switch (k) {
        MentorInsightKind.recovery => Icons.healing_rounded,
        MentorInsightKind.errorType => Icons.psychology_alt_outlined,
        MentorInsightKind.district => Icons.warning_amber_rounded,
        MentorInsightKind.feynman => Icons.record_voice_over_outlined,
        MentorInsightKind.clinical => Icons.local_hospital_outlined,
      };

  void _openInsight(MentorInsight i) {
    switch (i.kind) {
      case MentorInsightKind.recovery || MentorInsightKind.errorType:
        context.push('/errores');
      case MentorInsightKind.district:
        context.push('/mapa/${Uri.encodeComponent(i.targetId!)}');
      case MentorInsightKind.clinical:
        context.push('/simulador');
      case MentorInsightKind.feynman:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final spec = ref.watch(companionProvider);
    ref.watch(mentorSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mentor')),
      body: AsyncView(
        value: ref.watch(mentorReportProvider),
        builder: (r) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _speakOnce(r.greeting);
          });
          return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
            GlassPanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CompanionCallout(
                  spec: spec,
                  expression: mentorExpression(r.greeting),
                  message: r.greeting.text,
                  detail: r.greeting.detail,
                  size: 96,
                  bubbleMaxWidth: 420,
                ),
                const SizedBox(height: 10),
                Text(
                  '${spec.name} es tu mentor: paciente y exigente. Todo lo que te dice sale de tus datos con '
                  'reglas fijas; no usa IA ni inventa información médica.',
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            const SectionHeader('Para hoy', icon: Icons.checklist_rounded),
            const SizedBox(height: 8),
            for (final a in r.plan.actions.take(3))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(CampScreen.actionIcon(a.kind), color: c.gold),
                  title: Text(a.title),
                  subtitle: Text(a.detail),
                  trailing: TextButton(
                    onPressed: () => CampScreen.openAction(context, a),
                    child: Text(CampScreen.actionLabel(a.kind)),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            const SectionHeader('Tus lagunas', icon: Icons.manage_search_rounded),
            const SizedBox(height: 8),
            if (r.insights.isEmpty)
              Text(
                'Aún no hay datos suficientes para señalar lagunas. Aparecerán cuando falles tarjetas, '
                'clasifiques errores, expliques conceptos con el modo Feynman o uses el simulador.',
                style: TextStyle(color: c.muted),
              ),
            for (final i in r.insights)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(_insightIcon(i.kind), color: c.gold),
                  title: Text(i.title),
                  subtitle: Text(i.detail),
                  trailing: switch (_insightButton(i.kind)) {
                    final label? => TextButton(onPressed: () => _openInsight(i), child: Text(label)),
                    null => null,
                  },
                ),
              ),
            const SizedBox(height: 20),
            const SectionHeader('Explícalo con tus palabras', icon: Icons.record_voice_over_outlined),
            const SizedBox(height: 6),
            Text(
              'Modo Feynman: explicas un concepto sin mirar, lo comparas con la tarjeta y te evalúas en seis '
              'criterios. La calificación es tuya: la app no puntúa por palabras que coincidan.',
              style: TextStyle(fontSize: 13, color: c.muted),
            ),
            const SizedBox(height: 8),
            if (r.practice.isEmpty)
              Text('Cuando falles alguna tarjeta, aparecerá aquí para explicarla.', style: TextStyle(color: c.muted)),
            for (final e in r.practice)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(plainFront(e.front), maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(e.needsRecovery ? 'La olvidas una y otra vez' : 'Fallada hace poco'),
                  trailing: TextButton(
                    onPressed: () => context.push('/mentor/feynman?carta=${Uri.encodeComponent(e.cardId)}'),
                    child: const Text('Explicar'),
                  ),
                ),
              ),
            if (r.feynmanAttempts > 0)
              Text(
                r.feynmanAttempts == 1 ? '1 explicación evaluada.' : '${r.feynmanAttempts} explicaciones evaluadas.',
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
            const SizedBox(height: 20),
            const SectionHeader('Ajustes del mentor', icon: Icons.tune_rounded),
            const SizedBox(height: 8),
            const MentorSettingsPanel(),
          ]);
        },
      ),
    );
  }
}
