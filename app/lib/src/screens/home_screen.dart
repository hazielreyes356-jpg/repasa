import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_voice.dart';
import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/player_status.dart';
import '../district/scenes.dart';
import '../district/subject_art.dart';
import '../exams/exam_providers.dart';
import '../exams/exams_screen.dart';
import '../game/progress_widgets.dart';
import '../home/home_desktop.dart';
import '../music/music_widgets.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../world/world_providers.dart';
import 'deck_actions.dart';
import 'deck_dialog.dart';
import 'extra_study.dart';

/// Panel principal "Academia del Distrito": encabezado cinematográfico,
/// indicadores reales, mazos con progreso real, música y acompañante.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static String greeting(DateTime now) {
    final h = now.hour;
    if (h >= 5 && h < 12) return 'Buenos días';
    if (h >= 12 && h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  void _study(BuildContext context, WidgetRef ref, List<DeckOverview> decks, int dueNow, {int? minutes}) {
    if (dueNow == 0) {
      // Todo al día: ofrecer cómo seguir estudiando en lugar de un aviso.
      showExtraStudySheet(context, ref);
      return;
    }
    final roots = [
      for (final d in decks)
        if (d.node.depth == 0 && d.counts.dueTotal > 0) d.node.deck.id,
    ];
    context.push(studyLocation(roots, minutes: minutes));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(homeSummaryProvider);
    final decks = ref.watch(deckOverviewProvider);
    final prefs = ref.watch(studyPrefsProvider).value ?? const StudyPreferences();
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: width < 600
          ? FloatingActionButton(
              heroTag: 'home-fab',
              tooltip: 'Nueva tarjeta',
              onPressed: () => context.push('/nota/nueva'),
              child: const Icon(Icons.add),
            )
          : null,
      body: AsyncView(
        value: summary,
        builder: (s) {
          final list = decks.value ?? const <DeckOverview>[];
          final dueNow = s.due.dueTotal;
          final wide = width >= 1100;
          // Escritorio ancho: Inicio «Academia del Distrito» (fase 2). Por
          // debajo se mantiene el Inicio anterior hasta la fase 4.
          if (width >= homeDesktopMinWidth) {
            return HomeDesktop(
              summary: s,
              decks: list,
              prefs: prefs,
              onStudy: () => _study(context, ref, list, dueNow),
              onQuick: (m) => _study(context, ref, list, dueNow, minutes: m),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _Header(
                dueNow: dueNow,
                onStudy: () => _study(context, ref, list, dueNow),
                onSurvival: () => context.push('/supervivencia'),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: width < 600 ? 12 : 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: 16),
                  const LevelUpBanner(),
                  _Indicators(summary: s, prefs: prefs),
                  const SizedBox(height: 16),
                  _StudyShortcuts(
                    dueNow: dueNow,
                    onQuick: (m) => _study(context, ref, list, dueNow, minutes: m),
                  ),
                  const SizedBox(height: 16),
                  const MissionsPanel(compact: true),
                  const SizedBox(height: 22),
                  if (wide)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 7, child: _DeckSection(decks: decks)),
                      const SizedBox(width: 20),
                      const Expanded(flex: 5, child: MusicPanel()),
                    ])
                  else ...[
                    _DeckSection(decks: decks),
                    const SizedBox(height: 20),
                    const MusicPanel(),
                  ],
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.dueNow, required this.onStudy, required this.onSurvival});

  final int dueNow;
  final VoidCallback onStudy;
  final VoidCallback onSurvival;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = personalizationOf(ref);
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    final spec = ref.watch(companionProvider);
    final c = DistrictColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 600;
    final showCompanion = game.showCharacter && width >= 900;
    final customBg = look.background == SceneBackground.custom && look.customBackgroundId != null
        ? ref.watch(localImageProvider(look.customBackgroundId!)).value
        : null;
    final now = DateTime.now();
    final title = Text(
      '${HomeScreen.greeting(now)},\n${look.tributeName}.',
      style: displayFont(size: phone ? 32 : 44, weight: 800, color: DistrictPalette.ivory, spacing: 0.5)
          .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 18)]),
    );
    final quote = Text(
      'El conocimiento también es una forma de supervivencia.',
      style: TextStyle(
        color: DistrictPalette.ivory.withValues(alpha: 0.9),
        fontSize: phone ? 14 : 16,
        fontStyle: FontStyle.italic,
        shadows: const [Shadow(color: Colors.black, blurRadius: 10)],
      ),
    );
    final buttons = Wrap(spacing: 14, runSpacing: 12, children: [
      GlowButton(
        label: 'ESTUDIAR AHORA',
        icon: Icons.play_arrow_rounded,
        variant: GlowVariant.gold,
        tooltip: dueNow == 0 ? 'Todo al día: elige cómo seguir estudiando' : '$dueNow tarjetas para hoy',
        onPressed: onStudy,
      ),
      GlowButton(
        label: 'MODO SUPERVIVENCIA',
        icon: Icons.local_fire_department_rounded,
        variant: GlowVariant.crimson,
        tooltip: 'Elige dificultad y entra a la Arena (FSRS no cambia)',
        onPressed: onSurvival,
      ),
    ]);
    return SizedBox(
      height: phone ? 470 : 420,
      child: Stack(fit: StackFit.expand, children: [
        if (c.cinematic)
          CinematicScene(
            background: look.background,
            customImage: customBg,
            particles: true,
            atmosphere: atmosphereNow(ref),
          )
        else
          ColoredBox(color: Theme.of(context).colorScheme.primaryContainer),
        // Velo para que el texto se lea sobre la ilustración.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.black.withValues(alpha: c.cinematic ? 0.72 : 0.0),
                Colors.black.withValues(alpha: c.cinematic ? 0.25 : 0.0),
                Colors.transparent,
              ],
              stops: const [0, 0.5, 0.8],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, c.background.withValues(alpha: c.cinematic ? 1 : 0)],
              stops: const [0.7, 1],
            ),
          ),
        ),
        Positioned(
          top: 12,
          right: 16,
          left: phone ? 12 : width * 0.3,
          child: SafeArea(
            bottom: false,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              const SyncBadge(),
              const SizedBox(width: 8),
              Flexible(child: PlayerStatusBar(compact: phone)),
            ]),
          ),
        ),
        Positioned(
          left: phone ? 16 : 32,
          right: phone ? 16 : (showCompanion ? width * 0.36 : 32),
          bottom: phone ? 24 : 40,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            title,
            const SizedBox(height: 10),
            quote,
            const SizedBox(height: 8),
            Text(
              dueNow == 0
                  ? 'Todo al día. Pulsa «Estudiar ahora» para seguir: más nuevas, adelantar o practicar.'
                  : 'Tienes $dueNow tarjetas para hoy.',
              style: TextStyle(color: c.gold, fontWeight: FontWeight.w700, shadows: const [Shadow(blurRadius: 8)]),
            ),
            const SizedBox(height: 18),
            buttons,
          ]),
        ),
        if (showCompanion)
          Positioned(
            right: 12,
            bottom: 0,
            child: CompanionCallout(
              spec: spec,
              expression: CompanionExpression.welcome,
              message: welcomeLineFor(ref, spec, tribute: look.tributeName),
              size: width >= 1300 ? 200 : 170,
              bubbleFirst: true,
              bubbleMaxWidth: 230,
            ),
          ),
      ]),
    );
  }
}

class _Indicators extends StatelessWidget {
  const _Indicators({required this.summary, required this.prefs});

  final HomeSummary summary;
  final StudyPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final q = QueueColors.of(context);
    final s = summary;
    final today = s.stats.today;
    final goal = prefs.newPerDay + prefs.reviewsPerDay;
    final done = today.reviews;
    final streak = s.stats.currentStreak;
    final width = MediaQuery.sizeOf(context).width;
    final tileW = width < 600 ? (width - 24 - 10) / 2 : 172.0;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      StatTile(
        width: tileW,
        icon: Icons.fiber_new_rounded,
        color: q.newCard,
        value: s.due.newCount,
        label: 'Nuevas',
        tooltip: 'Tarjetas nuevas que te tocan hoy (límite diario: ${prefs.newPerDay}). '
            'Hoy ya estudiaste ${today.newCards}.',
      ),
      StatTile(
        width: tileW,
        icon: Icons.auto_stories_rounded,
        color: q.learning,
        value: s.due.learning,
        label: 'Aprendiendo',
        tooltip: 'Tarjetas en aprendizaje o reaprendizaje que vencen ahora.',
      ),
      StatTile(
        width: tileW,
        icon: Icons.autorenew_rounded,
        color: q.review,
        value: s.due.review,
        label: 'Repasos',
        tooltip: 'Repasos pendientes de hoy (límite diario: ${prefs.reviewsPerDay}).',
      ),
      StatTile(
        width: tileW,
        icon: Icons.local_fire_department_rounded,
        color: DistrictPalette.fire,
        value: streak,
        valueText: '$streak ${streak == 1 ? 'día' : 'días'}',
        label: 'Racha',
        tooltip: 'Días seguidos estudiando. Récord: ${s.stats.longestStreak} días.',
      ),
      StatTile(
        width: tileW,
        icon: Icons.timer_rounded,
        color: const Color(0xFF9A7FD1),
        value: today.durationMs ~/ 60000,
        valueText: Fmt.minutes(today.durationMs),
        label: 'Tiempo estudiado',
        tooltip: 'Tiempo de estudio de hoy (${today.reviews} respuestas).',
      ),
      StatTile(
        width: tileW,
        icon: Icons.flag_rounded,
        color: DistrictPalette.gold,
        value: done,
        valueText: '$done / $goal',
        label: 'Meta diaria',
        tooltip: 'Respuestas de hoy frente a tu límite diario de nuevas + repasos.',
      ),
    ]);
  }
}

class _DeckSection extends ConsumerWidget {
  const _DeckSection({required this.decks});

  final AsyncValue<List<DeckOverview>> decks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        'Tus mazos',
        icon: Icons.style_rounded,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          // En el teléfono, solo el icono, para no cortar el título.
          if (MediaQuery.sizeOf(context).width < 600)
            IconButton(
              tooltip: 'Mapa de la Academia',
              onPressed: () => context.push('/mapa'),
              icon: const Icon(Icons.map_outlined),
            )
          else
            TextButton.icon(
              onPressed: () => context.push('/mapa'),
              icon: const Icon(Icons.map_outlined),
              label: const Text('Mapa'),
            ),
          TextButton.icon(
            onPressed: () => context.go('/mazos'),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Ver todos'),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      AsyncView(
        value: decks,
        builder: (list) {
          final roots = list.where((d) => d.node.depth == 0).toList();
          if (roots.isEmpty) {
            return EmptyState(
              icon: Icons.style_outlined,
              title: 'Crea tu primer mazo',
              message: 'Organiza tus tarjetas por materia, por ejemplo "Medicina › Cirugía clínica".',
              action: FilledButton.icon(
                onPressed: () => showDeckDialog(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Crear mazo'),
              ),
            );
          }
          return Column(children: [
            for (final d in roots.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DeckCard(overview: d, subject: visuals.subjectFor(d.node.deck.id, d.node.deck.name)),
              ),
          ]);
        },
      ),
    ]);
  }
}

/// Tarjeta de mazo: icono temático, nombre, número de tarjetas, progreso
/// académico real (estudiadas/total) con barra animada, estudiar y menú.
class DeckCard extends ConsumerWidget {
  const DeckCard({super.key, required this.overview, required this.subject});

  final DeckOverview overview;
  final DeckSubject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = overview.node.deck;
    final c = overview.counts;
    final colors = DistrictColors.of(context);
    final pct = (overview.progress * 100).round();
    final barColor = d.color == null ? subjectHue(subject) : Color(d.color!);
    return HoverLift(
      scale: 1.01,
      onTap: () => c.dueTotal > 0
          ? context.push('/estudiar?deck=${Uri.encodeQueryComponent(d.id)}')
          : showExtraStudySheet(context, ref, deckIds: [d.id]),
      child: GlassPanel(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(children: [
          SubjectBadge(subject: subject, size: 50),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: colors.text, letterSpacing: 0.6)),
              Text(
                [
                  '${c.total} tarjetas',
                  if (c.dueTotal > 0) '${c.dueTotal} para hoy',
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              const SizedBox(height: 8),
              Tooltip(
                message: '${overview.seen} de ${c.total} estudiadas · ${overview.mature} maduras '
                    '(${(overview.mastery * 100).round()} %)',
                child: Row(children: [
                  Expanded(
                    child: AnimatedBar(
                      value: overview.progress,
                      color: Color.lerp(barColor, DistrictPalette.fire, 0.35)!,
                      height: 6,
                      semanticsLabel: 'Progreso de ${d.name}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 44,
                    child: Text('$pct %',
                        textAlign: TextAlign.end,
                        style: TextStyle(fontWeight: FontWeight.w700, color: colors.text, fontSize: 12.5)),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: c.dueTotal == 0 ? 'Seguir estudiando ${d.name}' : 'Estudiar ${d.name}',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => c.dueTotal > 0
                  ? context.push('/estudiar?deck=${Uri.encodeQueryComponent(d.id)}')
                  : showExtraStudySheet(context, ref, deckIds: [d.id]),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.fire.withValues(alpha: c.dueTotal > 0 ? 1 : 0.4), width: 1.6),
                  color: colors.fire.withValues(alpha: c.dueTotal > 0 ? 0.18 : 0.04),
                ),
                child: Icon(Icons.play_arrow_rounded, color: c.dueTotal > 0 ? colors.fire : colors.muted),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones de ${d.name}',
            onSelected: (v) => runDeckAction(context, ref, overview, v),
            itemBuilder: (_) => deckMenuEntries(d),
          ),
        ]),
      ),
    );
  }
}

/// Continuar la última sesión, sesión rápida por tiempo y el examen más
/// cercano, a un clic desde Inicio.
class _StudyShortcuts extends ConsumerWidget {
  const _StudyShortcuts({required this.dueNow, required this.onQuick});

  final int dueNow;
  final void Function(int minutes) onQuick;

  static const _presets = [5, 10, 15, 25, 45];

  Future<void> _custom(BuildContext context) async {
    var minutes = 20.0;
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Sesión por tiempo'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${minutes.round()} minutos'),
            Slider(
              value: minutes,
              min: 5,
              max: 120,
              divisions: 23,
              label: '${minutes.round()} min',
              onChanged: (v) => setState(() => minutes = v),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, minutes.round()), child: const Text('Empezar')),
          ],
        ),
      ),
    );
    if (chosen != null) onQuick(chosen);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final last = ref.watch(lastSessionProvider).value;
    final plans = ref.watch(examPlansProvider).value ?? const <ExamPlan>[];
    ExamPlan? nextExam;
    for (final p in plans) {
      if (p.daysLeft >= 0) {
        nextExam = p;
        break;
      }
    }
    final weather = ref.watch(atmosphereProvider).value;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.local_fire_department_outlined, color: c.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Campamento', style: displayFont(size: 16, color: c.text)),
                Text(
                  weather?.reason ?? 'Tu plan de hoy con tus datos reales.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => context.push('/campamento'), child: const Text('Ir al campamento')),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.local_hospital_outlined, color: c.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Simulador clínico', style: displayFont(size: 16, color: c.text)),
                Text('Guardia médica e Investigación con casos ficticios que tú revisas.',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.muted)),
              ]),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => context.push('/simulador'), child: const Text('Abrir simulador')),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.school_outlined, color: c.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Mentor', style: displayFont(size: 16, color: c.text)),
                Text('Tus lagunas, el plan de hoy y el modo Feynman. Por reglas, sin IA.',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.muted)),
              ]),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => context.push('/mentor'), child: const Text('Abrir mentor')),
          ]),
          const SizedBox(height: 12),
          if (last != null) ...[
            Row(children: [
              Icon(Icons.history_rounded, color: c.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Continuar donde lo dejaste: ${last.label}',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text)),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => context.push(last.location), child: const Text('Continuar')),
            ]),
            const SizedBox(height: 12),
          ],
          Row(children: [
            Icon(Icons.timer_outlined, color: c.gold),
            const SizedBox(width: 8),
            Expanded(child: Text('Sesión rápida', style: displayFont(size: 16, color: c.text))),
          ]),
          const SizedBox(height: 4),
          Text(
            dueNow == 0
                ? 'No tienes pendientes ahora: al elegir un tiempo verás cómo seguir estudiando.'
                : 'Estudia tus pendientes con un tiempo fijo; al terminarse, ves el resumen.',
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in _presets)
              ActionChip(
                avatar: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text('$m min'),
                onPressed: () => onQuick(m),
              ),
            ActionChip(
              avatar: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('Otro…'),
              onPressed: () => _custom(context),
            ),
          ]),
        ]),
      ),
      if (nextExam != null) ...[
        const SizedBox(height: 16),
        ExamPlanCard(plan: nextExam, compact: true),
      ],
    ]);
  }
}
