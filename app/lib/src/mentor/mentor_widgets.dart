import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../survival/survival_providers.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'mentor_providers.dart';
import 'mentor_voice.dart';

/// Comentario del mentor en una tarjeta (resúmenes, simulador, recuperación).
/// Habla por el compañero que elegiste en Personalización.
class MentorNote extends ConsumerStatefulWidget {
  const MentorNote({super.key, required this.line, this.speak = false});

  final MentorLine line;

  /// Leerlo en voz alta al aparecer (si la voz está activada).
  final bool speak;

  @override
  ConsumerState<MentorNote> createState() => _MentorNoteState();
}

class _MentorNoteState extends ConsumerState<MentorNote> {
  @override
  void initState() {
    super.initState();
    if (widget.speak && (ref.read(mentorSettingsProvider).value?.voice ?? false)) {
      speakMentor(widget.line.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final spec = ref.watch(companionProvider);
    final line = widget.line;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CompanionFace(spec: spec, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${spec.name} · tu mentor', style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 2),
              Text('«${line.text}»', style: TextStyle(color: c.text, fontWeight: FontWeight.w600)),
              if (line.detail case final d?) ...[
                const SizedBox(height: 4),
                Text(d, style: TextStyle(fontSize: 12.5, color: c.muted)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Frecuencia y voz del mentor.
class MentorSettingsPanel extends ConsumerWidget {
  const MentorSettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final s = mentorSettingsOf(ref);
    final showCharacter = ref.watch(gamePrefsProvider).value?.showCharacter ?? true;
    final db = ref.watch(databaseProvider);
    Future<void> save(MentorSettings next) async {
      try {
        await db.mentor.saveSettings(next);
      } on Object catch (e) {
        if (context.mounted) showMessage(context, 'No se pudo guardar: $e');
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('¿Cuándo habla?', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final f in MentorFrequency.values)
          ChoiceChip(
            label: Text(f.label),
            selected: s.frequency == f,
            onSelected: (_) => unawaited(save(s.copyWith(frequency: f))),
          ),
      ]),
      const SizedBox(height: 6),
      Text(s.frequency.hint, style: TextStyle(fontSize: 12.5, color: c.muted)),
      if (!showCharacter && s.frequency.duringStudy) ...[
        const SizedBox(height: 6),
        Text(
          'Las apariciones del personaje están desactivadas en Personalización: mientras estudias no '
          'saldrá, pero sí en los resúmenes, el simulador y esta pantalla.',
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
      ],
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Leer sus mensajes en voz alta'),
        subtitle: Text(mentorVoiceSupported
            ? 'Usa una voz en español de tu navegador o de tu sistema, sin costo. Algunas voces del navegador '
                '(por ejemplo, las de Google en Chrome) funcionan por internet.'
            : 'Por ahora solo en la versión web.'),
        value: s.voice && mentorVoiceSupported,
        onChanged: mentorVoiceSupported
            ? (v) {
                if (!v) stopMentorVoice();
                unawaited(save(s.copyWith(voice: v)));
              }
            : null,
      ),
    ]);
  }
}

/// Expresión del personaje para una frase del mentor.
CompanionExpression mentorExpression(MentorLine line) => line.mood.expression;

/// Tarjeta de práctica: texto plano del frente de una nota.
String plainFront(String sortField) {
  final t = Markup.toPlainText(sortField).trim();
  return t.isEmpty ? '(sin texto)' : t;
}
