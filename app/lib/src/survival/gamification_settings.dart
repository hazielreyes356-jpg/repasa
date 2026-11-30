import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import 'survival_art.dart';
import 'survival_providers.dart';

/// Ajustes → Gamificación. Cada cambio se guarda al instante en la base local
/// (y se sincroniza como el resto de ajustes). La dificultad elegida se usa en
/// la PRÓXIMA partida; una partida en curso conserva sus reglas.
class GamificationSettingsCard extends ConsumerWidget {
  const GamificationSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    final db = ref.watch(databaseProvider);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('Dificultad de supervivencia', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              'Se guarda al instante y se aplica a la próxima partida. '
              'Nunca cambia tus intervalos de repaso: FSRS recibe siempre la misma calificación.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
          ),
          RadioGroup<SurvivalDifficulty>(
            groupValue: prefs.difficulty,
            onChanged: (d) {
              if (d != null) db.survival.setDifficulty(d);
            },
            child: Column(children: [
              for (final d in SurvivalDifficulty.values) _DifficultyTile(difficulty: d),
            ]),
          ),
          const Divider(height: 24),
          SwitchListTile(
            secondary: const Icon(Icons.face_retouching_natural),
            title: const Text('Mostrar personaje guía'),
            subtitle: const Text('Tu acompañante reacciona a cada respuesta con un mensaje'),
            value: prefs.showCharacter,
            onChanged: (v) => db.survival.savePreferences(prefs.copyWith(showCharacter: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.flash_on),
            title: const Text('Efectos de daño'),
            subtitle: const Text('Sacudida de corazones, destello rojo y vibración proporcionales al daño'),
            value: prefs.damageEffects,
            onChanged: (v) => db.survival.savePreferences(prefs.copyWith(damageEffects: v)),
          ),
          ListTile(
            leading: const Icon(Icons.forest),
            title: const Text('Abrir el modo supervivencia'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/supervivencia'),
          ),
        ]),
      ),
    );
  }
}

class _DifficultyTile extends StatelessWidget {
  const _DifficultyTile({required this.difficulty});

  final SurvivalDifficulty difficulty;

  @override
  Widget build(BuildContext context) {
    final r = difficulty.rules;
    final style = ModeStyle.of(difficulty);
    final def = difficulty == SurvivalDifficulty.fallback ? ' · predeterminado' : '';
    return RadioListTile<SurvivalDifficulty>(
      value: difficulty,
      secondary: CircleAvatar(
        backgroundColor: style.accent,
        foregroundColor: style.onAccent,
        child: Text(formatHalfHearts(r.startHalfHearts)),
      ),
      title: Text('${difficulty.label}$def'),
      subtitle: Text('${formatHalfHearts(r.startHalfHearts)} corazones · '
          'XP ×${_mult(r.xpMultiplierPercent)} · ${style.riskLabel}'),
    );
  }

  static String _mult(int p) => p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toString().replaceAll('.', ',');
}
