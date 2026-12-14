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
      final charW = !showChar ? 0.0 : (wide ? (w * 0.30).clamp(260.0, 480.0) : 210.0);
      final sidePad = phone ? 12.0 : 24.0;

      final greeting = _Greeting(now: t, name: look.tributeName, spec: spec, size: phone ? 28 : (wide ? (w >= 1180 ? 46 : 38) : 34));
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
      final bottom = _BottomStrip(onQuick: onQuick, wide: wide);

      final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // En tableta, la cabecera deja libre el lado del personaje.
        Padding(
          padding: EdgeInsets.only(right: !wide && showChar ? charW - 24 : 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            greeting,
            const SizedBox(height: 12),
            actions,
          ]),
        ),
        const LevelUpBanner(),
        const SizedBox(height: 12),
        metrics,
        const SizedBox(height: 12),
        panels,
        const SizedBox(height: 12),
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
            top: wide ? 60 : 56,
            height: wide ? null : 440,
            child: _CharacterLayer(spec: spec, art: art, bubble: bubble),
          ),
        Positioned.fill(
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(sidePad, phone ? 56 : (wide ? 56 : 64), wide && showChar ? charW * 0.72 : sidePad, wide ? 28 : 96),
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

/// Alto fijo del globo: el personaje no cambia de tamaño ni de sitio
/// aunque la frase sea corta o larga.
const _bubbleSlot = 150.0;

/// Personaje activo de pie y su globo de diálogo. Es solo decoración: no
/// recibe toques ni foco; el texto del globo sí se lee con lector de pantalla.
/// Al cambiar de personaje, imagen y globo se funden juntos en la misma caja.
class _CharacterLayer extends StatelessWidget {
  const _CharacterLayer({required this.spec, required this.art, required this.bubble});

  final CompanionSpec spec;
  final HomeArt? art;
  final String bubble;

  @override
  Widget build(BuildContext context) {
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
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: HomeSpeechBubble(text: bubble),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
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
  const _Greeting({required this.now, required this.name, required this.spec, this.size = 34});

  final DateTime now;
  final String name;
  final CompanionSpec spec;

  /// Tamaño del saludo: grande en escritorio, más chico en tableta y teléfono.
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    const shadow = [Shadow(color: Colors.black, blurRadius: 16)];
    final phrase = spec.motto ?? homeFallbackPhrase;
    final quoteSize = size >= 40 ? 23.0 : (size >= 34 ? 21.0 : 19.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${homeGreeting(now)}, ', style: const TextStyle(color: DistrictPalette.ivory)),
          TextSpan(text: name, style: TextStyle(color: c.gold)),
        ]),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: displayFont(size: size, weight: 800, spacing: 0.6).copyWith(shadows: shadow),
      ),
      const SizedBox(height: 8),
      // Alto fijo: cambiar de personaje no mueve lo que hay debajo.
      SizedBox(
        height: quoteSize * 2.5 + 30,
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
                style: serifFont(
                  size: quoteSize,
                  weight: 600,
                  italic: true,
                  color: DistrictPalette.ivory.withValues(alpha: 0.95),
                ).copyWith(shadows: shadow),
              ),
              const SizedBox(height: 2),
              Text('— ${spec.name}', style: TextStyle(color: c.gold, fontSize: 13.5, fontWeight: FontWeight.w700, shadows: shadow)),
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
          height: 60,
          tooltip: dueNow == 0 ? 'Todo al día: elige cómo seguir estudiando' : '$dueNow tarjetas para hoy',
          onPressed: onStudy,
        );
    GlowButton survival(bool fill) => GlowButton(
          label: 'MODO SUPERVIVENCIA',
          icon: Icons.local_fire_department_rounded,
          variant: GlowVariant.crimson,
          expand: fill,
          height: 60,
          tooltip: 'Elige dificultad y entra a la Arena (FSRS no cambia)',
          onPressed: () => context.push('/supervivencia'),
        );
    // Los dos botones miden lo mismo y llevan su contenido centrado:
    // lado a lado si caben, y si no, uno bajo otro con el mismo ancho.
    final buttons = LayoutBuilder(builder: (context, box) {
      const gap = 16.0;
      const minEach = 320.0;
      if (stacked) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          study(true),
          const SizedBox(height: 10),
          survival(true),
        ]);
      }
      if (box.maxWidth >= minEach * 2 + gap) {
        final each = ((box.maxWidth - gap) / 2).clamp(minEach, 380.0);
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

/// Barra de seis indicadores: iconos dorados grandes, cifra grande y la
/// etiqueta debajo, separados por filetes finos.
class _MetricsStrip extends StatelessWidget {
  const _MetricsStrip({required this.summary, required this.prefs, this.compact = false});

  final HomeSummary summary;
  final StudyPreferences prefs;

  /// Tableta y teléfono: tres indicadores por fila en lugar de una sola fila.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final today = s.stats.today;
    final goal = prefs.newPerDay + prefs.reviewsPerDay;
    final streak = s.stats.currentStreak;
    final cells = <_MetricCell>[
      _MetricCell(Icons.style_outlined, '${s.due.newCount}', 'Nuevas'),
      _MetricCell(Icons.auto_stories_outlined, '${s.due.learning}', 'Aprendiendo'),
      _MetricCell(Icons.autorenew_rounded, '${s.due.review}', 'Repasos'),
      _MetricCell(Icons.local_fire_department_outlined, '$streak ${streak == 1 ? 'día' : 'días'}', 'Racha'),
      _MetricCell(Icons.hourglass_empty_rounded, Fmt.minutes(today.durationMs), 'Estudio'),
      _MetricCell(Icons.flag_outlined, '${today.reviews} / $goal', 'Meta diaria'),
    ];
    return BeveledPanel(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 6, vertical: compact ? 12 : 12),
      child: compact
          ? LayoutBuilder(builder: (context, box) {
              final cellW = (box.maxWidth - 16) / 3;
              return Wrap(
                spacing: 8,
                runSpacing: 12,
                children: [for (final cell in cells) SizedBox(width: cellW, child: cell)],
              );
            })
          : Row(children: [
              for (var i = 0; i < cells.length; i++) ...[
                if (i > 0) const _VDivider(height: 46),
                Expanded(child: cells[i]),
              ],
            ]),
    );
  }
}

/// Filete vertical fino y dorado entre elementos de una misma tira.
class _VDivider extends StatelessWidget {
  const _VDivider({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 1,
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [homeBronze.withValues(alpha: 0), homeBronze.withValues(alpha: 0.9), homeBronze.withValues(alpha: 0)],
            ),
          ),
        ),
      );
}

class _MetricCell extends StatelessWidget {
  const _MetricCell(this.icon, this.value, this.label);

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: c.gold, size: 30),
        const SizedBox(width: 10),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, maxLines: 1, style: displayFont(size: 24, weight: 800, color: c.text, spacing: 0.4)),
            ),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12.5)),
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
    if (icon != null) ...[Icon(icon, color: c.gold, size: 22), const SizedBox(width: 9)],
    Expanded(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: displayFont(size: 17, weight: 700, color: c.gold, spacing: 1.4),
      ),
    ),
    ?trailing,
  ]);
}

/// Primera letra en mayúscula («faltan 2 días» → «Faltan 2 días»).
String _cap(String t) => t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';

/// Próximo examen: el primero cuya fecha no ha pasado. Sin examen, un
/// estado vacío con el acceso para crear el plan.
class _NextExamPanel extends ConsumerWidget {
  const _NextExamPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final plans = ref.watch(examPlansProvider).value;
    final visuals = ref.watch(deckVisualsProvider).value ?? const DeckVisuals();
    ExamPlan? plan;
    for (final p in plans ?? const <ExamPlan>[]) {
      if (p.daysLeft >= 0) {
        plan = p;
        break;
      }
    }
    final body = plan == null
        ? _noExam(context, c, loading: plans == null)
        : _examBody(context, ref, c, plan, visuals.subjectFor('', plan.exam.subject));
    return BeveledPanel(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _panelTitle(context, 'Próximo examen', icon: Icons.event_note_rounded),
        const SizedBox(height: 12),
        body,
      ]),
    );
  }

  Widget _noExam(BuildContext context, DistrictColors c, {required bool loading}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        loading ? 'Buscando tus exámenes…' : 'No tienes un examen próximo. Crea un plan para ver aquí el conteo y tus tareas de hoy.',
        style: TextStyle(color: c.muted, fontSize: 14, height: 1.35),
      ),
      if (!loading) ...[
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(onPressed: () => context.go('/examenes'), child: const Text('Ver plan')),
        ),
      ],
    ]);
  }

  Widget _examBody(BuildContext context, WidgetRef ref, DistrictColors c, ExamPlan plan, DeckSubject subject) {
    final e = plan.exam;
    final f = plan.facts;
    final study = plan.task(ExamTaskKind.learnNew) ?? plan.task(ExamTaskKind.review);
    final studyPending =
        (plan.task(ExamTaskKind.learnNew)?.remaining ?? 0) + (plan.task(ExamTaskKind.review)?.remaining ?? 0);
    final practice = plan.task(ExamTaskKind.practice);
    final stats = <_ExamStat>[
      _ExamStat('Temario', '${f.total} tarjetas'),
      _ExamStat('Vistas', '${(f.coverage * 100).round()} %'),
      _ExamStat('Recuerdo estimado', f.recallNow == null ? '—' : '${(f.recallNow! * 100).round()} %'),
      _ExamStat('Hoy', plan.tasks.isEmpty ? 'nada pendiente' : '~${plan.estimatedMinutes} min de ${e.minutesPerDay}',
          alert: plan.tasks.isNotEmpty && !plan.fitsBudget),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SubjectBadge(subject: subject, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayFont(size: 22, color: c.text, spacing: 0.8)),
              const SizedBox(height: 6),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: _DateChip(label: examDateLabel(e.date))),
              ]),
            ]),
          ),
          const SizedBox(width: 10),
          // Nunca desborda: si no cabe, la etiqueta se reduce.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.34),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                _cap(daysLeftLabel(plan.daysLeft)),
                maxLines: 1,
                style: displayFont(size: 19, weight: 800, color: plan.daysLeft <= 3 ? c.fire : c.gold, spacing: 0.6),
              ),
            ),
          ),
        ]);
      }),
      const SizedBox(height: 14),
      if (f.total == 0)
        Text('Este examen no tiene tarjetas: edítalo y elige mazos o etiquetas con tarjetas.', style: TextStyle(color: c.fire, fontSize: 13.5))
      else ...[
        LayoutBuilder(builder: (context, box) {
          final perRow = box.maxWidth >= 430 ? 4 : 2;
          final each = box.maxWidth / perRow;
          return Wrap(runSpacing: 10, children: [for (final st in stats) SizedBox(width: each, child: st)]);
        }),
        if (!plan.fitsBudget && plan.tasks.isNotEmpty) ...[
          const SizedBox(height: 12),
          _WarningBanner(
            text: 'Con ${e.minutesPerDay} min al día no alcanza: hoy harían falta unos ${plan.estimatedMinutes} min.',
          ),
        ],
        if (plan.unseenWarning > 0) ...[
          const SizedBox(height: 8),
          Text('Quedan ${plan.unseenWarning} tarjetas sin ver.', style: TextStyle(color: c.fire, fontSize: 13)),
        ],
        for (final t in plan.tasks) ...[
          const SizedBox(height: 10),
          _TaskLine(task: t),
        ],
        if (plan.tasks.isNotEmpty && plan.allDone) ...[
          const SizedBox(height: 10),
          Text('Plan de hoy completado.', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
        ],
      ],
      const SizedBox(height: 16),
      Wrap(spacing: 10, runSpacing: 8, children: [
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

class _DateChip extends StatelessWidget {
  const _DateChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.white.withValues(alpha: 0.06),
        border: Border.all(color: homeBronze.withValues(alpha: 0.8)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.calendar_month_outlined, size: 15, color: c.gold),
        const SizedBox(width: 6),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text, fontSize: 13, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class _ExamStat extends StatelessWidget {
  const _ExamStat(this.label, this.value, {this.alert = false});

  final String label;
  final String value;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: alert ? const Color(0xFFFF8A80) : c.text, fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ]),
    );
  }
}

/// Aviso rojo: el tiempo diario del examen no alcanza.
class _WarningBanner extends StatelessWidget {
  const _WarningBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: DistrictPalette.crimson.withValues(alpha: 0.22),
        border: Border.all(color: DistrictPalette.crimson.withValues(alpha: 0.9)),
      ),
      child: Row(children: [
        const Icon(Icons.warning_amber_rounded, size: 20, color: Color(0xFFFF8A80)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 13, fontWeight: FontWeight.w700, height: 1.3)),
        ),
      ]),
    );
  }
}

class _TaskLine extends StatelessWidget {
  const _TaskLine({required this.task});

  final ExamTask task;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Row(children: [
      Icon(task.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 18, color: task.done ? c.gold : c.muted),
      const SizedBox(width: 9),
      Expanded(flex: 5, child: Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.text, fontSize: 13.5))),
      const SizedBox(width: 8),
      Expanded(
        flex: 3,
        child: AnimatedBar(value: task.fraction, color: c.gold, height: 6, semanticsLabel: 'Progreso de ${task.title}'),
      ),
      const SizedBox(width: 8),
      Text('${task.progress}/${task.target}', style: TextStyle(color: c.muted, fontSize: 12.5)),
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
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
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
          Text('Aún no tienes mazos. Crea el primero desde «Ver todos».', style: TextStyle(color: c.muted, fontSize: 13.5))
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
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SubjectBadge(subject: subject, size: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: displayFont(size: 14.5, weight: 700, color: c.text, spacing: 0.8)),
            const SizedBox(height: 2),
            Text(
              '${counts.total} tarjetas · ${counts.dueTotal} para hoy',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            const SizedBox(height: 5),
            Row(children: [
              Expanded(child: AnimatedBar(value: overview.progress, color: c.gold, height: 6, semanticsLabel: 'Progreso de ${d.name}')),
              const SizedBox(width: 10),
              Text('$pct %', style: TextStyle(color: c.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: counts.dueTotal == 0 ? 'Seguir estudiando ${d.name}' : 'Estudiar ${d.name}',
          child: InkResponse(
            onTap: study,
            radius: 28,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: counts.dueTotal > 0 ? c.fire : homeBronze, width: 1.6),
              ),
              child: Icon(Icons.play_arrow_rounded, size: 24, color: counts.dueTotal > 0 ? c.fire : c.muted),
            ),
          ),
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
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _panelTitle(
          context,
          'Misiones de hoy',
          icon: Icons.flag_circle_rounded,
          trailing: m == null || missions.isEmpty
              ? null
              : Text('${m.completed}/${missions.length}', style: TextStyle(color: c.gold, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        const SizedBox(height: 8),
        if (m == null)
          Text('Calculando misiones…', style: TextStyle(color: c.muted, fontSize: 13.5))
        else if (missions.isEmpty)
          Text('Hoy no hay misiones: descansar también cuenta.', style: TextStyle(color: c.muted, fontSize: 13.5))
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
    final fraction = mission.target <= 0 ? 0.0 : (mission.progress / mission.target).clamp(0.0, 1.0);
    return InkWell(
      onTap: done ? null : () => startMission(context, ref, mission),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 19, color: done ? c.gold : c.muted),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                mission.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: done ? c.muted : c.text, fontSize: 14, decoration: done ? TextDecoration.lineThrough : null),
              ),
            ),
            const SizedBox(width: 8),
            Text(done ? 'Hecha' : '${mission.progress}/${mission.target}',
                style: TextStyle(color: done ? c.gold : c.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: AnimatedBar(value: fraction, color: c.gold, height: 5, semanticsLabel: 'Progreso de ${mission.title}'),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ medallones

/// Tira inferior: los cuatro medallones y la sesión rápida, en un solo
/// marco y separados por filetes. En tableta y teléfono se acomodan en
/// cuadrícula.
class _BottomStrip extends ConsumerWidget {
  const _BottomStrip({required this.onQuick, this.wide = true});

  final ValueChanged<int> onQuick;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openExamsProvider);
    final sessions = open.value;
    final first = (sessions == null || sessions.isEmpty) ? null : sessions.first;
    final double size = wide ? 108 : 104;
    final items = <Widget>[
      MedallionButton(
        asset: 'assets/home/campamento.webp',
        label: 'Campamento',
        size: size,
        onPressed: () => context.push('/campamento'),
      ),
      MedallionButton(
        asset: 'assets/home/simulador_clinico.webp',
        label: 'Simulador clínico',
        size: size,
        onPressed: () => context.push('/simulador'),
      ),
      MedallionButton(
        asset: 'assets/home/mentor.webp',
        label: 'Mentor',
        size: size,
        onPressed: () => context.push('/mentor'),
      ),
      MedallionButton(
        asset: 'assets/home/continuar_examen.webp',
        label: 'Continuar examen',
        size: size,
        onPressed: first == null ? null : () => context.push('/evaluacion/examen/${first.id}'),
        disabledReason: sessions == null ? 'Buscando…' : 'No hay examen en curso',
      ),
    ];
    if (wide) {
      return BeveledPanel(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          for (final item in items) ...[
            Expanded(child: Center(child: item)),
            const _VDivider(height: 136),
          ],
          SizedBox(width: 216, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _QuickSession(onQuick: onQuick))),
        ]),
      );
    }
    return BeveledPanel(
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(builder: (context, box) {
        final Widget grid;
        if (box.maxWidth >= 580) {
          grid = Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items);
        } else {
          grid = Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items.sublist(0, 2)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: items.sublist(2)),
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          grid,
          const SizedBox(height: 14),
          _QuickSession(onQuick: onQuick, oneRow: true),
        ]);
      }),
    );
  }
}

/// Sesión rápida: cuatro duraciones. Va dentro de la tira inferior.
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
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13)),
              child: Text('$m min'),
            ),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panelTitle(context, 'Sesión rápida', icon: Icons.bolt_rounded),
      const SizedBox(height: 10),
      if (oneRow)
        Row(children: [cell(5), cell(10), cell(15), cell(25)])
      else ...[
        Row(children: [cell(5), cell(10)]),
        Row(children: [cell(15), cell(25)]),
      ],
    ]);
  }
}
