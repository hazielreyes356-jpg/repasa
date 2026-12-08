import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_editor.dart';
import '../district/companion_voice.dart';
import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';

/// Personajes acompañantes: elegir, previsualizar reacciones y activar o
/// desactivar sus apariciones.
class CompanionsScreen extends ConsumerStatefulWidget {
  const CompanionsScreen({super.key});

  @override
  ConsumerState<CompanionsScreen> createState() => _CompanionsScreenState();
}

class _CompanionsScreenState extends ConsumerState<CompanionsScreen> {
  CompanionExpression _expr = CompanionExpression.welcome;
  int _serial = 0;

  /// Frases ya dichas en la prueba (los personajes con voz propia no repiten
  /// las recientes).
  final _memory = MentorMemory();
  String? _line;
  String? _lineFor;

  void _try(CompanionExpression e) => setState(() {
        _expr = e;
        _serial++;
        final spec = ref.read(companionProvider);
        if (hasOwnVoice(spec)) {
          final look = ref.read(personalizationProvider).value ?? const PersonalizationPreferences();
          _line = reactionLineFor(spec, e, _memory, tribute: look.tributeName);
          _lineFor = spec.id;
        }
      });

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(companionProvider);
    final companions = ref.watch(companionsProvider);
    final look = personalizationOf(ref);
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    final c = DistrictColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    // Los demás personajes, igual que siempre. Con voz propia, la frase
    // elegida al probar (o su bienvenida si aún no se ha probado nada).
    final ownVoice = hasOwnVoice(current);
    final fresh = !ownVoice || _lineFor == current.id;
    final expr = fresh ? _expr : CompanionExpression.welcome;
    final message = !ownVoice
        ? companionLine(_expr, tribute: look.tributeName)
        : fresh
            ? _line!
            : ref.watch(companionWelcomeProvider(current.id))?.text ?? companionLine(_expr, tribute: look.tributeName);
    final preview = GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        Text('Prueba sus reacciones', style: displayFont(size: 18, color: c.gold)),
        const SizedBox(height: 12),
        CompanionCallout(
          spec: current,
          expression: expr,
          message: message,
          serial: _serial,
          size: wide ? 220 : 150,
          bubbleMaxWidth: wide ? 260 : 180,
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          for (final (label, e, color) in [
            ('Bien', CompanionExpression.happy, DistrictPalette.good),
            ('Medio', CompanionExpression.neutral, DistrictPalette.medium),
            ('Difícil', CompanionExpression.encouraging, DistrictPalette.hard),
            ('Muy difícil', CompanionExpression.serious, DistrictPalette.veryHard),
            ('Entrada', CompanionExpression.welcome, c.gold),
            ('Victoria', CompanionExpression.victory, c.gold),
            ('Derrota', CompanionExpression.defeat, c.crimson),
          ])
            ActionChip(
              avatar: CircleAvatar(backgroundColor: color, radius: 6),
              label: Text(label),
              onPressed: () => _try(e),
            ),
        ]),
      ]),
    );
    final toggles = GlassPanel(
      child: Column(children: [
        SwitchListTile(
          title: const Text('Mostrar personaje'),
          subtitle: const Text('En el inicio y al responder. Nunca tapa preguntas, respuestas ni botones.'),
          value: game.showCharacter,
          onChanged: (v) {
            final db = ref.read(databaseProvider);
            db.survival.savePreferences(game.copyWith(showCharacter: v));
          },
        ),
      ]),
    );
    final cards = Wrap(spacing: 14, runSpacing: 14, children: [
      for (final s in companions)
        SizedBox(
          width: 250,
          child: HoverLift(
            onTap: () => updatePersonalization(ref, (p) => p.copyWith(companion: s.id)),
            child: GlassPanel(
              highlighted: s.id == current.id,
              child: Column(children: [
                CompanionPortrait(spec: s, expression: CompanionExpression.neutral, size: 150, profile: true),
                const SizedBox(height: 8),
                Text(s.name, style: displayFont(size: 22, color: c.text)),
                Text(s.role, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
                if (s.age != null || s.pillar != null)
                  Text(
                    [if (s.age != null) '${s.age} años', if (s.pillar != null) s.pillar!].join(' · '),
                    style: TextStyle(fontSize: 12.5, color: c.text),
                  ),
                if (s.archetype != null)
                  Text(s.archetype!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.gold)),
                if (s.slogan != null)
                  Text(s.slogan!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.gold)),
                const SizedBox(height: 6),
                Text(s.bio, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
                if (s.motto != null) ...[
                  const SizedBox(height: 6),
                  Text('«${s.motto}»',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: c.muted)),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: s.id == current.id
                      ? null
                      : () => updatePersonalization(ref, (p) => p.copyWith(companion: s.id)),
                  child: Text(s.id == current.id ? 'Acompañante actual' : 'Elegir a ${s.name}'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => showCompanionEditor(context, s.id),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Personalizar'),
                ),
              ]),
            ),
          ),
        ),
    ]);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Personajes'),
        actions: const [PlayerStatusBar(compact: true), SizedBox(width: 12)],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
        Text(
            'Personajes de la Academia del Distrito. Las ilustraciones de Blair Danforth, '
            'Hunter Cross y Alessandro Salvatore se generaron con ChatGPT. Con «Personalizar» '
            'puedes ponerles tu propia imagen (también GIF animado), otro nombre y otra '
            'descripción.',
            style: TextStyle(color: c.muted)),
        const SizedBox(height: 14),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: cards),
            const SizedBox(width: 16),
            SizedBox(width: 520, child: Column(children: [preview, const SizedBox(height: 12), toggles])),
          ])
        else ...[
          preview,
          const SizedBox(height: 12),
          toggles,
          const SizedBox(height: 16),
          cards,
        ],
      ]),
    );
  }
}
