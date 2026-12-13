import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';

const correctColor = Color(0xFF3FA66B);
const wrongColor = DistrictPalette.veryHard;

IconData modeIcon(EvalMode m) => switch (m) {
      EvalMode.simulation => Icons.account_balance_rounded,
      EvalMode.practice => Icons.school_rounded,
      EvalMode.cases => Icons.gavel_rounded,
      EvalMode.recovery => Icons.flag_circle_rounded,
      EvalMode.timed => Icons.timer_rounded,
      EvalMode.enarmStyle => Icons.assignment_rounded,
      EvalMode.diagnostic => Icons.insights_rounded,
      EvalMode.custom => Icons.tune_rounded,
    };

/// Empieza un examen con preguntas ya elegidas. Si hay otro abierto,
/// pregunta si continuarlo o abandonarlo.
Future<void> startExamWith(
  BuildContext context,
  WidgetRef ref, {
  required String name,
  required EvalConfig config,
  required List<PlannedItem> items,
  bool replace = false,
}) async {
  final ev = ref.read(databaseProvider).evaluation;
  try {
    final s = await ev.start(name: name, config: config, items: items);
    if (!context.mounted) return;
    if (replace) {
      context.pushReplacement('/evaluacion/examen/${s.id}');
    } else {
      await context.push('/evaluacion/examen/${s.id}');
    }
  } on EvalSessionOpenException catch (e) {
    if (!context.mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ya tienes un examen en curso'),
        content: Text(
          '«${e.session.name}» (${e.session.mode.label}) sigue abierto. Solo puede haber uno a la vez: '
          'continúalo o abandónalo para empezar este. Un examen abandonado no cuenta en tus estadísticas.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'abandon'), child: const Text('Abandonarlo y empezar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'continue'), child: const Text('Continuarlo')),
        ],
      ),
    );
    if (!context.mounted) return;
    if (choice == 'continue') {
      await context.push('/evaluacion/examen/${e.session.id}');
    } else if (choice == 'abandon') {
      await ev.abandon(e.session.id);
      if (!context.mounted) return;
      await startExamWith(context, ref, name: name, config: config, items: items, replace: replace);
    }
  } on EvalStateException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  }
}

/// Cómo se marca una opción.
enum OptionMark { none, selected, correct, wrong, missedCorrect }

/// Opción de respuesta grande y fácil de pulsar. El estado se indica con
/// icono y texto, no solo con color.
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.letter,
    required this.text,
    this.mark = OptionMark.none,
    this.onTap,
  });

  final String letter;
  final String text;
  final OptionMark mark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final (Color? tone, IconData? icon, String state) = switch (mark) {
      OptionMark.none => (null, null, ''),
      OptionMark.selected => (c.accent, Icons.radio_button_checked_rounded, 'elegida'),
      OptionMark.correct => (correctColor, Icons.check_circle_rounded, 'correcta, tu respuesta'),
      OptionMark.wrong => (wrongColor, Icons.cancel_rounded, 'incorrecta, tu respuesta'),
      OptionMark.missedCorrect => (correctColor, Icons.check_circle_outline_rounded, 'era la correcta'),
    };
    final border = tone ?? c.panelBorder;
    return Semantics(
      button: onTap != null,
      label: 'Opción $letter${state.isEmpty ? '' : ', $state'}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: tone == null ? c.panel : Color.alphaBlend(tone.withValues(alpha: 0.12), c.panel),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border, width: tone == null ? 1 : 2),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tone ?? c.panelBorder.withValues(alpha: 0.5),
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: tone == null ? c.text : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: MarkupView(text, style: const TextStyle(fontSize: 16.5, height: 1.35)),
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 8),
                  Icon(icon, color: tone, semanticLabel: state),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Caso clínico (plegable) encima de sus preguntas.
class CasePanel extends StatelessWidget {
  const CasePanel({super.key, required this.data, this.initiallyExpanded = true, this.revealUpTo});

  final QuestionCase data;
  final bool initiallyExpanded;

  /// En un examen, última etapa que ya se ve (0 = solo la presentación).
  /// `null` muestra todas (resultados, banco, archivo de errores).
  final int? revealUpTo;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final upTo = revealUpTo ?? data.stages.length;
    final more = upTo < data.stages.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          leading: Icon(data.isOfficial ? Icons.verified_rounded : Icons.folder_shared_rounded, color: c.gold),
          title: Text('Caso: ${data.title}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: data.progressive && revealUpTo != null
              ? Text(data.stageLabel(upTo), style: TextStyle(color: c.muted, fontSize: 12.5))
              : null,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, text) in data.sections) ...[
              const SizedBox(height: 8),
              Text(label, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 4),
              MarkupView(text),
            ],
            for (var i = 0; i < upTo && i < data.stages.length; i++) ...[
              const SizedBox(height: 12),
              Text(data.stageLabel(i + 1), style: TextStyle(color: c.gold, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 4),
              MarkupView(data.stages[i].content),
            ],
            if (more) ...[
              const SizedBox(height: 10),
              Text('El caso continúa: la siguiente etapa aparece al pulsar «Continuar el caso».',
                  style: TextStyle(color: c.muted, fontSize: 12.5, fontStyle: FontStyle.italic)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Explicación, justificación, distractores, perla y referencias.
class ExplanationPanel extends StatelessWidget {
  const ExplanationPanel({super.key, required this.snapshot, this.selectedKey, this.letterOf});

  final QuestionSnapshot snapshot;
  final String? selectedKey;

  /// Letra con la que se mostró cada clave (si se barajaron).
  final String Function(String key)? letterOf;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final s = snapshot;
    String letter(String k) => letterOf?.call(k) ?? k;
    Widget section(String title, Widget child, {IconData? icon}) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (icon != null) ...[Icon(icon, size: 16, color: c.gold), const SizedBox(width: 6)],
              Text(title, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 4),
            child,
          ]),
        );
    final distractors = [
      for (final o in s.options)
        if (o.key != s.answer && (s.distractorExplanations[o.key] ?? '').trim().isNotEmpty) o.key,
    ];
    final hasAnything = s.explanation.trim().isNotEmpty ||
        s.justification.trim().isNotEmpty ||
        distractors.isNotEmpty ||
        s.clinicalPearl.trim().isNotEmpty ||
        s.references.isNotEmpty;
    return GlassPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Respuesta correcta: ${letter(s.answer)}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: correctColor)),
        if (!hasAnything)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Esta pregunta no tiene explicación todavía.', style: TextStyle(color: c.muted)),
          ),
        if (s.explanation.trim().isNotEmpty)
          section('Explicación', MarkupView(s.explanation), icon: Icons.lightbulb_outline_rounded),
        if (s.justification.trim().isNotEmpty)
          section('Justificación', MarkupView(s.justification), icon: Icons.rule_rounded),
        if (distractors.isNotEmpty)
          section(
            'Por qué no las otras',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final k in distractors)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${letter(k)}. ',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: k == selectedKey ? wrongColor : null,
                        )),
                    Expanded(child: MarkupView(s.distractorExplanations[k]!)),
                  ]),
                ),
            ]),
            icon: Icons.alt_route_rounded,
          ),
        if (s.clinicalPearl.trim().isNotEmpty)
          section('Perla', MarkupView(s.clinicalPearl), icon: Icons.auto_awesome_rounded),
        if (s.references.isNotEmpty)
          section(
            'Referencias',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final r in s.references)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: SelectableText('• ${r.label}${r.year != null && !r.label.contains('${r.year}') ? ' (${r.year})' : ''}',
                      style: const TextStyle(fontSize: 13)),
                ),
            ]),
            icon: Icons.menu_book_rounded,
          ),
      ]),
    );
  }
}

/// Elegir mazos (con submazos) en un diálogo.
Future<List<String>?> pickDecks(BuildContext context, WidgetRef ref, List<String> selected) async {
  final tree = await ref.read(databaseProvider).decks.tree();
  if (!context.mounted) return null;
  final nodes = tree.flatten();
  final chosen = {...selected};
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Mazos'),
        content: SizedBox(
          width: 420,
          height: 420,
          child: nodes.isEmpty
              ? const Center(child: Text('Aún no tienes mazos.'))
              : ListView(children: [
                  for (final n in nodes)
                    CheckboxListTile(
                      dense: true,
                      value: chosen.contains(n.deck.id),
                      contentPadding: EdgeInsets.only(left: 8.0 + n.depth * 18.0, right: 8),
                      title: Text(n.deck.name),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          chosen.add(n.deck.id);
                        } else {
                          chosen.remove(n.deck.id);
                        }
                      }),
                    ),
                ]),
        ),
        actions: [
          TextButton(onPressed: () => setState(chosen.clear), child: const Text('Ninguno')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, chosen.toList()), child: const Text('Listo')),
        ],
      ),
    ),
  );
}

/// Pide un texto corto (nombre de plantilla, etiqueta…).
Future<String?> askText(
  BuildContext context, {
  required String title,
  String label = '',
  String initial = '',
  String confirm = 'Guardar',
}) async {
  final controller = TextEditingController(text: initial);
  final value = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: Text(confirm)),
      ],
    ),
  );
  controller.dispose();
  final t = value?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// Ancho cómodo de lectura en escritorio.
class ReadingWidth extends StatelessWidget {
  const ReadingWidth({super.key, required this.child, this.maxWidth = 760});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
