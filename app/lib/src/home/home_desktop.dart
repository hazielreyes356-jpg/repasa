import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_voice.dart';
import '../district/companions.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import '../district/player_status.dart';
import '../district/subject_art.dart';
import '../evaluation/eval_providers.dart';
import '../exams/exam_providers.dart';
import '../exams/exams_screen.dart';
import '../game/progress_providers.dart';
import '../game/progress_widgets.dart';
import '../screens/deck_actions.dart';
import '../screens/extra_study.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'home_kit.dart';

/// Saludo según la hora (misma regla que el Inicio estrecho).
String homeGreeting(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) return 'Buenos días';
  if (h >= 12 && h < 19) return 'Buenas tardes';
  return 'Buenas noches';
}

/// Frase que se muestra bajo el saludo cuando el personaje no tiene frase propia.
const homeFallbackPhrase = 'El conocimiento también es una forma de supervivencia.';

/// Ancho de contenido desde el que se usa la composición de escritorio.
const homeWideContentWidth = 960.0;

/// Inicio «Academia del Distrito»: capas independientes (fondo, personaje,
/// contenido y barra superior). Todos los datos son los reales de la app; lo
/// que aún no tiene destino queda deshabilitado con su motivo visible.
///
/// Por ancho de contenido: escritorio (960 px o más), tableta (600–959: una
/// columna, personaje pequeño) y teléfono (menos de 600: una columna, botones
/// principales a todo el ancho y sin personaje).
class HomeDesktop extends ConsumerWidget {
  const HomeDesktop({
    super.key,
    required this.summary,
    required this.decks,
    required this.prefs,
    required this.onStudy,
    required this.onQuick,
    this.now,
  });

  final HomeSummary summary;
  final List<DeckOverview> decks;
  final StudyPreferences prefs;
  final VoidCallback onStudy;
  final ValueChanged<int> onQuick;

  /// Hora fija (pruebas). Por defecto, la actual.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spec = ref.watch(companionProvider);
    final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
    final look = personalizationOf(ref);
    final t = now ?? DateTime.now();
    final art = homeArtFor(spec.id);
    final bubble = game.showCharacter ? welcomeLineFor(ref, spec, tribute: look.tributeName) : '';
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final wide = w >= homeWideContentWidth;
      final phone = w < 600;
      final showChar = game.showCharacter && !phone;
      final charW = !showChar ? 0.0 : (wide ? (w * 0.27).clamp(250.0, 440.0) : 210.0);
      final sidePad = phone ? 12.0 : 24.0;

      final greeting = _Greeting(now: t, name: look.tributeName, spec: spec);
      final actions = _MainActions(dueNow: summary.due.dueTotal, onStudy: onStudy, stacked: phone);
      final metrics = _MetricsStrip(summary: summary, prefs: prefs, compact: !wide);
      const exam = _NextExamPanel();
      final decksPanel = _DecksPanel(decks: decks);
      const missions = _MissionsPanel();
      final twoCols = w >= 760;
      final panels = twoCols
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Expanded(flex: 11, child: exam),
              const SizedBox(width: 14),
              Expanded(
                flex: 9,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  decksPanel,
                  const SizedBox(height: 14),
                  missions,
                ]),
              ),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              exam,
              const SizedBox(height: 14),
              decksPanel,
              const SizedBox(height: 14),
              missions,
            ]);
      final bottom = wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Expanded(child: _MedallionRow()),
              const SizedBox(width: 14),
              SizedBox(width: 214, child: _QuickSession(onQuick: onQuick)),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _MedallionRow(wrap: true),
              const SizedBox(height: 14),
              _QuickSession(onQuick: onQuick, oneRow: true),
            ]);

      final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // En tableta, la cabecera deja libre el lado del personaje.
        Padding(
          padding: EdgeInsets.only(right: !wide && showChar ? charW - 24 : 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            greeting,
            const SizedBox(height: 14),
            actions,
          ]),
        ),
        const LevelUpBanner(),
        const SizedBox(height: 14),
        metrics,
        const SizedBox(height: 14),
        panels,
        const SizedBox(height: 14),
        bottom,
      ]);

      return HomePrecache(
        assets: [
          homeBackdropAsset(homeTimeFor(t)),
          'assets/home/campamento.webp',
          'assets/home/simulador_clinico.webp',
          'assets/home/mentor.webp',
          'assets/home/continuar_examen.webp',
          if (art != null && showChar) art.asset,
        ],
        child: Stack(fit: StackFit.expand, children: [
        HomeBackdrop(time: homeTimeFor(t)),
        if (showChar)
          Positioned(
            right: 0,
            bottom: wide ? 0 : null,
            width: charW,
            top: wide ? 70 : 56,
            height: wide ? null : 440,
            child: _CharacterLayer(spec: spec, art: art, bubble: bubble),
          ),
        Positioned.fill(
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(sidePad, phone ? 56 : 64, wide && showChar ? charW * 0.72 : sidePad, 96),
              child: content,
            ),
          ),
        ),
        // La barra superior va encima del contenido para recibir los toques.
        Positioned(
          top: phone ? 6 : 14,
          right: phone ? 8 : 20,
          left: phone ? 8 : w * 0.42,
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            const SyncBadge(),
            const SizedBox(width: 8),
            Flexible(child: PlayerStatusBar(compact: !wide)),
          ]),
        ),
      ]));
    });
  }
}

// ------------------------------------------------------------ personaje

/// Alto fijo de la burbuja: el personaje no cambia de tamaño ni de sitio
/// aunque la frase sea corta o larga.
const _bubbleSlot = 104.0;

/// Personaje activo de pie y su burbuja. Es solo decoración: no recibe
/// toques ni foco; el texto de la burbuja sí se lee con lector de pantalla.
/// Al cambiar de personaje, imagen y burbuja se funden juntas en la misma caja.
class _CharacterLayer extends StatelessWidget {
  const _CharacterLayer({required this.spec, required this.art, required this.bubble});

  final CompanionSpec spec;
  final HomeArt? art;
  final String bubble;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    // Con arte de cuerpo completo, se ajusta a la caja sin deformarse; sin él
    // (personajes aún sin imagen propia), su retrato se reduce a la misma caja.
    final Widget figure = art != null
        ? Image.asset(art!.asset, fit: BoxFit.contain, alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium, frameBuilder: homeFadeIn)
        : FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            child: CompanionPortrait(spec: spec, expression: CompanionExpression.welcome, size: 220),
          );
    return ExcludeFocus(
      child: IgnorePointer(
        child: AnimatedSwitcher(
          duration: MotionScope.duration(context, const Duration(milliseconds: 320)),
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.expand,
            alignment: Alignment.bottomCenter,
            children: [...previous, ?current],
          ),
          child: Column(
            key: ValueKey('home-character-${spec.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _bubbleSlot,
                child: Semantics(
                  label: '${spec.name} dice: $bubble',
                  child: ExcludeSemantics(
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: BeveledPanel(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          borderColor: c.gold,
                          child: Text(
                            bubble,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.text, fontSize: 13.5, height: 1.3, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(child: ExcludeSemantics(child: figure)),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ cabecera

class _Greeting extends StatelessWidget {
  const _Greeting({required this.now, required this.name, required this.spec});

  final DateTime now;
  final String name;
  final CompanionSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    const shadow = [Shadow(color: Colors.black, blurRadius: 14)];
    final phrase = spec.motto ?? homeFallbackPhrase;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${homeGreeting(now)}, ', style: const TextStyle(color: DistrictPalette.ivory)),
          TextSpan(text: name, style: TextStyle(color: c.gold)),
        ]),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: displayFont(size: 34, weight: 800, spacing: 0.5).copyWith(shadows: shadow),
      ),
      const SizedBox(height: 6),
      // Alto fijo: cambiar de personaje no mueve lo que hay debajo.
      SizedBox(
        height: 62,
        child: AnimatedSwitcher(
          duration: MotionScope.duration(context, const Duration(milliseconds: 320)),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topLeft,
            children: [...previous, ?current],
          ),
          child: Column(
            key: ValueKey('home-phrase-${spec.id}'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '«$phrase»',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: DistrictPalette.ivory.withValues(alpha: 0.92),
                  fontSize: 14.5,
                  fontStyle: FontStyle.italic,
                  shadows: shadow,
                ),
              ),
              Text('— ${spec.name}', style: TextStyle(color: c.gold, fontSize: 12.5, fontWeight: FontWeight.w700, shadows: shadow)),
            ],
          ),
        ),
      ),
    ]);
  }
}

class _MainActions extends ConsumerWidget {
  const _MainActions({required this.dueNow, required this.onStudy, this.stacked = false});

  final int dueNow;
  final VoidCallback onStudy;

  /// Teléfono: los dos botones principales a todo el ancho, uno bajo otro.
  final bool stacked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastSessionProvider).value;
    GlowButton study(bool fill) => GlowButton(
          label: 'ESTUDIAR AHORA',
          icon: Icons.play_arrow_rounded,
          variant: GlowVariant.gold,
          expand: fill,
          height: 56,
          tooltip: dueNow == 0 ? 'Todo al día: elige cómo seguir estudiando' : '$dueNow tarjetas para hoy',
          onPressed: onStudy,
        );
    GlowButton survival(bool fill) => GlowButton(
          label: 'MODO SUPERVIVENCIA',
          icon: Icons.local_fire_department_rounded,
          variant: GlowVariant.crimson,
          expand: fill,
          height: 56,
          tooltip: 'Elige dificultad y entra a la Arena (FSRS no cambia)',
          onPressed: () => context.push('/supervivencia'),
        );
    // Los dos botones miden lo mismo y llevan su contenido centrado:
    // lado a lado si caben, y si no, uno bajo otro con el mismo ancho.
    final buttons = LayoutBuilder(builder: (context, box) {
      const gap = 14.0;
      const minEach = 320.0;
      if (stacked) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          study(true),
          const SizedBox(height: 10),
          survival(true),
        ]);
      }
      if (box.maxWidth >= minEach * 2 + gap) {
        final each = ((box.maxWidth - gap) / 2).clamp(minEach, 340.0);
        return Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: each, child: study(true)),
          const SizedBox(width: gap),
          SizedBox(width: each, child: survival(true)),
        ]);
      }
      final each = box.maxWidth.clamp(0.0, 360.0);
      return Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: each,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            study(true),
            const SizedBox(height: 10),
            survival(true),
          ]),
        ),
      );
    });
    return Column(crossAxisAlignment: stacked ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
      buttons,
      if (last != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: DistrictColors.of(context).gold),
              onPressed: () => context.push(last.location),
              icon: const Icon(Icons.history_rounded, size: 18),
              label: Text('Continuar donde lo dejaste: ${last.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------ métricas

class _MetricsStrip extends StatelessWidget {
  const _MetricsStrip({required this.summary, required this.prefs, this.compact = false});

  final HomeSummary summary;
  final StudyPreferences prefs;

  /// Tableta y teléfono: tres indicadores por fila en lugar de una sola fila.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final q = QueueColors.of(context);
    final s = summary;
    final today = s.stats.today;
    final goal = prefs.newPerDay + prefs.reviewsPerDay;
    final streak = s.stats.currentStreak;
    final cells = <_MetricCell>[
      _MetricCell(Icons.fiber_new_rounded, q.newCard, '${s.due.newCount}', 'Nuevas'),
      _MetricCell(Icons.auto_stories_rounded, q.learning, '${s.due.learning}', 'Aprendiendo'),
      _MetricCell(Icons.autorenew_rounded, q.review, '${s.due.review}', 'Repasos'),
      _MetricCell(Icons.local_fire_department_rounded, DistrictPalette.fire, '$streak ${streak == 1 ? 'día' : 'días'}', 'Racha'),
      _MetricCell(Icons.timer_rounded, const Color(0xFF9A7FD1), Fmt.minutes(today.durationMs), 'Estudio'),
      _MetricCell(Icons.flag_rounded, DistrictPalette.gold, '${today.reviews} / $goal', 'Meta diaria'),
    ];
    return BeveledPanel(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: compact
          ? LayoutBuilder(builder: (context, box) {
              final cellW = (box.maxWidth - 16) / 3;
              return Wrap(
                spacing: 8,
                runSpacing: 12,
                children: [for (final cell in cells) SizedBox(width: cellW, child: cell)],
              );
            })
          : Row(children: [for (final cell in cells) Expanded(child: cell)]),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell(this.icon, this.color, this.value, this.label);

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 8),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: displayFont(size: 17, weight: 800, color: c.text)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 11.5)),
          ]),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------ paneles

Widget _panelTitle(BuildContext context, String text, {IconData? icon, Widget? trailing}) {
  final c = DistrictColors.of(context);
  return Row(children: [
    if (icon != null) ...[Icon(icon, color: c.gold, size: 20), const SizedBox(width: 8)],
    Expanded(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: displayFont(size: 15, weight: 700, color: c.gold, spacing: 1.2),
      ),
    ),
    ?trailing,
  ]);
}

/// Próximo examen: el primero cuya fecha no ha pasado. Sin examen, un
/// estado vacío con el acceso para crear el plan.
class _NextExamPanel extends ConsumerWidget {
  const _NextExamPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final plans = ref.watch(examPlansProvider).value;
    ExamPlan? plan;
    for (final p in plans ?? const <ExamPlan>[]) {
      if (p.daysLeft >= 0) {
        plan = p;
        break;
      }
    }
    final body = plan == null
        ? _noExam(context, c, loading: plans == null)
        : _examBody(context, ref, c, plan);
    return BeveledPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _panelTitle(context, 'Próximo examen', icon: Icons.event_note_rounded),
        const SizedBox(height: 10),
        body,
      ]),
    );
  }

  Widget _noExam(BuildContext context, DistrictColors c, {required bool loading}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        loading ? 'Buscando tus exámenes…' : 'No tienes un examen próximo. Crea un plan para ver aquí el conteo y tus tareas de hoy.',
        style: TextStyle(color: c.muted, fontSize: 13),
      ),
      if (!loading) ...[
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(onPressed: () => context.go('/examenes'), child: const Text('Ver plan')),
        ),
      ],
    ]);
  }

  Widget _examBody(BuildContext context, WidgetRef ref, DistrictColors c, ExamPlan plan) {
    final e = plan.exam;
    final f = plan.facts;
    final study = plan.task(ExamTaskKind.learnNew) ?? plan.task(ExamTaskKind.review);
    final studyPending =
        (plan.task(ExamTaskKind.learnNew)?.remaining ?? 0) + (plan.task(ExamTaskKind.review)?.remaining ?? 0);
    final practice = plan.task(ExamTaskKind.practice);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(e.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayFont(size: 20, color: c.text)),
      const SizedBox(height: 2),
      Text('${examDateLabel(e.date)} · ${daysLeftLabel(plan.daysLeft)}', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700, fontSize: 13)),
      const SizedBox(height: 8),
      if (f.total == 0)
        Text('Este examen no tiene tarjetas: edítalo y elige mazos o etiquetas con tarjetas.', style: TextStyle(color: c.fire, fontSize: 12.5))
      else ...[
        Wrap(spacing: 14, runSpacing: 4, children: [
          Text('Temario: ${f.total} · vistas ${(f.coverage * 100).round()} %', style: TextStyle(color: c.muted, fontSize: 12.5)),
          if (f.recallNow != null)
            Text('Recuerdo estimado: ${(f.recallNow! * 100).round()} %', style: TextStyle(color: c.muted, fontSize: 12.5)),
          Text(
            plan.tasks.isEmpty ? 'Hoy: nada pendiente' : 'Hoy: ~${plan.estimatedMinutes} min de ${e.minutesPerDay}',
            style: TextStyle(color: plan.fitsBudget ? c.muted : c.fire, fontSize: 12.5),
          ),
        ]),
        if (!plan.fitsBudget) ...[
          const SizedBox(height: 6),
          Text(
            'Con ${e.minutesPerDay} min al día no alcanza: hoy harían falta unos ${plan.estimatedMinutes} min.',
            style: const TextStyle(color: DistrictPalette.crimson, fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ],
        if (plan.unseenWarning > 0) ...[
          const SizedBox(height: 6),
          Text('Quedan ${plan.unseenWarning} tarjetas sin ver.', style: TextStyle(color: c.fire, fontSize: 12.5)),
        ],
        for (final t in plan.tasks) ...[
          const SizedBox(height: 8),
          _TaskLine(task: t),
        ],
        if (plan.tasks.isNotEmpty && plan.allDone) ...[
          const SizedBox(height: 8),
          Text('Plan de hoy completado.', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
        ],
      ],
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (study != null && studyPending > 0)
          FilledButton(
            onPressed: () => context.push(studyLocation(const [], examId: e.id)),
            child: const Text('Estudiar para el examen'),
          ),
        if (practice != null && !practice.done)
          OutlinedButton(
            onPressed: () => startExamPractice(context, ref, plan),
            child: const Text('Practicar puntos débiles'),
          ),
        TextButton(onPressed: () => context.go('/examenes'), child: const Text('Ver plan')),
      ]),
    ]);
  }
}

class _TaskLine extends StatelessWidget {
  const _TaskLine({required this.task});

  final ExamTask task;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Row(children: [
      Icon(task.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 16, color: task.done ? c.gold : c.muted),
      const SizedBox(width: 8),
      Expanded(child: Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text, fontSize: 12.5))),
      const SizedBox(width: 8),
      SizedBox(
        width: 70,
        child: AnimatedBar(value: task.fraction, color: c.gold, height: 5, semanticsLabel: 'Progreso de ${task.title}'),
      ),
      const SizedBox(width: 8),
      Text('${task.progress}/${task.target}', style: TextStyle(color: c.muted, fontSize: 12)),
    ]);
  }
}

/// Mis mazos: los dos primeros mazos raíz, en el orden actual del Inicio.
class _DecksPanel extends ConsumerWidget {
  const _DecksPanel({required this.decks});

  final List<DeckOverview> decks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    final roots = decks.where((d) => d.node.depth == 0).take(2).toList();
    return BeveledPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _panelTitle(
          context,
          'Mis mazos',
          icon: Icons.style_rounded,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(onPressed: () => context.push('/mapa'), child: const Text('Mapa')),
            TextButton(onPressed: () => context.go('/mazos'), child: const Text('Ver todos')),
          ]),
        ),
        const SizedBox(height: 6),
        if (roots.isEmpty)
          Text('Aún no tienes mazos. Crea el primero desde «Ver todos».', style: TextStyle(color: c.muted, fontSize: 13))
        else
          for (final d in roots) _DeckRow(overview: d, subject: visuals.subjectFor(d.node.deck.id, d.node.deck.name)),
      ]),
    );
  }
}

class _DeckRow extends ConsumerWidget {
  const _DeckRow({required this.overview, required this.subject});

  final DeckOverview overview;
  final DeckSubject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final d = overview.node.deck;
    final counts = overview.counts;
    final pct = (overview.progress * 100).round();
    void study() => counts.dueTotal > 0
        ? context.push('/estudiar?deck=${Uri.encodeQueryComponent(d.id)}')
        : showExtraStudySheet(context, ref, deckIds: [d.id]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SubjectBadge(subject: subject, size: 38),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text, fontWeight: FontWeight.w800, fontSize: 14)),
            Text(
              '${counts.total} tarjetas · ${counts.dueTotal} para hoy',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.muted, fontSize: 11.5),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: AnimatedBar(value: overview.progress, color: c.gold, height: 5, semanticsLabel: 'Progreso de ${d.name}')),
              const SizedBox(width: 8),
              Text('$pct %', style: TextStyle(color: c.text, fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: counts.dueTotal == 0 ? 'Seguir estudiando ${d.name}' : 'Estudiar ${d.name}',
          onPressed: study,
          icon: Icon(Icons.play_circle_outline_rounded, color: counts.dueTotal > 0 ? c.fire : c.muted),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opciones de ${d.name}',
          onSelected: (v) => runDeckAction(context, ref, overview, v),
          itemBuilder: (_) => deckMenuEntries(d),
        ),
      ]),
    );
  }
}

/// Misiones de hoy (las reales; se completan solas con el estudio).
class _MissionsPanel extends ConsumerWidget {
  const _MissionsPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final m = ref.watch(missionsProvider).value;
    final missions = m?.missions ?? const <Mission>[];
    return BeveledPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _panelTitle(
          context,
          'Misiones de hoy',
          icon: Icons.flag_circle_rounded,
          trailing: m == null || missions.isEmpty
              ? null
              : Text('${m.completed}/${missions.length}', style: TextStyle(color: c.gold, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 8),
        if (m == null)
          Text('Calculando misiones…', style: TextStyle(color: c.muted, fontSize: 13))
        else if (missions.isEmpty)
          Text('Hoy no hay misiones: descansar también cuenta.', style: TextStyle(color: c.muted, fontSize: 13))
        else
          for (final mission in missions.take(3)) _MissionLine(mission: mission),
      ]),
    );
  }
}

class _MissionLine extends ConsumerWidget {
  const _MissionLine({required this.mission});

  final Mission mission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final done = mission.done;
    return InkWell(
      onTap: done ? null : () => startMission(context, ref, mission),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 18, color: done ? c.gold : c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mission.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: done ? c.muted : c.text, fontSize: 13, decoration: done ? TextDecoration.lineThrough : null),
            ),
          ),
          const SizedBox(width: 8),
          Text(done ? 'Hecha' : '${mission.progress}/${mission.target}', style: TextStyle(color: done ? c.gold : c.muted, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ medallones

class _MedallionRow extends ConsumerWidget {
  const _MedallionRow({this.wrap = false});

  /// Tableta y teléfono: los medallones se acomodan en cuadrícula.
  final bool wrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openExamsProvider);
    final sessions = open.value;
    final first = (sessions == null || sessions.isEmpty) ? null : sessions.first;
    final items = <Widget>[
      MedallionButton(
        asset: 'assets/home/campamento.webp',
        label: 'Campamento',
        size: 104,
        onPressed: () => context.push('/campamento'),
      ),
      MedallionButton(
        asset: 'assets/home/simulador_clinico.webp',
        label: 'Simulador clínico',
        size: 104,
        onPressed: () => context.push('/simulador'),
      ),
      MedallionButton(
        asset: 'assets/home/mentor.webp',
        label: 'Mentor',
        size: 104,
        onPressed: () => context.push('/mentor'),
      ),
      MedallionButton(
        asset: 'assets/home/continuar_examen.webp',
        label: 'Continuar examen',
        size: 104,
        onPressed: first == null ? null : () => context.push('/evaluacion/examen/${first.id}'),
        disabledReason: sessions == null ? 'Buscando…' : 'No hay examen en curso',
      ),
    ];
    if (wrap) {
      // Tableta: una fila de cuatro. Teléfono: cuadrícula de 2 × 2.
      return LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 580) {
          return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items);
        }
        return Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items.sublist(0, 2)),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items.sublist(2)),
        ]);
      });
    }
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items);
  }
}

class _QuickSession extends StatelessWidget {
  const _QuickSession({required this.onQuick, this.oneRow = false});

  final ValueChanged<int> onQuick;

  /// Tableta y teléfono: los cuatro tamaños en una sola fila.
  final bool oneRow;

  @override
  Widget build(BuildContext context) {
    Widget cell(int m) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: OutlinedButton(
              onPressed: () => onQuick(m),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12)),
              child: Text('$m min'),
            ),
          ),
        );
    return BeveledPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _panelTitle(context, 'Sesión rápida', icon: Icons.bolt_rounded),
        const SizedBox(height: 8),
        if (oneRow)
          Row(children: [cell(5), cell(10), cell(15), cell(25)])
        else ...[
          Row(children: [cell(5), cell(10)]),
          Row(children: [cell(15), cell(25)]),
        ],
      ]),
    );
  }
}
