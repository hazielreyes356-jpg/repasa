import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_voice.dart';
import '../district/components.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/motion.dart';
import '../evaluation/eval_providers.dart' show EvalSetupRequest;
import '../music/music_controller.dart';
import '../screens/extra_study.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';
import 'progress_providers.dart';

/// Mensajes del mentor al ascender (sin adulación ni presión).
const _mentorLines = [
  'El conocimiento que conservas es más importante que la velocidad con la que avanzas.',
  'Hoy resolviste algo que antes te resultaba difícil.',
  'Reconocer un error también forma parte de aprender.',
  'No basta con recordar el diagnóstico. Comprende por qué ocurre.',
  'Has comprendido el concepto. Ahora aplícalo.',
];

String _fmt(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

// ------------------------------------------------------------------ rango

/// Tarjeta de rango: nivel, rango, XP y reglas transparentes de la XP.
class RankCard extends ConsumerWidget {
  const RankCard({super.key, required this.progression});

  final Progression progression;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = progression;
    final c = DistrictColors.of(context);
    return GlassPanel(
      padding: const EdgeInsets.all(20),
      child: Wrap(spacing: 24, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 120,
          height: 120,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: p.levelFraction),
            duration: MotionScope.duration(context, const Duration(milliseconds: 1200)),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CustomPaint(
              painter: RankRingPainter(v, c.gold, c.crimson),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('NIVEL', style: displayFont(size: 12, color: c.muted)),
                  Text('${p.level}', style: displayFont(size: 38, weight: 900, color: c.gold)),
                ]),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(p.rankName, style: displayFont(size: 24, color: c.text)),
            Text('Rango ${p.rankTier + 1} de ${RankTable.startLevels.length} · '
                '${p.ranks.levelsLabel(p.rankTier)}',
                style: TextStyle(fontSize: 12.5, color: c.muted)),
            const SizedBox(height: 6),
            CountUpText(p.totalXp,
                suffix: ' XP en total', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.gold)),
            Text(
              p.isMaxLevel
                  ? 'Hoy +${p.todayXp} XP · nivel máximo alcanzado'
                  : 'Hoy +${p.todayXp} XP · ${_fmt(p.levelXp)}/${_fmt(p.nextLevelXp)} para el nivel ${p.level + 1}',
              style: TextStyle(color: c.muted),
            ),
            const SizedBox(height: 10),
            AnimatedBar(value: p.levelFraction, color: c.gold, height: 8, semanticsLabel: 'Progreso al siguiente nivel'),
            const SizedBox(height: 10),
            Text(
              'El nivel es del juego: no mide ni acredita dominio médico. '
              'Tu dominio real está en los atributos.',
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              TextButton.icon(
                onPressed: () => showXpRulesDialog(context, p),
                icon: const Icon(Icons.info_outline_rounded),
                label: const Text('¿Cómo se gana la XP?'),
              ),
              TextButton.icon(
                onPressed: () => showRankNamesDialog(context, ref, p.ranks),
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Nombres de rangos'),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class RankRingPainter extends CustomPainter {
  RankRingPainter(this.v, this.a, this.b);
  final double v;
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    canvas.drawArc(
        r,
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9);
    canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * v.clamp(0.0, 1.0),
        false,
        Paint()
          ..shader = SweepGradient(colors: [b, a, b]).createShader(r)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 9);
  }

  @override
  bool shouldRepaint(RankRingPainter old) => old.v != v || old.a != a || old.b != b;
}

/// Reglas de XP y desglose (hoy y en total), tal como se calculan.
Future<void> showXpRulesDialog(BuildContext context, Progression p) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cómo se gana la XP'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text(
                'La XP se calcula a partir de tu historial real: repetir una tarjeta el mismo día, '
                'deshacer, abandonar o sincronizar nunca la duplica. Ninguna recompensa cambia '
                'tus intervalos de FSRS.',
              ),
              const SizedBox(height: 12),
              for (final s in XpSource.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(s.rule, style: const TextStyle(fontSize: 12.5)),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    Text('hoy ${p.today[s] ?? 0}\ntotal ${_fmt(p.total[s] ?? 0)}',
                        textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5)),
                  ]),
                ),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );

/// Editar los nombres de los 8 rangos (vacío = nombre predeterminado).
Future<void> showRankNamesDialog(BuildContext context, WidgetRef ref, RankTable current) async {
  final controllers = [
    for (var i = 0; i < RankTable.defaultNames.length; i++) TextEditingController(text: current.nameOfTier(i)),
  ];
  final save = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Nombres de los rangos'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Son títulos del juego, no acreditaciones profesionales.'),
            const SizedBox(height: 8),
            for (var i = 0; i < controllers.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: controllers[i],
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: const RankTable().levelsLabel(i),
                    hintText: RankTable.defaultNames[i],
                    counterText: '',
                  ),
                ),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            for (var i = 0; i < controllers.length; i++) {
              controllers[i].text = RankTable.defaultNames[i];
            }
          },
          child: const Text('Restablecer'),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
      ],
    ),
  );
  if (save == true) {
    await ref
        .read(databaseProvider)
        .progression
        .saveRanks(RankTable([for (final c in controllers) c.text.trim()]));
  }
  for (final c in controllers) {
    c.dispose();
  }
}

// --------------------------------------------------------------- ascenso

/// Aviso de ascenso de nivel (con sonido y un mensaje del mentor). Aparece
/// una vez por nivel nuevo, fuera de las tarjetas: nunca interrumpe una
/// respuesta. La primera vez solo guarda el nivel actual.
class LevelUpBanner extends ConsumerStatefulWidget {
  const LevelUpBanner({super.key});

  static const seenKey = 'progress_seen';

  @override
  ConsumerState<LevelUpBanner> createState() => _LevelUpBannerState();
}

class _LevelUpBannerState extends ConsumerState<LevelUpBanner> {
  int? _seen;
  bool _loading = false;
  int _soundFor = 0;

  Future<void> _load(int current) async {
    if (_loading) return;
    _loading = true;
    final settings = ref.read(databaseProvider).settings;
    final stored = await settings.getJson(LevelUpBanner.seenKey);
    final level = stored?['level'];
    if (level is num) {
      if (mounted) setState(() => _seen = level.toInt());
    } else {
      await settings.setJson(LevelUpBanner.seenKey, {'level': current});
      if (mounted) setState(() => _seen = current);
    }
  }

  Future<void> _dismiss(int current) async {
    setState(() => _seen = current);
    await ref.read(databaseProvider).settings.setJson(LevelUpBanner.seenKey, {'level': current});
  }

  @override
  Widget build(BuildContext context) {
    if (!personalizationOf(ref).showGameElements) return const SizedBox.shrink();
    final p = ref.watch(progressionProvider).value;
    if (p == null) return const SizedBox.shrink();
    if (_seen == null) {
      unawaited(_load(p.level));
      return const SizedBox.shrink();
    }
    if (p.level <= _seen!) return const SizedBox.shrink();
    if (_soundFor != p.level) {
      _soundFor = p.level;
      unawaited(ref.read(sfxProvider).play(GameSfx.unlock));
    }
    final c = DistrictColors.of(context);
    final rankChanged = p.ranks.tierFor(_seen!) != p.rankTier;
    // Con voz propia, su frase del rango nuevo (por nivel del rango, no por
    // nombre) o de la subida de nivel; si no hay una, el mensaje de siempre.
    final spec = ref.watch(companionProvider);
    final voice = voiceOf(spec);
    final rankLine = rankChanged ? voice?.rank(p.rankTier) : voice?.levelUp(p.level);
    // Hito (p. ej. el nivel máximo): una frase más.
    final milestone = voice?.milestone(p.level);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MotionScope.duration(context, const Duration(milliseconds: 900)),
        curve: Curves.easeOutBack,
        builder: (context, v, child) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.92 + 0.08 * v, child: child),
        ),
        child: GlassPanel(
          highlighted: true,
          glow: c.gold,
          child: Row(children: [
            Icon(Icons.military_tech_rounded, size: 48, color: c.gold),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rankChanged ? '¡Nuevo rango: ${p.rankName}!' : '¡Ascenso al nivel ${p.level}!',
                    style: displayFont(size: 20, color: c.gold)),
                Text(rankChanged ? 'Nivel ${p.level}' : p.rankName, style: TextStyle(color: c.text)),
                const SizedBox(height: 4),
                Text(
                    rankLine != null
                        ? '«${rankLine.text}» — ${spec.name}'
                        : '«${_mentorLines[p.level % _mentorLines.length]}»',
                    style: TextStyle(fontStyle: FontStyle.italic, color: c.muted)),
                if (milestone != null) ...[
                  const SizedBox(height: 4),
                  Text('«${milestone.text}» — ${spec.name}',
                      style: TextStyle(fontStyle: FontStyle.italic, color: c.gold)),
                ],
              ]),
            ),
            TextButton(onPressed: () => _dismiss(p.level), child: const Text('Continuar')),
          ]),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- misiones

IconData _missionIcon(MissionKind k) => switch (k) {
      MissionKind.catchUp => Icons.event_available_rounded,
      MissionKind.fixLapses => Icons.healing_rounded,
      MissionKind.weakDeck => Icons.fitness_center_rounded,
      MissionKind.consolidate => Icons.account_balance_rounded,
      MissionKind.learnNew => Icons.fiber_new_rounded,
      MissionKind.survival => Icons.local_fire_department_rounded,
      MissionKind.examFinish => Icons.assignment_turned_in_rounded,
      MissionKind.examClinical => Icons.gavel_rounded,
      MissionKind.examRecover => Icons.flag_circle_rounded,
      MissionKind.examWeak => Icons.trending_up_rounded,
    };

/// Abre la actividad de una misión (la usa también el Inicio de escritorio).
Future<void> startMission(BuildContext context, WidgetRef ref, Mission m) => _startMission(context, ref, m);

Future<void> _startMission(BuildContext context, WidgetRef ref, Mission m) async {
  switch (m.kind) {
    case MissionKind.survival:
      await context.push('/supervivencia');
    case MissionKind.examFinish:
      await context.push('/evaluacion');
    case MissionKind.examClinical:
      await context.push('/evaluacion/nuevo?modo=${EvalMode.cases.id}',
          extra: EvalSetupRequest(config: EvalMode.cases.defaults));
    case MissionKind.examRecover:
      await context.push(
        '/evaluacion/nuevo?modo=${EvalMode.recovery.id}',
        extra: EvalSetupRequest(
          config: EvalMode.recovery.defaults.copyWith(recoveryKinds: const [RecoveryKind.incorrect]),
          name: '${EvalMode.recovery.label}: falladas',
        ),
      );
    case MissionKind.examWeak:
      final sp = m.specialty;
      await context.push(
        '/evaluacion/nuevo?modo=${EvalMode.practice.id}',
        extra: EvalSetupRequest(
          config: EvalMode.practice.defaults.copyWith(
            specialties: [?sp],
            source: EvalSource.bank,
            includeGenerated: false,
          ),
          name: sp == null ? EvalMode.practice.label : '${EvalMode.practice.label}: $sp',
        ),
      );
    case MissionKind.weakDeck:
      if (m.deckId != null) await context.push(studyLocation([m.deckId!]));
    case MissionKind.catchUp:
    case MissionKind.fixLapses:
    case MissionKind.consolidate:
    case MissionKind.learnNew:
      final tree = await ref.read(databaseProvider).decks.tree();
      final roots = [
        for (final n in tree.flatten())
          if (n.depth == 0 && !n.deck.archived) n.deck.id,
      ];
      if (context.mounted) await context.push(studyLocation(roots));
  }
}

/// Misiones del día: objetivos reales, alcanzables y sin castigo si no se
/// hacen. [compact] para Inicio.
class MissionsPanel extends ConsumerWidget {
  const MissionsPanel({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (compact && !personalizationOf(ref).showGameElements) return const SizedBox.shrink();
    final async = ref.watch(missionsProvider);
    final m = async.value;
    final c = DistrictColors.of(context);
    if (m == null) {
      return async.hasError
          ? Text('No se pudieron calcular las misiones: ${async.error}', style: TextStyle(color: c.muted))
          : const SizedBox.shrink();
    }
    return GlassPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.flag_circle_rounded, color: c.gold),
          const SizedBox(width: 8),
          Expanded(child: Text('Misiones de hoy', style: displayFont(size: 18, color: c.text))),
          if (m.missions.isNotEmpty)
            Text('${m.completed}/${m.missions.length} · +${m.xpEarned} XP',
                style: TextStyle(fontWeight: FontWeight.w700, color: c.gold)),
        ]),
        const SizedBox(height: 4),
        Text(
          m.missions.isEmpty
              ? 'Hoy no hay misiones: no tienes repasos pendientes ni tarjetas nuevas. Descansar también cuenta.'
              : 'Se comprueban con tu estudio real. Si no las haces, mañana habrá otras: sin castigos ni rachas.',
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
        ..._missionVoice(ref, c, done: m.completed, total: m.missions.length),
        for (final mission in m.missions) ...[
          const SizedBox(height: 12),
          _MissionRow(mission: mission, compact: compact),
        ],
      ]),
    );
  }
}

/// Frase del acompañante con voz propia según las misiones hechas (si se
/// muestra el personaje).
List<Widget> _missionVoice(WidgetRef ref, DistrictColors c, {required int done, required int total}) {
  final game = ref.watch(gamePrefsProvider).value ?? const GamePreferences();
  if (!game.showCharacter) return const [];
  final spec = ref.watch(companionProvider);
  final line = voiceOf(spec)?.missions(done: done, total: total);
  if (line == null) return const [];
  return [
    const SizedBox(height: 6),
    Text('«${line.text}» — ${spec.name}', style: TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: c.gold)),
  ];
}

class _MissionRow extends ConsumerWidget {
  const _MissionRow({required this.mission, required this.compact});

  final Mission mission;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final m = mission;
    final color = m.done ? DistrictPalette.good : c.gold;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.15),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Icon(m.done ? Icons.check_rounded : _missionIcon(m.kind), color: color, size: 20),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: c.text,
                decoration: m.done ? TextDecoration.lineThrough : null,
              )),
          if (!compact) Text(m.description, style: TextStyle(fontSize: 12.5, color: c.muted)),
          const SizedBox(height: 6),
          AnimatedBar(
            value: m.fraction,
            color: color,
            height: 6,
            semanticsLabel: '${m.title}: ${m.progress} de ${m.target}',
          ),
        ]),
      ),
      const SizedBox(width: 12),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${m.progress > m.target ? m.target : m.progress}/${m.target}',
            style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
        Text('+${m.xp} XP', style: TextStyle(fontSize: 12, color: c.gold)),
        if (!m.done)
          TextButton(
            onPressed: () => _startMission(context, ref, m),
            child: const Text('Ir'),
          ),
      ]),
    ]);
  }
}

// --------------------------------------------------------------- atributos

Color _statusColor(AttributeStatus s) => switch (s) {
      AttributeStatus.solid => DistrictPalette.good,
      AttributeStatus.consolidating => DistrictPalette.medium,
      AttributeStatus.reinforce => DistrictPalette.veryHard,
      AttributeStatus.insufficient => DistrictPalette.muted,
      AttributeStatus.notMeasured => DistrictPalette.muted,
    };

/// Atributos académicos: estado, retención observada, tendencia y la
/// evidencia usada para calcularlos. Sin datos, «Datos insuficientes».
class AttributesSection extends ConsumerWidget {
  const AttributesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(attributesProvider);
    final c = DistrictColors.of(context);
    final list = async.value;
    if (list == null) {
      return async.hasError
          ? Text('No se pudieron calcular los atributos: ${async.error}', style: TextStyle(color: c.muted))
          : const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
    }
    final width = MediaQuery.sizeOf(context).width;
    final tileW = width < 760 ? double.infinity : 360.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        'Se calculan solo con tu retención observada en repasos reales (no con la XP). '
        'Toca uno para ver la evidencia.',
        style: TextStyle(fontSize: 12.5, color: c.muted),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 12, runSpacing: 12, children: [
        for (final a in list) SizedBox(width: tileW, child: _AttributeTile(result: a)),
      ]),
    ]);
  }
}

class _AttributeTile extends StatelessWidget {
  const _AttributeTile({required this.result});

  final AttributeResult result;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final a = result;
    final color = _statusColor(a.status);
    final measured = a.status != AttributeStatus.insufficient && a.status != AttributeStatus.notMeasured;
    final trend = a.trend;
    return GlassPanel(
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(a.spec.name),
            content: SizedBox(
              width: 460,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Estado: ${a.status.label}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Evidencia: ${a.evidence}'),
                if (a.deckNames.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Mazos: ${a.deckNames.join(', ')}'),
                ],
                if (trend != null) ...[
                  const SizedBox(height: 8),
                  Text('Últimos 30 días frente a los 60 anteriores: '
                      '${trend >= 0 ? '+' : ''}${(trend * 100).round()} puntos.'),
                ],
                if (a.recommendation != null) ...[
                  const SizedBox(height: 8),
                  Text('Recomendación: ${a.recommendation}'),
                ],
              ]),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(a.spec.name, style: TextStyle(fontWeight: FontWeight.w700, color: c.text))),
            if (trend != null)
              Icon(
                trend > 0.02
                    ? Icons.trending_up_rounded
                    : trend < -0.02
                        ? Icons.trending_down_rounded
                        : Icons.trending_flat_rounded,
                size: 18,
                color: trend > 0.02 ? DistrictPalette.good : (trend < -0.02 ? DistrictPalette.veryHard : c.muted),
              ),
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.6)),
              ),
              child: Text(a.status.label, style: TextStyle(fontSize: 11.5, color: c.text)),
            ),
            if (measured)
              Text('${(a.retention! * 100).round()} % · ${a.reviews} ${a.spec.simulator ? 'decisiones' : 'repasos'}',
                  style: TextStyle(fontSize: 12, color: c.muted)),
            if (a.status == AttributeStatus.insufficient)
              Text(
                  a.spec.simulator
                      ? '${a.reviews}/${AttributesRepository.minDecisions} decisiones'
                      : '${a.reviews}/${AttributesRepository.minReviews} repasos',
                  style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
          const SizedBox(height: 8),
          AnimatedBar(
            value: measured ? a.retention! : 0,
            color: color,
            height: 6,
            semanticsLabel: measured
                ? '${a.spec.name}: ${a.spec.simulator ? 'aciertos' : 'retención observada'} '
                    '${(a.retention! * 100).round()} por ciento'
                : '${a.spec.name}: ${a.status.label}',
          ),
        ]),
      ),
    );
  }
}
