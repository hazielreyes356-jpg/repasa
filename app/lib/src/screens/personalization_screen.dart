import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_editor.dart';
import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/emblem.dart';
import '../district/flashcard_surface.dart';
import '../district/player_status.dart';
import '../district/scenes.dart';
import '../music/music_controller.dart';
import '../music/music_import.dart';
import '../state/providers.dart';
import '../survival/gamification_settings.dart';
import '../survival/heart_bar.dart';
import '../survival/survival_providers.dart';
import '../world/graphics_panel.dart';

/// PERSONALIZACIÓN — TU DISTRITO, TU HISTORIA.
/// Cada cambio se ve al instante y se guarda solo. Nada de lo que hay aquí
/// modifica tarjetas, historiales, estadísticas ni la programación FSRS.
class PersonalizationScreen extends ConsumerStatefulWidget {
  const PersonalizationScreen({super.key});

  @override
  ConsumerState<PersonalizationScreen> createState() => _PersonalizationScreenState();
}

class _PersonalizationScreenState extends ConsumerState<PersonalizationScreen> {
  late final TextEditingController _name = TextEditingController();
  bool _nameLoaded = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _set(PersonalizationPreferences Function(PersonalizationPreferences p) f) =>
      updatePersonalization(ref, f);

  @override
  Widget build(BuildContext context) {
    final look = personalizationOf(ref);
    if (!_nameLoaded && ref.watch(personalizationProvider).hasValue) {
      _nameLoaded = true;
      _name.text = look.tributeName;
    }
    final appearance = ref.watch(appearanceProvider).value ?? const AppearancePreferences();
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    final profile = ref.watch(gameProfileProvider).value;
    final music = ref.watch(musicControllerProvider.select((s) => s.prefs));
    final c = DistrictColors.of(context);
    final db = ref.read(databaseProvider);

    Widget section(String title, String? hint, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GlassPanel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: c.text)),
              if (hint != null) Text(hint, style: TextStyle(fontSize: 12.5, color: c.muted)),
              const SizedBox(height: 10),
              child,
            ]),
          ),
        );

    Widget option({required bool selected, required Widget child, required VoidCallback onTap, String? label}) =>
        Tooltip(
          message: label ?? '',
          child: Semantics(
            selected: selected,
            button: true,
            label: label,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: selected ? c.accent : Colors.transparent, width: 2.4),
                  boxShadow: [if (selected) BoxShadow(color: c.accent.withValues(alpha: 0.4), blurRadius: 12)],
                ),
                child: child,
              ),
            ),
          ),
        );

    final unlocked = <HeartStyle>{
      for (final s in HeartStyle.values)
        if (s.unlockBadge == null || (profile?.badges.any((b) => b.id == s.unlockBadge && b.unlocked) ?? false)) s,
    };

    final preview = GlassPanel(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 230,
          child: Stack(fit: StackFit.expand, children: [
            if (look.visualTheme == VisualTheme.district)
              CinematicScene(
                background: look.background,
                customImage: look.customBackgroundId == null
                    ? null
                    : ref.watch(localImageProvider(look.customBackgroundId!)).value,
              )
            else
              ColoredBox(color: Theme.of(context).colorScheme.primaryContainer),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xCC000000), Color(0x00000000)]),
              ),
            ),
            Positioned(
              left: 18,
              top: 18,
              child: Row(children: [
                const TributeAvatar(size: 48),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hola, ${look.tributeName}', style: displayFont(size: 20, color: DistrictPalette.ivory)),
                  const SizedBox(height: 4),
                  HeartBar(
                    halfHearts: game.difficulty.rules.startHalfHearts,
                    maxHalfHearts: game.difficulty.rules.maxHalfHearts,
                    serial: 0,
                    size: 18,
                    style: look.heartStyle,
                  ),
                ]),
              ]),
            ),
            Positioned(
              left: 18,
              right: 150,
              bottom: 16,
              child: FlashcardSurface(
                style: look.cardStyle,
                padding: const EdgeInsets.all(14),
                child: Text(
                  '¿Antídoto de la intoxicación por paracetamol?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15 * appearance.cardTextScale, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: CompanionPortrait(
                spec: ref.watch(companionProvider),
                expression: CompanionExpression.happy,
                size: 130,
              ),
            ),
          ]),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver a Ajustes',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/ajustes'),
        ),
        title: const Text('Personalización'),
        actions: const [PlayerStatusBar(compact: true), SizedBox(width: 12)],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
        Center(
          child: Column(children: [
            Text('PERSONALIZACIÓN', style: displayFont(size: 26, weight: 800, color: c.gold, spacing: 2)),
            Text('TU DISTRITO, TU HISTORIA', style: displayFont(size: 13, color: c.muted, spacing: 2)),
            const SizedBox(height: 4),
            Text('Los cambios se ven al instante y se guardan solos. No modifican tu progreso académico.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.muted)),
          ]),
        ),
        const SizedBox(height: 14),
        preview,
        const SizedBox(height: 14),
        section(
          'Tema',
          null,
          SegmentedButton<VisualTheme>(
            segments: [
              for (final t in VisualTheme.values) ButtonSegment(value: t, label: Text(t.label)),
            ],
            selected: {look.visualTheme},
            onSelectionChanged: (s) => _set((p) => p.copyWith(visualTheme: s.first)),
          ),
        ),
        section(
          'Nombre del tributo',
          'Así te saluda el panel ("Buenas tardes, …").',
          TextField(
            controller: _name,
            maxLength: 40,
            decoration: const InputDecoration(hintText: 'Tributo', counterText: ''),
            onSubmitted: (v) => _set((p) => p.copyWith(tributeName: v.trim().isEmpty ? 'Tributo' : v.trim())),
            onTapOutside: (_) {
              final v = _name.text.trim();
              if (v != look.tributeName) _set((p) => p.copyWith(tributeName: v.isEmpty ? 'Tributo' : v));
            },
          ),
        ),
        section(
          'Fondo de pantalla',
          'Escenas originales dibujadas por código, o una imagen tuya (se guarda solo en este dispositivo).',
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final bg in SceneBackground.values.where((b) => b != SceneBackground.custom))
              option(
                selected: look.background == bg,
                label: bg.label,
                onTap: () => _set((p) => p.copyWith(background: bg)),
                child: Column(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(width: 150, height: 84, child: CinematicScene(background: bg, particles: false)),
                  ),
                  const SizedBox(height: 4),
                  Text(bg.label, style: const TextStyle(fontSize: 12)),
                ]),
              ),
            option(
              selected: look.background == SceneBackground.custom,
              label: 'Imagen propia',
              onTap: () async {
                final a = await importImage(context, ref, category: 'background');
                if (a != null) {
                  await _set((p) => p.copyWith(background: SceneBackground.custom, customBackgroundId: a.id));
                }
              },
              child: Column(children: [
                Container(
                  width: 150,
                  height: 84,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.gold.withValues(alpha: 0.4)),
                  ),
                  child: const Center(child: Icon(Icons.add_photo_alternate_outlined, size: 32)),
                ),
                const SizedBox(height: 4),
                const Text('Imagen propia…', style: TextStyle(fontSize: 12)),
              ]),
            ),
          ]),
        ),
        section(
          'Avatar',
          null,
          Wrap(spacing: 10, runSpacing: 10, children: [
            option(
              selected: look.avatar == 'emblem',
              label: 'Emblema de la Academia',
              onTap: () => _set((p) => p.copyWith(avatar: 'emblem')),
              child: const SizedBox.square(dimension: 64, child: DistrictEmblem(size: 64)),
            ),
            for (final s in ref.watch(companionsProvider))
              option(
                selected: look.avatar == s.id,
                label: s.name,
                onTap: () => _set((p) => p.copyWith(avatar: s.id)),
                child: CompanionFace(spec: s, size: 64),
              ),
            option(
              selected: look.avatar == 'custom',
              label: 'Imagen propia',
              onTap: () async {
                // Se guarda en `media`: se sincroniza con la cuenta.
                final m = await pickSyncedImage(context, ref);
                if (m != null) await _set((p) => p.copyWith(avatar: 'custom', customAvatarId: m.id));
              },
              child: const SizedBox.square(dimension: 64, child: Icon(Icons.add_a_photo_outlined)),
            ),
          ]),
        ),
        section(
          'Personaje acompañante',
          null,
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final s in ref.watch(companionsProvider))
              option(
                selected: look.companion == s.id,
                label: '${s.name} · ${s.role}',
                onTap: () => _set((p) => p.copyWith(companion: s.id)),
                child: Column(children: [
                  CompanionPortrait(spec: s, expression: CompanionExpression.neutral, size: 90, aura: false),
                  Text(s.name),
                  TextButton(
                    onPressed: () => showCompanionEditor(context, s.id),
                    child: const Text('Personalizar'),
                  ),
                ]),
              ),
            SizedBox(
              width: 260,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SwitchListTile(
                  title: const Text('Mostrar apariciones'),
                  value: game.showCharacter,
                  onChanged: (v) => db.survival.savePreferences(game.copyWith(showCharacter: v)),
                ),
                SwitchListTile(
                  title: const Text('Mensajes en exámenes'),
                  subtitle: const Text('Al preparar un examen y en sus resultados; nunca durante el examen.'),
                  value: game.examMessages,
                  onChanged: (v) => db.survival.savePreferences(game.copyWith(examMessages: v)),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/mentor'),
                  icon: const Icon(Icons.school_outlined),
                  label: const Text('Mentor: cuándo habla'),
                ),
              ]),
            ),
          ]),
        ),
        section(
          'Colores',
          'Color de acento para selecciones, barras y botones.',
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final a in AccentColor.values)
              option(
                selected: look.accent == a,
                label: a.label,
                onTap: () => _set((p) => p.copyWith(accent: a)),
                child: Column(children: [
                  CircleAvatar(radius: 22, backgroundColor: Color(a.argb)),
                  const SizedBox(height: 4),
                  Text(a.label, style: const TextStyle(fontSize: 12)),
                ]),
              ),
          ]),
        ),
        section(
          'Diseño de corazones',
          'Algunos se desbloquean ganando partidas.',
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final s in HeartStyle.values)
              option(
                selected: look.heartStyle == s,
                label: unlocked.contains(s) ? s.label : '${s.label} (bloqueado)',
                onTap: unlocked.contains(s) ? () => _set((p) => p.copyWith(heartStyle: s)) : () => context.go('/recompensas'),
                child: Opacity(
                  opacity: unlocked.contains(s) ? 1 : 0.4,
                  child: Column(children: [
                    HeartBar(halfHearts: 5, maxHalfHearts: 6, serial: 0, size: 22, style: s),
                    const SizedBox(height: 4),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (!unlocked.contains(s)) const Icon(Icons.lock_rounded, size: 14),
                      Text(s.label, style: const TextStyle(fontSize: 12)),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
        section(
          'Apariencia de las flashcards',
          'Todas mantienen un contraste alto para leer cómodamente.',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final s in CardStyle.values)
                option(
                  selected: look.cardStyle == s,
                  label: s.label,
                  onTap: () => _set((p) => p.copyWith(cardStyle: s)),
                  child: SizedBox(
                    width: 150,
                    child: FlashcardSurface(
                      style: s,
                      padding: const EdgeInsets.all(12),
                      child: Text(s.label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              const Text('Tamaño del texto'),
              Expanded(
                child: Slider(
                  value: appearance.cardTextScale,
                  min: 0.8,
                  max: 1.6,
                  divisions: 8,
                  label: '${(appearance.cardTextScale * 100).round()} %',
                  onChanged: (v) => db.settings.saveAppearance(appearance.copyWith(cardTextScale: v)),
                ),
              ),
            ]),
          ]),
        ),
        section(
          'Animaciones y efectos',
          'Además se respeta "reducir movimiento" del sistema.',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SegmentedButton<MotionLevel>(
              segments: [for (final m in MotionLevel.values) ButtonSegment(value: m, label: Text(m.label))],
              selected: {look.motion},
              onSelectionChanged: (s) => _set((p) => p.copyWith(motion: s.first)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Partículas (cenizas y brasas)'),
              value: look.particles,
              onChanged: (v) => _set((p) => p.copyWith(particles: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Efectos de daño'),
              subtitle: const Text('Temblor, destello y vibración proporcionales al daño'),
              value: game.damageEffects,
              onChanged: (v) => db.survival.savePreferences(game.copyWith(damageEffects: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mostrar elementos de juego'),
              subtitle: const Text('XP, nivel, rango y misiones en Inicio y en la barra superior. '
                  'Desactívalo para estudiar en modo clásico: tu historial y FSRS no cambian.'),
              value: look.showGameElements,
              onChanged: (v) => _set((p) => p.copyWith(showGameElements: v)),
            ),
          ]),
        ),
        section(
          'Gráficos de este dispositivo',
          'Se guardan solo aquí: en un teléfono modesto puedes usar «Bajo» y en la computadora «Cinematográfico».',
          const GraphicsSettingsPanel(),
        ),
        section(
          'Música y volumen',
          null,
          Column(children: [
            Row(children: [
              const SizedBox(width: 90, child: Text('Música')),
              Expanded(
                child: Slider(
                  value: music.musicVolume,
                  onChanged: ref.read(musicControllerProvider.notifier).setVolume,
                ),
              ),
              Text('${(music.musicVolume * 100).round()} %'),
            ]),
            Row(children: [
              const SizedBox(width: 90, child: Text('Efectos')),
              Expanded(
                child: Slider(
                  value: music.sfxVolume,
                  onChanged: music.gameSounds ? ref.read(musicControllerProvider.notifier).setSfxVolume : null,
                ),
              ),
              Text('${(music.sfxVolume * 100).round()} %'),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => context.go('/musica'),
                icon: const Icon(Icons.library_music_outlined),
                label: const Text('Abrir la biblioteca musical'),
              ),
            ),
          ]),
        ),
        const GamificationSettingsCard(),
      ]),
    );
  }
}
