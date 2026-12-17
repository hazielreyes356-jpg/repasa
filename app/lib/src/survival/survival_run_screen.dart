import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companion_voice.dart';
import '../district/companions.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/flashcard_surface.dart';
import '../district/motion.dart';
import '../district/particles.dart';
import '../input/gamepad_input.dart';
import '../music/music_controller.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../study/study_card_face.dart';
import '../study/study_kit.dart';
import '../widgets/card_view.dart';
import 'heart_bar.dart';
import 'survival_art.dart';
import 'survival_providers.dart';

/// Partida del modo supervivencia (la pantalla de estudio gamificada).
///
/// Orden de cada respuesta: 1) se registra en FSRS exactamente igual que en el
/// estudio normal; 2) se aplica, aparte, la regla de corazones; 3) se suma la
/// XP; 4) reacciona el personaje; 5) aparece la siguiente tarjeta. Con cero
/// corazones termina la partida gamificada (tus tarjetas y su historial siguen
/// intactos).
///
/// Usa las reglas COPIADAS al empezar ([SurvivalStartRequest.rules]); cambiar
/// la dificultad durante la partida solo afecta a la siguiente.
class SurvivalRunScreen extends ConsumerStatefulWidget {
  const SurvivalRunScreen({super.key, required this.request});

  final SurvivalStartRequest request;

  @override
  ConsumerState<SurvivalRunScreen> createState() => _SurvivalRunScreenState();
}

class _SurvivalRunScreenState extends ConsumerState<SurvivalRunScreen> with SingleTickerProviderStateMixin {
  SurvivalSession? _s;
  SessionStatus? _status;
  bool _showBack = false;
  bool _busy = false;
  Map<ReviewRating, ReviewOutcome>? _preview;
  Object? _error;
  TurnResult? _last;

  /// Alessandro: su frase de la Arena (suceso de vidas o reacción a la
  /// calificación). Solo presentación: no cambia vidas, XP ni FSRS.
  MentorLine? _voice;
  final _voiceMemory = MentorMemory();
  /// Veces que se perdió vida en esta partida (para «segunda pérdida»).
  int _losses = 0;

  /// La partida anterior terminó en derrota (para «Reintento»).
  bool _afterDefeat = false;
  int _serial = 0;
  bool _bubble = false;
  Timer? _bubbleTimer;
  Timer? _waitTimer;
  GamePreferences _game = const GamePreferences();
  double _textScale = 1;
  String _deckTitle = '';
  Set<String> _badgesBefore = {};
  List<GameBadge> _newBadges = const [];
  final _cardWatch = Stopwatch();
  final _focus = FocusNode(debugLabel: 'survival');
  late final GamepadInput _pad;
  final _cardScroll = ScrollController();
  late final AnimationController _hit =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  SurvivalRules get _rules => widget.request.rules;
  ModeStyle get _style => ModeStyle.of(_rules.difficulty);

  @override
  void initState() {
    super.initState();
    _pad = GamepadInput(
      isActive: () => mounted && gamepadRouteActive(context) && !_busy &&
          _status == SessionStatus.card && _s != null && !_s!.isEnded && !_s!.isDefeated,
      owns: () => mounted && gamepadRouteActive(context) &&
          _status == SessionStatus.card && _s != null && !_s!.isEnded && !_s!.isDefeated,
      onPress: _onPad,
      onScroll: (delta) {
        scrollGamepadCard(_cardScroll, delta);
      },
    );
    unawaited(_start());
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    _waitTimer?.cancel();
    _hit.dispose();
    _pad.dispose();
    _cardScroll.dispose();
    _focus.dispose();
    final s = _s;
    if (s != null && !s.isEnded) unawaited(s.end(cleared: false));
    super.dispose();
  }

  Future<int> _dayStart() async {
    final db = ref.read(databaseProvider);
    final prefs = await db.settings.study();
    return db.dayCalculator(prefs.dayStartHour).startOfStudyDay(DateTime.now().toUtc()).millisecondsSinceEpoch;
  }

  Future<void> _start() async {
    try {
      final db = ref.read(databaseProvider);
      final studyPrefs = await db.settings.study();
      _game = await db.survival.preferences();
      _textScale = (await db.settings.appearance()).cardTextScale;
      final before = await db.survival.profile(dayStartMs: await _dayStart());
      _badgesBefore = {for (final b in before.badges) if (b.unlocked) b.id};
      final tree = await db.decks.tree();
      final ids = <String>{for (final id in widget.request.deckIds) ...tree.subtreeIds(id)};
      final single = widget.request.deckIds.length == 1 ? tree.deck(widget.request.deckIds.first) : null;
      _deckTitle = single?.name ??
          (widget.request.deckIds.length > 1 ? '${widget.request.deckIds.length} mazos' : 'Todos los mazos');
      _s = await SurvivalSession.start(
        db: db,
        deckIds: ids,
        studyPrefs: studyPrefs,
        rules: _rules,
        limitDeck: single,
      );
      if (hasOwnVoice(ref.read(companionProvider))) {
        // Solo lee el historial de partidas: la última ya terminada.
        for (final r in await db.survival.runs(limit: 5)) {
          if (r.outcome == RunOutcome.active) continue;
          _afterDefeat = r.outcome == RunOutcome.defeat;
          break;
        }
      }
      await _next();
      _sayStart();
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _next() async {
    final s = _s;
    if (s == null) return;
    _waitTimer?.cancel();
    final status = await s.next();
    if (status == SessionStatus.finished && !s.isDefeated) {
      await s.end(cleared: true);
      await _finish(victory: !s.wasEmpty);
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _showBack = false;
      _preview = null;
    });
    _cardWatch
      ..reset()
      ..start();
    if (status == SessionStatus.waitingForLearning) {
      final due = s.study.nextLearningDueMs ?? DateTime.now().millisecondsSinceEpoch;
      final wait = math.max(1000, math.min(30000, due - DateTime.now().millisecondsSinceEpoch));
      _waitTimer = Timer(Duration(milliseconds: wait), _next);
    }
    _focus.requestFocus();
  }

  /// Fin de partida: insignias nuevas y sonido de victoria o derrota.
  Future<void> _finish({required bool victory}) async {
    final s = _s;
    if (s == null || s.wasEmpty) return;
    final sfx = ref.read(sfxProvider);
    unawaited(sfx.play(victory ? GameSfx.victory : GameSfx.defeat));
    final after = await ref.read(databaseProvider).survival.profile(dayStartMs: await _dayStart());
    final fresh = [for (final b in after.badges) if (b.unlocked && !_badgesBefore.contains(b.id)) b];
    if (fresh.isNotEmpty) {
      unawaited(Future<void>.delayed(const Duration(milliseconds: 900), () => sfx.play(GameSfx.unlock)));
    }
    if (mounted) setState(() => _newBadges = fresh);
  }

  void _reveal() {
    if (_status != SessionStatus.card || _showBack) return;
    unawaited(ref.read(sfxProvider).play(GameSfx.reveal));
    setState(() {
      _showBack = true;
      _preview = _s?.study.previewCurrent();
    });
  }

  /// Personaje con voz propia, al empezar la partida (con todas las vidas).
  void _sayStart() {
    if (!mounted || _status != SessionStatus.card || !_game.showCharacter) return;
    final voice = voiceOf(ref.read(companionProvider));
    if (voice == null) return;
    // Una de las frases de inicio al azar (la memoria evita repetirla luego).
    final pool = voice.arenaStart(_rules.difficulty, afterDefeat: _afterDefeat);
    if (pool.isEmpty) return;
    final line = pool[ref.read(companionRandomProvider).nextInt(pool.length)];
    setState(() {
      _voice = _voiceMemory.say(line.asMentor);
      _serial++;
      _bubble = true;
    });
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _bubble = false);
    });
  }

  /// Frase del personaje con voz propia para esta respuesta: el suceso de
  /// vidas que haya ocurrido o, si no, una reacción a la calificación
  /// (dificultad percibida, nunca «correcto» ni «incorrecto»).
  MentorLine? _voiceFor(TurnResult r, GameGrade grade, List<String> tags) {
    final voice = voiceOf(ref.read(companionProvider));
    if (voice == null) return null;
    final after = r.state.halfHearts;
    final event = voice.arenaEvent(
      before: after - r.heartDelta,
      after: after,
      max: _rules.maxHalfHearts,
      lossesBefore: _losses,
    );
    if (r.heartDelta < 0) _losses++;
    if (event != null) return event.asMentor;
    final pool = voice.arenaPool(grade, topics: tags);
    return pool.isEmpty ? null : _voiceMemory.say(_voiceMemory.pick(pool));
  }

  Future<void> _answer(GameGrade grade) async {
    final s = _s;
    if (s == null || !_showBack || _busy || s.isDefeated) return;
    setState(() => _busy = true);
    try {
      final tags = s.current?.note.tags ?? const <String>[];
      final r = await s.answer(grade, durationMs: _cardWatch.elapsedMilliseconds);
      if (!mounted) return;
      final voice = _voiceFor(r, grade, tags);
      setState(() {
        _last = r;
        _voice = voice;
        _serial++;
        _bubble = true;
      });
      _bubbleTimer?.cancel();
      _bubbleTimer = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _bubble = false);
      });
      final sfx = ref.read(sfxProvider);
      if (r.freeChanceUsed) {
        unawaited(sfx.play(GameSfx.shield));
      } else if (r.heartDelta < 0) {
        unawaited(sfx.play(GameSfx.damage));
        if (_game.damageEffects && MotionScope.functional(context)) {
          unawaited(_hit.forward(from: 0));
          unawaited(HapticFeedback.mediumImpact());
        }
      } else if (r.heartDelta > 0) {
        unawaited(sfx.play(GameSfx.heal));
      }
      if (r.defeated) {
        await _finish(victory: false);
        if (mounted) setState(() => _status = SessionStatus.finished);
      } else {
        await _next();
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _claimVictory() async {
    _waitTimer?.cancel();
    await _s?.end(cleared: true);
    await _finish(victory: true);
    if (mounted) setState(() => _status = SessionStatus.finished);
  }

  Future<bool> _confirmLeave() async {
    final s = _s;
    if (s == null || s.isEnded) return true;
    const leaveText = Text('Se registrará como abandonada. Tus respuestas ya están guardadas '
        'en tu programación de estudio.');
    final retreat = _game.showCharacter ? voiceOf(ref.read(companionProvider))?.arenaRetreat : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Abandonar la partida?'),
        content: retreat != null
            ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('«${retreat.text}»', style: const TextStyle(fontStyle: FontStyle.italic)),
                const SizedBox(height: 10),
                leaveText,
              ])
            : leaveText,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Abandonar')),
        ],
      ),
    );
    if (ok == true) await s.end(cleared: false);
    return ok == true;
  }

  void _onPad(PadAction button) {
    if (button == PadAction.reveal) {
      _reveal();
      return;
    }
    if (!_showBack) return;
    final grade = switch (button) {
      PadAction.again => GameGrade.veryHard,
      PadAction.hard => GameGrade.hard,
      PadAction.medium => GameGrade.medium,
      PadAction.good => GameGrade.good,
      _ => null,
    };
    if (grade != null) unawaited(_answer(grade));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (isGamepadKey(e)) return KeyEventResult.handled;
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      if (!_showBack) {
        _reveal();
        return KeyEventResult.handled;
      }
      unawaited(_answer(GameGrade.medium));
      return KeyEventResult.handled;
    }
    final keys = <LogicalKeyboardKey, GameGrade>{
      LogicalKeyboardKey.digit1: GameGrade.veryHard,
      LogicalKeyboardKey.digit2: GameGrade.hard,
      LogicalKeyboardKey.digit3: GameGrade.medium,
      LogicalKeyboardKey.digit4: GameGrade.good,
      LogicalKeyboardKey.numpad1: GameGrade.veryHard,
      LogicalKeyboardKey.numpad2: GameGrade.hard,
      LogicalKeyboardKey.numpad3: GameGrade.medium,
      LogicalKeyboardKey.numpad4: GameGrade.good,
    };
    final g = keys[k];
    if (g != null) {
      unawaited(_answer(g));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _detail(TurnResult r) {
    final parts = <String>[];
    if (r.freeChanceUsed) {
      parts.add(r.freeChancesLeft == 0
          ? 'Oportunidad usada: era la última de la partida'
          : 'Oportunidad usada (te queda ${r.freeChancesLeft})');
    } else if (r.heartDelta < 0) {
      parts.add('−${formatHalfHearts(-r.heartDelta)} ♥');
    } else if (r.heartDelta > 0) {
      parts.add('+${formatHalfHearts(r.heartDelta)} ♥');
    } else {
      parts.add('Sin cambios en la vida');
    }
    final bonus = r.streakBonusPercent > 0 ? ' · racha +${r.streakBonusPercent} %' : '';
    parts.add(r.xpEligible
        ? '+${r.xpAwarded} XP (${r.xpBase} × ${pct(_rules.xpMultiplierPercent)}$bonus)'
        : '0 XP: esta tarjeta ya dio XP hoy');
    return parts.join(' · ');
  }

  static String pct(int p) => p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toString().replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final ended = s == null || s.isEnded;
    final look = personalizationOf(ref);
    return Theme(
      data: buildDistrictTheme(look.accent, const []),
      child: PopScope(
        canPop: ended,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (await _confirmLeave() && mounted) Navigator.of(this.context).pop();
        },
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: Scaffold(
            backgroundColor: DistrictPalette.carbon,
            body: Stack(children: [
              Positioned.fill(child: SurvivalScene(difficulty: _rules.difficulty, dim: 0.7)),
              Column(children: [
                _header(context, look),
                Expanded(child: SafeArea(top: false, child: _body(context, look))),
              ]),
              // Con la vida al mínimo, el borde de la pantalla se queda en rojo.
              if (s != null && !s.isEnded && !s.isDefeated && s.state.halfHearts <= 2)
                const IgnorePointer(child: _DangerVignette()),
              // Destello rojo proporcional al daño recibido (nunca con oportunidad gratuita).
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _hit,
                  builder: (context, _) {
                    final dmg = _last == null || _last!.freeChanceUsed ? 0 : (-_last!.heartDelta).clamp(0, 6).toInt();
                    final a = _hit.isAnimating ? (1 - _hit.value) * (0.12 + 0.1 * dmg) : 0.0;
                    return a <= 0
                        ? const SizedBox.expand()
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                radius: 1.1,
                                colors: [
                                  const Color(0x00FF0000),
                                  const Color(0xFFD01020).withValues(alpha: a.clamp(0.0, 0.8).toDouble()),
                                ],
                                stops: const [0.55, 1.0],
                              ),
                            ),
                            child: const SizedBox.expand(),
                          );
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, PersonalizationPreferences look) {
    final s = _s;
    final st = s?.state;
    final answered = st?.answers ?? 0;
    final remaining = s?.study.remaining.dueTotal ?? 0;
    final progress = answered + remaining == 0 ? 0.0 : answered / (answered + remaining);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: 0.65), Colors.black.withValues(alpha: 0.2)],
        ),
        border: Border(bottom: BorderSide(color: _style.accent.withValues(alpha: 0.5))),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconButton(
                tooltip: 'Salir',
                icon: const Icon(Icons.close),
                onPressed: () async {
                  if (await _confirmLeave() && context.mounted) context.pop();
                },
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_deckTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: displayFont(size: 18, color: DistrictPalette.ivory)),
                  const Text('Modo supervivencia', style: TextStyle(fontSize: 11.5, color: DistrictPalette.muted)),
                ]),
              ),
              Semantics(
                label: 'Experiencia de la partida ${st?.xp ?? 0}',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.6)),
                  ),
                  child: Text('${st?.xp ?? 0} XP',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: DistrictPalette.gold)),
                ),
              ),
              const SizedBox(width: 8),
              Chip(
                label: Text('Modo ${_rules.difficulty.label}'),
                backgroundColor: _style.accent,
                labelStyle: TextStyle(color: _style.onAccent, fontWeight: FontWeight.w700),
              ),
            ]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(children: [
                HeartBar(
                  halfHearts: st?.halfHearts ?? _rules.startHalfHearts,
                  maxHalfHearts: _rules.maxHalfHearts,
                  serial: _serial,
                  lastDelta: _last?.heartDelta ?? 0,
                  freeChance: _last?.freeChanceUsed ?? false,
                  effects: _game.damageEffects,
                  style: look.heartStyle,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Semantics(
                    label: 'Progreso de la partida: $answered respondidas, $remaining restantes',
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('$answered respondidas · $remaining restantes · racha ${st?.streak ?? 0}',
                          style: const TextStyle(color: Color(0xFFDADDE3), fontSize: 12)),
                      const SizedBox(height: 2),
                      _StakesLine(rules: _rules, state: st),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          color: _style.accent,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, PersonalizationPreferences look) {
    if (_error != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('No se pudo iniciar: $_error')));
    }
    final s = _s;
    if (s == null || _status == null) return const Center(child: CircularProgressIndicator());
    switch (_status!) {
      case SessionStatus.finished:
        if (s.wasEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wb_twilight, size: 56),
                const SizedBox(height: 12),
                const Text('No hay tarjetas pendientes ahora',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                const Text('La partida no se ha contado. Vuelve cuando tengas repasos o tarjetas nuevas.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: () => context.pop(), child: const Text('Volver')),
              ]),
            ),
          );
        }
        return _RunSummary(
          session: s,
          newBadges: _newBadges,
          tribute: look.tributeName,
          onAgain: () {
            final q = widget.request.deckIds.map((id) => 'deck=${Uri.encodeQueryComponent(id)}').join('&');
            context.pushReplacement('/supervivencia?$q');
          },
        );
      case SessionStatus.waitingForLearning:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.forest, size: 56),
              const SizedBox(height: 12),
              const Text('Has despejado la Arena por ahora',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text('Quedan tarjetas en aprendizaje que volverán en unos minutos. '
                  'Puedes esperar o reclamar la victoria.', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _claimVictory,
                icon: const Icon(Icons.emoji_events),
                label: const Text('Reclamar victoria'),
              ),
            ]),
          ),
        );
      case SessionStatus.card:
        final item = s.current!;
        final wide = MediaQuery.sizeOf(context).width >= 1100;
        final last = _last;
        final spec = ref.watch(companionProvider);
        final voice = hasOwnVoice(spec) ? _voice : null;
        final reaction = !_bubble || (last == null && voice == null) || !_game.showCharacter
            ? null
            : CompanionCallout(
                spec: spec,
                expression: voice?.mood.expression ?? last!.mood.expression,
                message: voice?.text ?? last!.mood.message,
                detail: last == null ? null : _detail(last),
                serial: _serial,
                size: wide ? 160 : 64,
                bubbleMaxWidth: wide ? 210 : 280,
              );
        final cinematic = DistrictColors.of(context).cinematic;
        final face = AnimatedSize(
                      duration: MotionScope.duration(context, const Duration(milliseconds: 220)),
                      alignment: Alignment.topCenter,
                      child: AnimatedSwitcher(
                        duration: MotionScope.duration(context, const Duration(milliseconds: 240)),
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(a), child: child),
                        ),
                        child: cinematic
                            ? StudyCardFace(
                                key: ValueKey('${item.card.id}-$_showBack'),
                                card: item.card,
                                note: item.note,
                                type: item.type,
                                showBack: _showBack,
                                textScale: _textScale,
                              )
                            : CardFace(
                                key: ValueKey('${item.card.id}-$_showBack'),
                                card: item.card,
                                note: item.note,
                                type: item.type,
                                showBack: _showBack,
                                textScale: _textScale,
                              ),
                      ),
                    );
        final card = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _showBack ? null : _reveal,
          child: SingleChildScrollView(
            controller: _cardScroll,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(children: [
                  if (s.state.answers == 0) ...[
                    _RulesBanner(rules: _rules, style: _style),
                    const SizedBox(height: 12),
                  ],
                  cinematic
                      ? StudyCardFrame(glow: _style.accent, child: face)
                      : FlashcardSurface(style: look.cardStyle, glow: _style.accent, child: face),
                ]),
              ),
            ),
          ),
        );
        return Column(children: [
          if (!wide)
            AnimatedSize(
              duration: MotionScope.duration(context, const Duration(milliseconds: 200)),
              child: reaction == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Align(alignment: Alignment.centerLeft, child: reaction),
                    ),
            ),
          Expanded(
            child: Row(children: [
              if (wide) SizedBox(width: 300, child: Align(alignment: Alignment.bottomCenter, child: reaction)),
              Expanded(child: card),
              if (wide) const SizedBox(width: 300),
            ]),
          ),
          GamepadHint(input: _pad, actions: [
            if (!_showBack) PadAction.reveal else ...[PadAction.again, PadAction.hard, PadAction.medium, PadAction.good],
          ]),
          _GradeBar(
            showBack: _showBack,
            busy: _busy,
            preview: _preview,
            onReveal: _reveal,
            onGrade: _answer,
          ),
        ]);
    }
  }
}

/// Recordatorio del modo activo y sus reglas al empezar cada partida.
class _RulesBanner extends StatelessWidget {
  const _RulesBanner({required this.rules, required this.style});

  final SurvivalRules rules;
  final ModeStyle style;

  @override
  Widget build(BuildContext context) {
    final text = 'Modo ${rules.difficulty.label} · '
        '${formatHalfHearts(rules.startHalfHearts)} ♥ · '
        'XP ×${_SurvivalRunScreenState.pct(rules.xpMultiplierPercent)} · '
        '${rules.summary.map((r) => '${r.$1}: ${r.$2}').join(' · ')}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(color: style.accent.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$text. Las reglas de esta partida no cambian aunque modifiques la dificultad en Ajustes.',
        style: const TextStyle(fontSize: 13, color: Color(0xFFE8EAEE)),
      ),
    );
  }
}

class _GradeBar extends StatelessWidget {
  const _GradeBar({
    required this.showBack,
    required this.busy,
    required this.preview,
    required this.onReveal,
    required this.onGrade,
  });

  final bool showBack;
  final bool busy;
  final Map<ReviewRating, ReviewOutcome>? preview;
  final VoidCallback onReveal;
  final void Function(GameGrade) onGrade;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xE6101319),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: DistrictColors.of(context).cinematic
                ? _cinematicBar(context)
                : !showBack
                ? SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton(
                      onPressed: onReveal,
                      child: const Text('Mostrar respuesta  ·  Espacio',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  )
                : Row(children: [
                    for (final g in GameGrade.values) ...[
                      if (g != GameGrade.veryHard) const SizedBox(width: 8),
                      Expanded(
                        child: Tooltip(
                          message: '${g.label} (tecla ${g.rating.value})',
                          child: SizedBox(
                            height: 62,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: DistrictPalette.grade(g),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                elevation: 4,
                                shadowColor: DistrictPalette.grade(g),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                                ),
                              ),
                              onPressed: busy ? null : () => onGrade(g),
                              child: Text(
                                preview?[g.rating] == null
                                    ? g.label
                                    : '${g.label}\n${formatInterval(preview![g.rating]!.interval)}',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ]),
          ),
        ),
      ),
    );
  }

  /// Tema cinematográfico: mismos botones que la sesión de estudio.
  Widget _cinematicBar(BuildContext context) {
    if (!showBack) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: StudyRevealButton(
            onPressed: onReveal,
            showKeyHint: MediaQuery.sizeOf(context).width >= 600,
          ),
        ),
      );
    }
    return Row(children: [
      for (final g in GameGrade.values) ...[
        if (g != GameGrade.veryHard) const SizedBox(width: 8),
        Expanded(
          child: StudyRatingButton(
            grade: g,
            intervalLabel: preview?[g.rating] == null ? null : formatInterval(preview![g.rating]!.interval),
            tooltip: '${g.label} (tecla ${g.rating.value})',
            enabled: !busy,
            onPressed: () => onGrade(g),
          ),
        ),
      ],
    ]);
  }
}

class _RunSummary extends ConsumerWidget {
  const _RunSummary({
    required this.session,
    required this.newBadges,
    required this.tribute,
    required this.onAgain,
  });

  final SurvivalSession session;
  final List<GameBadge> newBadges;
  final String tribute;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = session.state;
    final defeated = session.isDefeated;
    final style = ModeStyle.of(session.rules.difficulty);
    final expr = defeated ? CompanionExpression.defeat : CompanionExpression.victory;
    final spec = ref.watch(companionProvider);
    final voice = voiceOf(spec);
    // Sin perder ninguna vida (dato real de la partida).
    final perfect = st.damageTaken == 0;
    return Stack(children: [
      // Victoria: chispas doradas. Derrota: ceniza que cae y la escena se apaga.
      if (defeated) ...[
        const Positioned.fill(child: ColoredBox(color: Color(0x88000000))),
        const Positioned.fill(child: EmberField(embers: 4, ash: 60, intensity: 1.4)),
      ] else
        const Positioned.fill(child: SparkBurst(serial: 1, count: 48)),
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CompanionCallout(
                spec: spec,
                expression: expr,
                message: voice == null
                    ? companionLine(expr, tribute: tribute)
                    : voice
                        .arenaEnd(victory: !defeated, difficulty: session.rules.difficulty, perfect: perfect)
                        .text,
                detail: voice?.arenaEndDetail(victory: !defeated)?.text,
                serial: 1,
                size: 130,
                bubbleMaxWidth: 260,
              ),
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: MotionScope.duration(context, const Duration(milliseconds: 700)),
                curve: Curves.elasticOut,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: Text(
                  defeated ? 'Has caído en la Arena' : '¡Has sobrevivido!',
                  textAlign: TextAlign.center,
                  style: displayFont(size: 30, weight: 900, color: defeated ? DistrictPalette.muted : style.accent),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                defeated
                    ? 'Tus tarjetas y tu historial siguen intactos: FSRS registró todas tus respuestas.'
                    : 'Modo ${session.rules.difficulty.label} superado.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: DistrictPalette.ivory),
              ),
              const SizedBox(height: 20),
              Card(
                color: const Color(0xEE151820),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    _line('Modo', '${session.rules.difficulty.label} (×${_SurvivalRunScreenState.pct(session.rules.xpMultiplierPercent)} XP)'),
                    _line('Respuestas', '${st.answers}'),
                    _line('Vida restante',
                        '${formatHalfHearts(st.halfHearts)} de ${formatHalfHearts(session.rules.maxHalfHearts)} ♥'),
                    _line('Daño recibido', '${formatHalfHearts(st.damageTaken)} ♥'),
                    _line('Mejor racha sin daño', '${st.bestStreak}'),
                    _line('XP obtenida', '${st.xp}'),
                  ]),
                ),
              ),
              if (newBadges.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('¡Nueva recompensa!', style: displayFont(size: 20, color: DistrictPalette.gold)),
                const SizedBox(height: 8),
                Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                  for (final b in newBadges)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: MotionScope.duration(context, const Duration(milliseconds: 900)),
                      curve: Curves.easeOutBack,
                      builder: (context, v, child) => Opacity(
                        opacity: v.clamp(0.0, 1.0),
                        child: Transform.scale(scale: 0.6 + 0.4 * v, child: child),
                      ),
                      child: Container(
                        width: 180,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xEE151820),
                          border: Border.all(color: DistrictPalette.gold),
                          boxShadow: [BoxShadow(color: DistrictPalette.gold.withValues(alpha: 0.5), blurRadius: 18)],
                        ),
                        child: Column(children: [
                          const Icon(Icons.military_tech_rounded, size: 40, color: DistrictPalette.gold),
                          Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text(b.description,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11.5, color: DistrictPalette.muted)),
                        ]),
                      ),
                    ),
                ]),
              ],
              const SizedBox(height: 16),
              _MistakesPanel(runId: session.runId, defeated: defeated),
              const SizedBox(height: 20),
              Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
                FilledButton.icon(onPressed: onAgain, icon: const Icon(Icons.replay), label: const Text('Otra partida')),
                OutlinedButton(onPressed: () => context.go('/recompensas'), child: const Text('Ver progreso')),
                OutlinedButton(onPressed: () => context.pop(), child: const Text('Salir')),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _line(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(a)), Text(b, style: const TextStyle(fontWeight: FontWeight.w700))]),
      );
}

/// Análisis de errores de la ronda y paso a entrenamiento sin penalizaciones
/// (práctica: no cambia los intervalos ni gasta corazones).
class _MistakesPanel extends ConsumerStatefulWidget {
  const _MistakesPanel({required this.runId, required this.defeated});

  final String runId;
  final bool defeated;

  @override
  ConsumerState<_MistakesPanel> createState() => _MistakesPanelState();
}

class _MistakesPanelState extends ConsumerState<_MistakesPanel> {
  late final Future<List<RunMistake>> _mistakes = ref.read(databaseProvider).survival.mistakes(widget.runId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<RunMistake>>(
      future: _mistakes,
      builder: (context, snap) {
        final list = snap.data;
        if (list == null) return const SizedBox.shrink();
        if (list.isEmpty) {
          return const Text('Sin errores en esta ronda.',
              textAlign: TextAlign.center, style: TextStyle(color: DistrictPalette.muted));
        }
        final shown = list.take(8).toList();
        return Card(
          color: const Color(0xEE151820),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Análisis de errores', style: displayFont(size: 18, color: DistrictPalette.gold)),
              const SizedBox(height: 4),
              Text(
                list.length == 1
                    ? '1 tarjeta te costó en esta ronda. Reconocer un error también forma parte de aprender.'
                    : '${list.length} tarjetas te costaron en esta ronda. '
                        'Reconocer un error también forma parte de aprender.',
                style: const TextStyle(fontSize: 12.5, color: DistrictPalette.muted),
              ),
              const SizedBox(height: 10),
              for (final m in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: m.worst == GameGrade.veryHard ? DistrictPalette.veryHard : DistrictPalette.hard,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.front.trim().isEmpty ? '(tarjeta sin texto)' : m.front.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${m.worst.label}${m.times > 1 ? ' ×${m.times}' : ''}',
                        style: const TextStyle(fontSize: 12, color: DistrictPalette.muted)),
                  ]),
                ),
              if (list.length > shown.length)
                Text('…y ${list.length - shown.length} más.',
                    style: const TextStyle(fontSize: 12, color: DistrictPalette.muted)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => context.push(
                  '/estudiar',
                  extra: CustomStudyRequest(
                    cardIds: [for (final m in list) m.cardId],
                    title: 'Entrenamiento: errores de la ronda',
                  ),
                ),
                icon: const Icon(Icons.school_rounded),
                label: Text(widget.defeated
                    ? 'Continuar en entrenamiento, sin penalizaciones'
                    : 'Entrenar estos errores, sin penalizaciones'),
              ),
              const SizedBox(height: 4),
              const Text(
                'Práctica sin corazones ni temporizador: no cambia tus intervalos de FSRS.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: DistrictPalette.muted),
              ),
            ]),
          ),
        );
      },
    );
  }
}


/// Lo que está en juego en este momento: bono de racha, cuánto falta para
/// curar y oportunidades que quedan; con poca vida, una advertencia.
class _StakesLine extends StatelessWidget {
  const _StakesLine({required this.rules, required this.state});

  final SurvivalRules rules;
  final SurvivalState? state;

  @override
  Widget build(BuildContext context) {
    final st = state ?? SurvivalState.initial(rules);
    final parts = <String>[];
    final bonus = rules.streakBonus ? SurvivalRules.streakBonusPercent(st.streak) : 0;
    if (bonus > 0) parts.add('XP +$bonus % por racha');
    if (rules.healEvery > 1 && st.halfHearts < rules.maxHalfHearts) {
      parts.add('cura en ${rules.healEvery - st.goodChain % rules.healEvery} «Bien»');
    }
    if (rules.veryHardFreePerCard == 0) {
      final left = rules.veryHardFreePerRun - st.freeUsed;
      parts.add(left > 0 ? 'oportunidades: $left' : 'sin oportunidades');
    }
    final danger = st.halfHearts > 0 && st.halfHearts <= 2;
    return Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
      if (danger)
        Text(
          st.halfHearts == 1 ? '¡Te queda ½ corazón!' : '¡Último corazón!',
          style: const TextStyle(color: Color(0xFFFF5A5F), fontSize: 12, fontWeight: FontWeight.w800),
        ),
      if (parts.isNotEmpty)
        Text(parts.join(' · '), style: const TextStyle(color: Color(0xFFDADDE3), fontSize: 12)),
    ]);
  }
}

/// Borde rojo que late suavemente mientras queda un corazón o menos.
class _DangerVignette extends StatefulWidget {
  const _DangerVignette();

  @override
  State<_DangerVignette> createState() => _DangerVignetteState();
}

class _DangerVignetteState extends State<_DangerVignette> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sin animación si el sistema pide reducir el movimiento.
    if (MotionScope.functional(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 0.5;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            radius: 1.15,
            colors: [
              const Color(0x00FF0000),
              const Color(0xFFB00018).withValues(alpha: 0.18 + 0.14 * _pulse.value),
            ],
            stops: const [0.6, 1.0],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
