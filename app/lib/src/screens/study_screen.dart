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
import '../district/scenes.dart';
import '../exams/exam_providers.dart';
import '../game/boss_ui.dart';
import '../game/progress_providers.dart';
import '../game/progress_widgets.dart';
import '../learning/error_providers.dart';
import '../learning/errors_screen.dart';
import '../mentor/mentor_providers.dart';
import '../mentor/mentor_voice.dart';
import '../mentor/mentor_widgets.dart';
import '../input/gamepad_input.dart';
import '../input/pad_bar.dart';
import '../music/music_controller.dart';
import '../state/providers.dart';
import '../study/study_card_face.dart';
import '../study/study_focus.dart';
import '../study/study_kit.dart';
import '../survival/survival_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/card_view.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'extra_study.dart';
import 'study_pause_menu.dart';

/// Repaso personalizado: tarjetas concretas, sin alterar intervalos salvo
/// que el usuario lo autorice ([reschedule]).
class CustomStudyRequest {
  const CustomStudyRequest({
    required this.cardIds,
    this.reschedule = false,
    this.title = 'Repaso personalizado',
    this.deckIds = const [],
    this.boss,
  });
  final List<String> cardIds;
  final bool reschedule;
  final String title;

  /// Combate contra un jefe: cada tarjeta sale una vez; las que ya tocaban
  /// hoy cuentan para FSRS y las demás son práctica.
  final BossSetup? boss;

  /// Mazos de origen, para ofrecer "seguir estudiando" al terminar
  /// (vacío = todos).
  final List<String> deckIds;
}

class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({
    super.key,
    required this.deckIds,
    this.custom,
    this.extraNew = 0,
    this.extraReviews = 0,
    this.examId,
    this.timeLimitMinutes,
  });

  final List<String> deckIds;
  final CustomStudyRequest? custom;

  /// Sesión del plan de un examen: solo tarjetas de su temario, con los
  /// objetivos de hoy.
  final String? examId;

  /// Sesión por tiempo: al cumplirse, se termina la tarjeta en pantalla y
  /// se muestra el resumen.
  final int? timeLimitMinutes;

  /// "Seguir estudiando": nuevas y repasos por encima del límite diario,
  /// solo en esta sesión.
  final int extraNew;
  final int extraReviews;

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  StudySession? _session;
  SessionStatus? _status;
  bool _showBack = false;
  bool _busy = false;
  bool _paused = false;
  final _resumeFocus = FocusNode(debugLabel: 'reanudar sesión');
  Map<ReviewRating, ReviewOutcome>? _preview;
  Object? _error;
  String _title = 'Estudiar';

  /// Árbol de mazos, para mostrar el tema (mazo) de cada tarjeta.
  DeckTree? _tree;

  /// Modo concentración: oculta al personaje y sus frases, los hitos y oscurece
  /// el fondo. Se recuerda mientras la app sigue abierta.
  static bool _focusPref = false;
  bool _focusMode = _focusPref;

  /// Racha e hitos de esta sesión (solo visuales; no tocan FSRS ni la XP).
  final _streak = StudyStreak();
  final _milestones = StudyMilestones();
  int _xpGain = 0;
  int _xpSerial = 0;
  int _milestone = 0;
  int _milestoneSerial = 0;
  int _streakTier = 0;
  int _streakSerial = 0;
  final _cardWatch = Stopwatch();
  final _sessionWatch = Stopwatch();
  int? _xpAtStart;
  Timer? _ticker;
  Timer? _waitTimer;
  final _focus = FocusNode(debugLabel: 'study');
  late final GamepadInput _pad;
  final _cardScroll = ScrollController();
  /// Lo que dice el mentor tras la última respuesta (null = calla).
  MentorLine? _mentorLine;
  int _reactSerial = 0;
  Timer? _reactTimer;
  final _mentorMemory = MentorMemory();

  /// Tarjetas olvidadas varias veces que esta sesión recordaste.
  int _hardRecovered = 0;

  /// Límite de la sesión por tiempo (null = sin límite).
  Duration? _limit;

  /// La sesión terminó porque se cumplió el tiempo (puede quedar trabajo).
  bool _endedByTime = false;

  /// Mazos para "seguir estudiando" en el resumen.
  List<String> _summaryDecks = const [];

  bool get _timeUp => _limit != null && _sessionWatch.elapsed >= _limit!;

  /// Combate en curso (null = sesión normal).
  BossBattleState? _battle;

  /// El combate terminó (victoria, derrota o sin más tarjetas).
  bool _battleOver = false;
  BossResult? _bossResult;

  /// Daño de la última respuesta, para el marcador del combate.
  int? _lastHit;

  /// Nota de la última tarjeta respondida «Muy difícil», para preguntar por
  /// qué (null = no preguntar).
  String? _askNoteId;

  @override
  void initState() {
    super.initState();
    _pad = GamepadInput(
      isActive: () => mounted && gamepadRouteActive(context) && !_busy && !_paused &&
          _status == SessionStatus.card && !_endedByTime && !_battleOver,
      // La sesión ocupa el mando (también mientras guarda una calificación,
      // cuando ignora los botones); en pausa la navegación global lo toma:
      // ○ y Options reanudan.
      owns: () => mounted && gamepadRouteActive(context) && !_paused &&
          _status == SessionStatus.card && !_endedByTime && !_battleOver,
      overrides: () => mounted && _paused,
      onBack: _togglePause,
      onMenu: _togglePause,
      onPress: _onPad,
      onScroll: (delta) {
        if (_paused) return;
        scrollGamepadCard(_cardScroll, delta);
      },
    );
    final minutes = widget.timeLimitMinutes;
    _limit = minutes == null || minutes <= 0 ? null : Duration(minutes: minutes);
    _summaryDecks = widget.custom?.deckIds ?? widget.deckIds;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused) return;
      // Si el tiempo se cumple sin una tarjeta en pantalla (p. ej. esperando
      // a las de aprendizaje), la sesión termina ya.
      if (_timeUp && !_endedByTime && _session != null && _status != SessionStatus.card &&
          _status != SessionStatus.finished) {
        _endByTime();
      } else {
        setState(() {});
      }
    });
    unawaited(_start());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _waitTimer?.cancel();
    _reactTimer?.cancel();
    stopMentorVoice();
    _pad.dispose();
    _resumeFocus.dispose();
    _cardScroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final db = ref.read(databaseProvider);
      final prefs = await db.settings.study();
      final StudySession session;
      final custom = widget.custom;
      final examId = widget.examId;
      if (custom == null && examId != null) {
        final exam = await db.exams.byId(examId);
        if (exam == null) throw StateError('Ese examen ya no existe.');
        final plan = await db.exams.plan(exam, prefs: prefs);
        _title = 'Examen · ${exam.subject}';
        _summaryDecks = exam.deckIds;
        session = await StudySession.scoped(
          db: db,
          scope: await db.exams.scopeOf(exam),
          prefs: prefs,
          newLimit: plan.task(ExamTaskKind.learnNew)?.remaining ?? 0,
          reviewLimit: plan.task(ExamTaskKind.review)?.remaining ?? 0,
        );
      } else if (custom != null) {
        _title = custom.title;
        final boss = custom.boss;
        session = await StudySession.custom(
          db: db,
          cardIds: custom.cardIds,
          prefs: prefs,
          reschedule: boss == null && custom.reschedule,
          rescheduleDue: boss != null,
          singlePass: boss != null,
        );
        if (boss != null) _battle = BossBattleState(boss);
      } else {
        final tree = await db.decks.tree();
        final ids = <String>{for (final id in widget.deckIds) ...tree.subtreeIds(id)};
        final single = widget.deckIds.length == 1 ? tree.deck(widget.deckIds.first) : null;
        _title = single?.name ?? (widget.deckIds.length > 1 ? '${widget.deckIds.length} mazos' : 'Estudiar');
        session = await StudySession.start(
          db: db,
          deckIds: ids,
          prefs: prefs,
          limitDeck: single,
          extraNew: widget.extraNew,
          extraReviews: widget.extraReviews,
        );
      }
      _session = session;
      try {
        _tree = await db.decks.tree();
      } on Object {
        _tree = null;
      }
      // "Continuar donde lo dejaste": solo sesiones que se pueden reabrir
      // con su ruta (no las de una lista de tarjetas concreta). Se reabren
      // sin límite de tiempo.
      if (custom == null) {
        unawaited(rememberSession(db,
            location: studyLocation(widget.deckIds,
                extraNew: widget.extraNew, extraReviews: widget.extraReviews, examId: examId),
            label: _title));
      }
      // XP al empezar, para mostrar en el resumen la ganada en esta sesión.
      try {
        _xpAtStart = (await db.progression.progression(prefs: prefs)).totalXp;
      } on Object {
        _xpAtStart = null;
      }
      _sessionWatch.start();
      await _next();
    } on Object catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _next() async {
    final s = _session;
    if (s == null) return;
    _waitTimer?.cancel();
    final status = await s.next();
    if (!mounted) return;
    setState(() {
      _status = status;
      _showBack = false;
      _preview = null;
    });
    _cardWatch
      ..reset()
      ..start();
    // En el resumen el tiempo de la sesión deja de correr.
    if (status == SessionStatus.finished) {
      _sessionWatch.stop();
      // Terminada de verdad: ya no hay nada que continuar.
      if (widget.custom == null) unawaited(forgetSession(ref.read(databaseProvider)));
      // Combate sin más tarjetas: termina aquí (el jefe resistió).
      if (_battle != null) unawaited(_finishBattle());
    }
    if (status == SessionStatus.waitingForLearning) {
      final due = s.nextLearningDueMs ?? DateTime.now().millisecondsSinceEpoch;
      final wait = math.max(1000, math.min(30000, due - DateTime.now().millisecondsSinceEpoch));
      _waitTimer = Timer(Duration(milliseconds: wait), _next);
    }
    _focus.requestFocus();
  }

  void _reveal() {
    if (_status != SessionStatus.card || _showBack || _paused || _endedByTime || _battleOver) return;
    setState(() {
      _showBack = true;
      _preview = _session?.previewCurrent();
    });
  }

  Future<void> _answer(ReviewRating rating) async {
    final s = _session;
    if (s == null || !_showBack || _busy || _paused || _endedByTime || _battleOver) return;
    setState(() => _busy = true);
    try {
      final item = s.current;
      final facts = item == null
          ? null
          : AnswerFacts(
              rating: rating,
              lapsesBefore: item.card.schedule.lapses,
              stateBefore: item.card.schedule.state,
              topics: item.note.tags,
              // Hora local (solo para frases que hablan de la tarde).
              hour: DateTime.fromMillisecondsSinceEpoch(ref.read(databaseProvider).nowMs()).hour,
            );
      await s.answer(rating, durationMs: _cardWatch.elapsedMilliseconds);
      final tier = _streak.answer(rating);
      if (tier != null) {
        _streakTier = tier;
        _streakSerial++;
      }
      final hit = _milestones.reached(s.summary.answered);
      if (hit != null) {
        _milestone = hit;
        _milestoneSerial++;
      }
      if (facts != null) _react(facts);
      final ask = ref.read(askErrorReasonProvider).value ?? true;
      _askNoteId = rating == ReviewRating.again && ask ? item?.note.id : null;
      final battle = _battle;
      if (battle != null && item != null) {
        _lastHit = battle.apply(item.card.id, rating);
        final o = battle.outcome;
        if (o == BossOutcome.victory || o == BossOutcome.defeat) {
          await _finishBattle();
          return;
        }
      }
      if (_timeUp) {
        _endByTime();
      } else {
        await _next();
      }
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar la respuesta: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Fin del combate: guarda el resultado (sincronizado) y muestra el
  /// resumen. Las tarjetas que no salieron no se tocan.
  Future<void> _finishBattle() async {
    final battle = _battle;
    if (battle == null || _battleOver) return;
    _waitTimer?.cancel();
    _sessionWatch.stop();
    _cardWatch.stop();
    setState(() {
      _battleOver = true;
      _showBack = false;
      _preview = null;
      _askNoteId = null;
    });
    try {
      final result = await ref.read(databaseProvider).bosses.save(battle);
      if (mounted) setState(() => _bossResult = result);
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar el resultado del combate: $e');
    }
  }

  /// Se cumplió el tiempo: resumen, aunque queden tarjetas.
  void _endByTime() {
    _waitTimer?.cancel();
    _sessionWatch.stop();
    _cardWatch.stop();
    setState(() {
      _endedByTime = true;
      _showBack = false;
      _preview = null;
    });
  }

  /// "Seguir 5 minutos más" desde el resumen.
  Future<void> _extendTime() async {
    final limit = _limit;
    if (limit == null) return;
    setState(() {
      _endedByTime = false;
      _limit = limit + const Duration(minutes: 5);
    });
    _sessionWatch.start();
    await _next();
  }

  /// El mentor reacciona a la calificación según su frecuencia (solo
  /// visual: no cambia nada de FSRS).
  void _react(AnswerFacts facts) {
    if (Mentor.isHardRecovered(facts)) _hardRecovered++;
    final game = ref.read(gamePrefsProvider).value ?? const GamePreferences();
    if (!game.showCharacter || _focusMode || !mounted) return;
    final settings = ref.read(mentorSettingsProvider).value ?? const MentorSettings();
    // Con un personaje con voz propia (Alessandro, Hunter, Blair), sus frases
    // (nunca dicen «correcto» ni «incorrecto»: la calificación es
    // dificultad percibida). Cuándo habla el mentor no cambia.
    final voice = voiceOf(ref.read(companionProvider));
    final line = Mentor.onAnswer(
      facts,
      settings,
      _mentorMemory,
      routine: voice?.studyPool,
      contextual: voice?.contextual,
    );
    if (line == null) return;
    if (settings.voice) speakMentor(line.text);
    setState(() {
      _mentorLine = line;
      _reactSerial++;
    });
    _reactTimer?.cancel();
    _reactTimer = Timer(Duration(milliseconds: line.detail == null ? 2600 : 4000), () {
      if (mounted) setState(() => _mentorLine = null);
    });
  }

  /// Comentario del mentor para el resumen. Con un personaje con voz
  /// propia, su despedida (los datos del comentario se conservan).
  MentorLine? _closingLine(StudySession s, {required bool finished}) {
    final facts = SessionFacts(
      answered: s.summary.answered,
      ratings: s.summary.ratings,
      elapsed: _sessionWatch.elapsed,
      hardRecovered: _hardRecovered,
    );
    final base = Mentor.onSessionEnd(facts, mentorSettingsOf(ref));
    final game = ref.read(gamePrefsProvider).value ?? const GamePreferences();
    final voice = game.showCharacter ? voiceOf(ref.read(companionProvider)) : null;
    if (voice == null) return base;
    final hour = DateTime.fromMillisecondsSinceEpoch(ref.read(databaseProvider).nowMs()).hour;
    return voice.sessionEnd(facts, base, finished: finished, hour: hour);
  }

  /// En un combate no se deshace (cada respuesta ya cambió el marcador).
  bool get _canUndo => _battle == null && (_session?.canUndo ?? false);

  Future<void> _undo() async {
    final s = _session;
    if (s == null || !_canUndo || _busy) return;
    setState(() => _busy = true);
    final ok = await s.undo();
    if (ok) _streak.undo();
    if (!mounted) return;
    if (ok && _endedByTime) {
      // Deshacer tras cumplirse el tiempo vuelve a esa tarjeta.
      _endedByTime = false;
      _sessionWatch.start();
    }
    setState(() {
      _busy = false;
      _status = ok ? SessionStatus.card : _status;
      _showBack = false;
      _preview = null;
      _askNoteId = null;
    });
    _cardWatch
      ..reset()
      ..start();
    showMessage(context, 'Última respuesta deshecha');
  }

  /// Sale de la sesión sin calificar la tarjeta en pantalla.
  void _exitSession() {
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  void _toggleFocus() {
    setState(() {
      _focusMode = !_focusMode;
      _focusPref = _focusMode;
      if (_focusMode) _mentorLine = null;
    });
    _focus.requestFocus();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _cardWatch.stop();
      _sessionWatch.stop();
      // El foco va a «Reanudar» para poder seguir solo con el mando.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _paused) _resumeFocus.requestFocus();
      });
    } else {
      _cardWatch.start();
      _sessionWatch.start();
      _focus.requestFocus();
    }
  }

  Future<void> _editCurrent() async {
    final item = _session?.current;
    if (item == null) return;
    _cardWatch.stop();
    await context.push('/nota/${item.note.id}');
    await _session?.reloadCurrent();
    if (!mounted) return;
    if (_session?.current == null) {
      await _next();
    } else {
      setState(() => _preview = _showBack ? _session?.previewCurrent() : null);
      _cardWatch.start();
    }
  }

  Future<void> _suspendCurrent() async {
    final item = _session?.current;
    if (item == null) return;
    await ref.read(databaseProvider).cards.setSuspended([item.card.id], true);
    if (mounted) {
      showMessage(context, 'Tarjeta suspendida',
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => ref.read(databaseProvider).cards.setSuspended([item.card.id], false),
          ));
    }
    await _next();
  }

  void _onPad(PadAction button) {
    if (button == PadAction.pause) {
      _togglePause();
      return;
    }
    if (_paused) return;
    if (button == PadAction.undo) {
      if (_canUndo) unawaited(_undo());
      return;
    }
    if (button == PadAction.reveal) {
      _reveal();
      return;
    }
    if (!_showBack) return;
    final rating = switch (button) {
      PadAction.again => ReviewRating.again,
      PadAction.hard => ReviewRating.hard,
      PadAction.medium => ReviewRating.good,
      PadAction.good => ReviewRating.easy,
      _ => null,
    };
    if (rating != null) unawaited(_answer(rating));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (isGamepadKey(event)) return KeyEventResult.handled;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;
    if (ctrl && key == LogicalKeyboardKey.keyZ) {
      unawaited(_undo());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (_showBack) {
        unawaited(_answer(ReviewRating.good));
      } else {
        _reveal();
      }
      return KeyEventResult.handled;
    }
    final ratingKeys = <LogicalKeyboardKey, ReviewRating>{
      LogicalKeyboardKey.digit1: ReviewRating.again,
      LogicalKeyboardKey.digit2: ReviewRating.hard,
      LogicalKeyboardKey.digit3: ReviewRating.good,
      LogicalKeyboardKey.digit4: ReviewRating.easy,
      LogicalKeyboardKey.numpad1: ReviewRating.again,
      LogicalKeyboardKey.numpad2: ReviewRating.hard,
      LogicalKeyboardKey.numpad3: ReviewRating.good,
      LogicalKeyboardKey.numpad4: ReviewRating.easy,
    };
    final r = ratingKeys[key];
    if (r != null) {
      unawaited(_answer(r));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyU) {
      unawaited(_undo());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyP) {
      _togglePause();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyE) {
      unawaited(_editCurrent());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF) {
      _toggleFocus();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      context.pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  /// Contadores de tarjetas restantes y cronómetro de la barra superior. En
  /// pantallas estrechas se reducen para no desbordar.
  Widget _barStats(BuildContext context, StudySession s, QueueColors q, bool cinematic) {
    final narrow = MediaQuery.sizeOf(context).width < 520;
    final stats = Row(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        label: 'Restantes: ${s.remaining.newCount} nuevas, '
            '${s.remaining.learning} en aprendizaje, ${s.remaining.review} repasos',
        child: ExcludeSemantics(
          child: Row(children: [
            _QueueCount(s.remaining.newCount, q.newCard, current: s.currentKind == QueueKind.newCard),
            _QueueCount(s.remaining.learning, q.learning, current: s.currentKind == QueueKind.learning),
            _QueueCount(s.remaining.review, q.review,
                current: s.currentKind == QueueKind.review || s.currentKind == QueueKind.custom),
          ]),
        ),
      ),
      const SizedBox(width: 8),
      if (cinematic)
        StudyTimerPill(text: _clock(_sessionWatch.elapsed), compact: narrow)
      else
        Text(_clock(_sessionWatch.elapsed),
            style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
      const SizedBox(width: 4),
    ]);
    if (!narrow) return stats;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: FittedBox(fit: BoxFit.scaleDown, child: stats),
    );
  }

  String _subtitle() {
    final battle = _battle;
    if (battle != null) {
      if (_battleOver) return 'Combate terminado';
      return 'Combate · fase ${battle.phaseIndex + 1} de ${battle.setup.phases.length}: ${battle.phase.title}';
    }
    final base = widget.custom != null
        ? 'Repaso personalizado'
        : widget.examId != null
            ? 'Plan de examen · FSRS'
            : 'Estudio libre · sin vidas · FSRS';
    final limit = _limit;
    if (limit == null || _endedByTime) return base;
    if (_timeUp) return 'Tiempo cumplido · responde esta tarjeta';
    return 'Sesión de ${limit.inMinutes} min · quedan ${_clock(limit - _sessionWatch.elapsed)}';
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider).value ?? const AppearancePreferences();
    final s = _session;
    final q = QueueColors.of(context);
    final colors = DistrictColors.of(context);
    final musicLoaded = ref.watch(musicControllerProvider.select((m) => m.current != null));
    final musicPlaying = ref.watch(musicControllerProvider.select((m) => m.playing));
    // Se observa para tenerlo listo al responder «Muy difícil».
    ref.watch(askErrorReasonProvider);
    // Igual con los ajustes del mentor, para la primera respuesta.
    ref.watch(mentorSettingsProvider);
    // La XP se deriva del historial y se recalcula tras cada respuesta: lo
    // que sube es lo que se muestra como «+N XP» (nunca se inventa).
    ref.listen<AsyncValue<Progression>>(progressionProvider, (prev, next) {
      final before = prev?.value?.totalXp;
      final after = next.value?.totalXp;
      if (before == null || after == null || after <= before) return;
      if (!mounted || _status != SessionStatus.card || _endedByTime || _battleOver) return;
      if (!personalizationOf(ref).showGameElements) return;
      setState(() {
        _xpGain = after - before;
        _xpSerial++;
      });
    });
    final narrow = MediaQuery.sizeOf(context).width < 520;
    final showStats = s != null && _status != SessionStatus.finished && !_endedByTime && !_battleOver;
    final progressBar = LinearProgressIndicator(
      // En una sesión por tiempo, la barra muestra el tiempo.
      value: s == null
          ? null
          : _limit != null
              ? (_sessionWatch.elapsed.inMilliseconds / _limit!.inMilliseconds).clamp(0.0, 1.0)
              : s.progress,
      minHeight: 4,
      color: colors.cinematic ? DistrictPalette.fire : null,
      backgroundColor: colors.cinematic ? DistrictPalette.gold.withValues(alpha: 0.16) : null,
      semanticsLabel: 'Progreso de la sesión',
    );
    final statsBelow = narrow && showStats;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: PadExcludedBar(
          excluding: _paused,
          child: AppBar(
          backgroundColor: colors.cinematic ? const Color(0xE60A0D14) : null,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Salir (Esc)',
            icon: const Icon(Icons.close),
            onPressed: () => context.pop(),
          ),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(_title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: colors.cinematic ? displayFont(size: 20, color: colors.text, spacing: 2.2) : null),
            Text(_subtitle(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: colors.muted, letterSpacing: colors.cinematic ? 0.9 : null)),
          ]),
          actions: [
            if (musicLoaded)
              IconButton(
                tooltip: musicPlaying ? 'Pausar música' : 'Reanudar música',
                icon: Icon(musicPlaying ? Icons.music_note_rounded : Icons.music_off_rounded),
                onPressed: ref.read(musicControllerProvider.notifier).toggle,
              ),
            if (s != null && showStats && !narrow) _barStats(context, s, q, colors.cinematic),
            if (!narrow)
              IconButton(
                tooltip: _focusMode ? 'Salir del modo concentración (F)' : 'Modo concentración (F)',
                icon: Icon(_focusMode ? Icons.center_focus_strong : Icons.center_focus_weak),
                isSelected: _focusMode,
                onPressed: _toggleFocus,
              ),
            IconButton(
              tooltip: _battle != null ? 'En un combate no se puede deshacer' : 'Deshacer (Ctrl+Z)',
              icon: const Icon(Icons.undo),
              onPressed: _canUndo && !_busy ? _undo : null,
            ),
            IconButton(
              tooltip: _paused ? 'Reanudar (P)' : 'Pausar (P)',
              icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
              onPressed: _status == SessionStatus.card && !_endedByTime && !_battleOver ? _togglePause : null,
            ),
            PopupMenuButton<String>(
              tooltip: 'Más',
              onSelected: (v) {
                if (v == 'edit') unawaited(_editCurrent());
                if (v == 'suspend') unawaited(_suspendCurrent());
                if (v == 'focus') _toggleFocus();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Editar nota (E)')),
                const PopupMenuItem(value: 'suspend', child: Text('Suspender tarjeta')),
                if (narrow)
                  PopupMenuItem(
                    value: 'focus',
                    child: Text(_focusMode ? 'Salir del modo concentración' : 'Modo concentración'),
                  ),
              ],
            ),
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(statsBelow ? 34 : 4),
            child: statsBelow
                ? Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(height: 30, child: Center(child: _barStats(context, s, q, colors.cinematic))),
                    progressBar,
                  ])
                : progressBar,
          ),
        ),
        ),
        body: Stack(fit: StackFit.expand, children: [
          if (colors.cinematic)
            CinematicScene(background: personalizationOf(ref).background, particles: false, dim: _focusMode ? 0.9 : 0.72),
          SafeArea(child: _body(context, appearance)),
        ]),
      ),
    );
  }

  /// Racha, «+N XP» e hitos sobre la zona de la tarjeta (sin bloquear toques).
  List<Widget> _overlays() {
    if (!personalizationOf(ref).showGameElements) return const [];
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return [
      // Al alcanzar 5, 15, 30, 50, 100 o 200 seguidas: la llama grande. En
      // pantallas anchas va en la columna libre de la derecha; en las demás,
      // abajo, sin tapar los botones.
      if (!_focusMode)
        Positioned(
          right: 0,
          left: wide ? null : 0,
          width: wide ? 300 : null,
          top: wide ? 0 : null,
          bottom: wide ? 0 : 52,
          child: Center(
            child: StudyFlash(
              serial: _streakSerial,
              duration: const Duration(milliseconds: 2800),
              rise: 0,
              child: StudyStreakCelebration(tier: _streakTier, flameSize: wide ? 150 : 96),
            ),
          ),
        ),
      if (_streak.current >= 3)
        Positioned(
          left: 16,
          bottom: 10,
          child: IgnorePointer(child: StudyStreakChip(streak: _streak.current)),
        ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 12,
        child: Center(
          child: StudyFlash(serial: _xpSerial, child: StudyXpGain(amount: _xpGain)),
        ),
      ),
      if (!_focusMode)
        Positioned(
          left: 16,
          right: 16,
          top: 4,
          child: Center(
            child: StudyFlash(
              serial: _milestoneSerial,
              duration: const Duration(milliseconds: 2600),
              rise: 0,
              child: StudyMilestoneBanner(count: _milestone, best: _streak.best),
            ),
          ),
        ),
    ];
  }

  /// Superficie de la tarjeta: en el tema cinematográfico, el marco oscuro con
  /// la insignia del tema; en el clásico, la superficie de siempre.
  Widget _cardSurface(
    BuildContext context, {
    required CardStyle style,
    required String topic,
    required Widget child,
  }) {
    if (DistrictColors.of(context).cinematic) return StudyCardFrame(topic: topic, child: child);
    return FlashcardSurface(style: style, child: child);
  }

  Widget _body(BuildContext context, AppearancePreferences appearance) {
    if (_error != null) {
      return EmptyState(icon: Icons.error_outline, title: 'No se pudo iniciar la sesión', message: '$_error');
    }
    final s = _session;
    if (s == null || _status == null) return const Center(child: CircularProgressIndicator());
    final battle = _battle;
    if (battle != null && _battleOver) {
      return _BossSummary(battle: battle, result: _bossResult, elapsed: _sessionWatch.elapsed);
    }
    if (_endedByTime) {
      return _Summary(
        summary: s.summary,
        elapsed: _sessionWatch.elapsed,
        deckIds: _summaryDecks,
        xpAtStart: _xpAtStart,
        timeLimit: _limit,
        endedByTime: true,
        remaining: s.remaining.dueTotal,
        onExtend: _extendTime,
        mentor: _closingLine(s, finished: false),
        bestStreak: _streak.best,
      );
    }
    switch (_status!) {
      case SessionStatus.finished:
        return _Summary(
          summary: s.summary,
          elapsed: _sessionWatch.elapsed,
          deckIds: _summaryDecks,
          xpAtStart: _xpAtStart,
          timeLimit: _limit,
          mentor: _closingLine(s, finished: true),
          bestStreak: _streak.best,
        );
      case SessionStatus.waitingForLearning:
        final due = s.nextLearningDueMs;
        final mins = due == null
            ? 0
            : ((due - DateTime.now().millisecondsSinceEpoch) / 60000).ceil().clamp(1, 1440);
        return EmptyState(
          icon: Icons.hourglass_top_rounded,
          title: 'Buen trabajo por ahora',
          message: 'Las tarjetas en aprendizaje estarán listas en $mins min. '
              'Esta pantalla continuará sola.',
          action: OutlinedButton(onPressed: () => context.pop(), child: const Text('Terminar por hoy')),
        );
      case SessionStatus.card:
        final item = s.current!;
        if (_paused) {
          return ValueListenableBuilder(
            valueListenable: _pad.family,
            builder: (context, family, _) => StudyPauseMenu(
              resumeFocus: _resumeFocus,
              onResume: _togglePause,
              onExit: _exitSession,
              showPadHints: family != null,
            ),
          );
        }
        final look = personalizationOf(ref);
        final spec = ref.watch(companionProvider);
        final wide = MediaQuery.sizeOf(context).width >= 1100;
        final mentorLine = _mentorLine;
        final reaction = mentorLine == null || _focusMode
            ? null
            : CompanionCallout(
                spec: spec,
                expression: mentorExpression(mentorLine),
                message: mentorLine.text,
                detail: mentorLine.detail,
                serial: _reactSerial,
                size: wide ? 150 : 64,
                bubbleMaxWidth: wide ? 200 : 260,
              );
        final askNote = _askNoteId;
        return Column(children: [
          if (battle != null) _BossHud(battle: battle, lastHit: _lastHit),
          // En pantallas estrechas el personaje aparece en una franja propia
          // (nunca encima de la pregunta, la respuesta o los botones).
          if (!wide)
            AnimatedSize(
              duration: MotionScope.duration(context, const Duration(milliseconds: 200)),
              child: reaction == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: Align(alignment: Alignment.centerLeft, child: reaction)),
            ),
          Expanded(
            child: Stack(children: [
              Positioned.fill(child: Row(children: [
              if (wide) SizedBox(width: 300, child: Align(alignment: Alignment.bottomCenter, child: reaction)),
              Expanded(child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _showBack ? null : _reveal,
              onHorizontalDragEnd: !_showBack
                  ? null
                  : (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v > 600) unawaited(_answer(ReviewRating.good));
                      if (v < -600) unawaited(_answer(ReviewRating.again));
                    },
              child: SingleChildScrollView(
                controller: _cardScroll,
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 900 : 760),
                    child: _cardSurface(
                      context,
                      style: look.cardStyle,
                      topic: _tree?.deck(item.card.deckId)?.name ?? _title,
                      child: AnimatedSize(
                        duration: MotionScope.duration(context, const Duration(milliseconds: 220)),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: MotionScope.duration(context, const Duration(milliseconds: 240)),
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(a), child: child),
                          ),
                          child: DistrictColors.of(context).cinematic
                              ? StudyCardFace(
                                  key: ValueKey('${item.card.id}-$_showBack'),
                                  card: item.card,
                                  note: item.note,
                                  type: item.type,
                                  showBack: _showBack,
                                  textScale: appearance.cardTextScale,
                                )
                              : CardFace(
                                  key: ValueKey('${item.card.id}-$_showBack'),
                                  card: item.card,
                                  note: item.note,
                                  type: item.type,
                                  showBack: _showBack,
                                  textScale: appearance.cardTextScale,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )),
              if (wide) const SizedBox(width: 300),
            ])),
              ..._overlays(),
            ]),
          ),
          if (askNote != null)
            ErrorReasonStrip(
              key: ValueKey(askNote),
              noteId: askNote,
              onDone: () => setState(() => _askNoteId = null),
            ),
          GamepadHint(input: _pad, actions: [
            if (!_showBack) PadAction.reveal else ...[PadAction.again, PadAction.hard, PadAction.medium, PadAction.good],
            if (_canUndo) PadAction.undo, PadAction.pause,
          ]),
          _AnswerBar(
            showBack: _showBack,
            busy: _busy,
            preview: _preview,
            onReveal: _reveal,
            onAnswer: _answer,
            onEdit: () => unawaited(_editCurrent()),
            onSuspend: () => unawaited(_suspendCurrent()),
          ),
        ]);
    }
  }
}

class _QueueCount extends StatelessWidget {
  const _QueueCount(this.value, this.color, {required this.current});
  final int value;
  final Color color;
  final bool current;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Text(
          '$value',
          style: TextStyle(
            color: color,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            decoration: current ? TextDecoration.underline : null,
            decorationThickness: 2,
          ),
        ),
      );
}

class _AnswerBar extends StatelessWidget {
  const _AnswerBar({
    required this.showBack,
    required this.busy,
    required this.preview,
    required this.onReveal,
    required this.onAnswer,
    required this.onEdit,
    required this.onSuspend,
  });

  final bool showBack;
  final bool busy;
  final Map<ReviewRating, ReviewOutcome>? preview;
  final VoidCallback onReveal;
  final void Function(ReviewRating) onAnswer;
  final VoidCallback onEdit;
  final VoidCallback onSuspend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cinematic = DistrictColors.of(context).cinematic;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return Material(
      color: cinematic ? const Color(0xE60A0D14) : scheme.surfaceContainer,
      child: DecoratedBox(
        decoration: cinematic
            ? BoxDecoration(
                border: Border(top: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.35))),
              )
            : const BoxDecoration(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: !showBack ? _reveal(cinematic, narrow) : _ratings(cinematic),
            ),
          ),
        ),
      ),
    );
  }

  Widget _reveal(bool cinematic, bool narrow) {
    if (!cinematic) {
      return SizedBox(
        width: double.infinity,
        height: 56,
        child: FilledButton(
          onPressed: onReveal,
          child: const Text('Mostrar respuesta  ·  Espacio',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: StudyRevealButton(onPressed: onReveal, showKeyHint: !narrow),
        ),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        StudyToolButton(icon: Icons.edit_outlined, tooltip: 'Editar nota (E)', onPressed: onEdit),
        const SizedBox(width: 10),
        StudyToolButton(icon: Icons.visibility_off_outlined, tooltip: 'Suspender tarjeta', onPressed: onSuspend),
      ]),
    ]);
  }

  Widget _ratings(bool cinematic) {
    return Row(children: [
      for (final r in ReviewRating.values) ...[
        if (r != ReviewRating.again) const SizedBox(width: 8),
        Expanded(
          child: cinematic
              ? StudyRatingButton(
                  grade: GameGrade.fromRating(r),
                  intervalLabel: preview?[r]?.interval == null ? null : formatInterval(preview![r]!.interval),
                  tooltip: '${GameGrade.fromRating(r).label} · FSRS ${r.label} (tecla ${r.value})',
                  enabled: !busy,
                  onPressed: () => onAnswer(r),
                )
              : _RatingButton(
                  rating: r,
                  interval: preview?[r]?.interval,
                  enabled: !busy,
                  onPressed: () => onAnswer(r),
                ),
        ),
      ],
    ]);
  }
}

class _RatingButton extends StatelessWidget {
  const _RatingButton({
    required this.rating,
    required this.interval,
    required this.enabled,
    required this.onPressed,
  });

  final ReviewRating rating;
  final Duration? interval;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final grade = GameGrade.fromRating(rating);
    final bg = DistrictPalette.grade(grade);
    final label = interval == null ? grade.label : '${grade.label}\n${formatInterval(interval!)}';
    return Tooltip(
      message: '${grade.label} · FSRS ${rating.label} (tecla ${rating.value})',
      child: SizedBox(
        height: 62,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
            ),
            elevation: 4,
            shadowColor: bg,
          ),
          onPressed: enabled ? onPressed : null,
          child: Text(label,
              textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({
    required this.summary,
    required this.elapsed,
    required this.deckIds,
    this.xpAtStart,
    this.timeLimit,
    this.endedByTime = false,
    this.remaining = 0,
    this.onExtend,
    this.mentor,
    this.bestStreak = 0,
  });
  final SessionSummary summary;

  /// Mejor racha de la sesión (tarjetas recordadas seguidas).
  final int bestStreak;

  /// Comentario del mentor (null = sin comentario).
  final MentorLine? mentor;
  final Duration elapsed;

  /// Objetivo de una sesión por tiempo (null = sin límite).
  final Duration? timeLimit;

  /// Terminó porque se cumplió el tiempo.
  final bool endedByTime;

  /// Tarjetas que quedaban en la sesión.
  final int remaining;

  /// "Seguir 5 minutos más".
  final Future<void> Function()? onExtend;

  /// XP total al empezar la sesión (para "+N XP en esta sesión").
  final int? xpAtStart;

  /// Mazos de la sesión, para "seguir estudiando" (vacío = todos).
  final List<String> deckIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final rate = summary.successRate;
    final game = personalizationOf(ref).showGameElements;
    final progress = game ? ref.watch(progressionProvider).value : null;
    final gained = progress == null || xpAtStart == null ? null : progress.totalXp - xpAtStart!;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.celebration_outlined, size: 64, color: scheme.primary),
            const SizedBox(height: 12),
            Text(
              endedByTime
                  ? '¡Tiempo cumplido!'
                  : summary.answered == 0
                      ? 'Todo al día por hoy'
                      : '¡Sesión terminada!',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (timeLimit != null) ...[
              const SizedBox(height: 6),
              Text(
                endedByTime
                    ? 'Objetivo de ${timeLimit!.inMinutes} min cumplido.'
                    : 'Terminaste antes de los ${timeLimit!.inMinutes} min: no quedaban tarjetas.',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),
            if (summary.answered > 0) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    _line('Respuestas', '${summary.answered}'),
                    _line('Nuevas', '${summary.newSeen}'),
                    _line('Repasos', '${summary.reviewsSeen}'),
                    _line('En aprendizaje', '${summary.learningSeen}'),
                    _line('Tiempo', '${elapsed.inMinutes} min ${elapsed.inSeconds % 60} s'),
                    _line('Aciertos', rate == null ? '—' : '${(rate * 100).round()} %'),
                    if (game && bestStreak >= 2) _line('Mejor racha', '$bestStreak seguidas'),
                    if (elapsed.inSeconds >= 30)
                      _line('Ritmo',
                          '${(summary.answered * 60 / elapsed.inSeconds).toStringAsFixed(1)} tarjetas/min'),
                    const SizedBox(height: 12),
                    StackedBar(parts: [
                      ('Muy difícil', summary.ratings[0], DistrictPalette.veryHard),
                      ('Difícil', summary.ratings[1], DistrictPalette.hard),
                      ('Medio', summary.ratings[2], DistrictPalette.medium),
                      ('Bien', summary.ratings[3], DistrictPalette.good),
                    ]),
                    if (gained != null && progress != null) ...[
                      const SizedBox(height: 12),
                      _line('Experiencia', '+$gained XP · ${progress.rankName}, nivel ${progress.level}'),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Incluye los repasos de hoy, olvidos corregidos, consolidación y misiones.',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ]),
                ),
              ),
              if (mentor case final m?) ...[
                const SizedBox(height: 12),
                MentorNote(line: m, speak: true),
              ],
              const SizedBox(height: 16),
              const LevelUpBanner(),
              const SizedBox(height: 4),
            ],
            if (endedByTime && remaining > 0) ...[
              Text(
                'Te ${remaining == 1 ? 'queda 1 tarjeta' : 'quedan $remaining tarjetas'} de esta sesión. '
                'Puedes seguir ahora o más tarde con «Continuar» en Inicio.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],
            if (rate != null && summary.answered >= 10 && rate < 0.7) ...[
              const Text(
                'Hoy fallaste bastantes: en «Seguir estudiando» puedes repasar las falladas '
                'sin afectar a FSRS.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],
            if (summary.ratings[0] > 0) ...[
              OutlinedButton.icon(
                onPressed: () => context.push('/errores'),
                icon: const Icon(Icons.psychology_alt_outlined),
                label: Text(summary.ratings[0] == 1
                    ? 'Revisar mi error (1 «Muy difícil»)'
                    : 'Revisar mis errores (${summary.ratings[0]} «Muy difícil»)'),
              ),
              const SizedBox(height: 12),
            ],
            if (!endedByTime) ...[
              _TenMore(deckIds: deckIds),
            ],
            if (onExtend != null && remaining > 0) ...[
              FilledButton.icon(
                onPressed: onExtend,
                icon: const Icon(Icons.more_time_rounded),
                label: const Text('Seguir 5 minutos más'),
              ),
              const SizedBox(height: 12),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: ExtraStudyPanel(
                  deckIds: deckIds,
                  onLaunch: (l) => runExtraStudyLaunch(context, ref, l, replace: true),
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () => context.pop(), child: const Text('Terminar por hoy')),
          ]),
        ),
      ),
    );
  }

  Widget _line(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(a)), Text(b, style: const TextStyle(fontWeight: FontWeight.w600))]),
      );
}

/// «Seguir: 10 más». Solo aparece si de verdad quedan tarjetas: primero
/// nuevas que el límite diario dejó fuera y, si no hay, repasos por encima
/// del límite. Amplía solo la siguiente sesión; el límite diario no cambia.
class _TenMore extends ConsumerStatefulWidget {
  const _TenMore({required this.deckIds});

  final List<String> deckIds;

  @override
  ConsumerState<_TenMore> createState() => _TenMoreState();
}

class _TenMoreState extends ConsumerState<_TenMore> {
  late final Future<ExtraStudyScope> _scope = loadExtraStudyScope(ref.read(databaseProvider), widget.deckIds);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ExtraStudyScope>(
      future: _scope,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) return const SizedBox.shrink();
        final newMore = d.counts.newBeyondLimit < 10 ? d.counts.newBeyondLimit : 10;
        final reviewsMore = d.counts.reviewsBeyondLimit < 10 ? d.counts.reviewsBeyondLimit : 10;
        final String label;
        final String location;
        if (newMore > 0) {
          label = newMore == 1 ? 'Seguir: 1 nueva más' : 'Seguir: $newMore nuevas más';
          location = studyLocation(d.roots, extraNew: newMore);
        } else if (reviewsMore > 0) {
          label = reviewsMore == 1 ? 'Seguir: 1 repaso más' : 'Seguir: $reviewsMore repasos más';
          location = studyLocation(d.roots, extraReviews: reviewsMore);
        } else {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton.icon(
              key: const Key('diez-mas'),
              onPressed: () => runExtraStudyLaunch(context, ref, ExtraStudyLaunch.route(location), replace: true),
              icon: const Icon(Icons.local_fire_department_rounded),
              label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        );
      },
    );
  }
}

/// Diálogo para configurar un repaso personalizado.
Future<void> showCustomStudyDialog(BuildContext context, WidgetRef ref, {String? deckId}) async {
  final db = ref.read(databaseProvider);
  final tree = await db.decks.tree();
  final tags = (await db.notes.tagCounts()).keys.toList();
  if (!context.mounted) return;
  String? selectedDeck = deckId;
  String? tag;
  var state = CardFilterState.any;
  var limit = 50.0;
  var shuffle = true;
  var reschedule = false;
  final request = await showDialog<CustomStudyRequest>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return AlertDialog(
        title: const Text('Repaso personalizado'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              LabeledDropdown<String?>(
                label: 'Mazo',
                value: selectedDeck,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Todos los mazos')),
                  for (final n in tree.flatten())
                    DropdownMenuItem(value: n.deck.id, child: Text('${'   ' * n.depth}${n.deck.name}')),
                ],
                onChanged: (v) => setState(() => selectedDeck = v),
              ),
              const SizedBox(height: 12),
              LabeledDropdown<String?>(
                label: 'Etiqueta',
                value: tag,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Cualquiera')),
                  for (final t in tags) DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) => setState(() => tag = v),
              ),
              const SizedBox(height: 12),
              LabeledDropdown<CardFilterState>(
                label: 'Tarjetas',
                value: state,
                items: const [
                  DropdownMenuItem(value: CardFilterState.any, child: Text('Todas')),
                  DropdownMenuItem(value: CardFilterState.review, child: Text('En repaso')),
                  DropdownMenuItem(value: CardFilterState.learning, child: Text('En aprendizaje')),
                  DropdownMenuItem(value: CardFilterState.newCards, child: Text('Nuevas')),
                  DropdownMenuItem(value: CardFilterState.dueToday, child: Text('Pendientes hoy')),
                ],
                onChanged: (v) => setState(() => state = v ?? CardFilterState.any),
              ),
              const SizedBox(height: 12),
              Row(children: [
                const Text('Máximo'),
                Expanded(
                  child: Slider(
                    value: limit,
                    min: 10,
                    max: 300,
                    divisions: 29,
                    label: '${limit.round()}',
                    onChanged: (v) => setState(() => limit = v),
                  ),
                ),
                SizedBox(width: 40, child: Text('${limit.round()}')),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Orden aleatorio'),
                value: shuffle,
                onChanged: (v) => setState(() => shuffle = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Afectar a la programación'),
                subtitle: const Text('Desactivado: practicas sin cambiar los intervalos (recomendado).'),
                value: reschedule,
                onChanged: (v) => setState(() => reschedule = v),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () async {
              final rows = await db.cards.search(CardQuery(
                deckIds: selectedDeck == null ? null : tree.subtreeIds(selectedDeck!),
                tag: tag,
                state: state,
                sort: CardSort.dueAsc,
                limit: shuffle ? 5000 : limit.round(),
                dueBeforeMs: DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
              ));
              final ids = rows.where((r) => !r.suspended).map((r) => r.cardId).toList();
              if (shuffle) ids.shuffle();
              if (!ctx.mounted) return;
              Navigator.pop(
                ctx,
                CustomStudyRequest(cardIds: ids.take(limit.round()).toList(), reschedule: reschedule),
              );
            },
            child: const Text('Empezar'),
          ),
        ],
      );
    }),
  );
  if (request == null || !context.mounted) return;
  if (request.cardIds.isEmpty) {
    showMessage(context, 'No hay tarjetas que cumplan esos criterios.');
    return;
  }
  await context.push('/estudiar', extra: request);
}

/// Marcador del combate: resistencia del jefe, vidas y fase.
class _BossHud extends StatelessWidget {
  const _BossHud({required this.battle, required this.lastHit});

  final BossBattleState battle;

  /// Daño de la última respuesta (null = aún ninguna).
  final int? lastHit;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final hpFrac = battle.maxHp == 0 ? 0.0 : battle.hp / battle.maxHp;
    final hit = lastHit;
    return Semantics(
      label: 'Resistencia del jefe ${battle.hp} de ${battle.maxHp}. '
          'Vidas ${battle.lives} de ${BossRules.lives}. Tarjeta ${battle.answered + 1} de ${battle.total}.',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(children: [
                Icon(Icons.local_fire_department_rounded, color: c.crimson),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          'Resistencia ${battle.hp}/${battle.maxHp}',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.text),
                        ),
                      ),
                      if (hit != null)
                        Text(
                          hit == 0 ? 'Sin daño' : '−$hit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: hit == 0 ? c.muted : c.gold,
                          ),
                        ),
                    ]),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: hpFrac),
                        duration: MotionScope.duration(context, const Duration(milliseconds: 400)),
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          color: c.crimson,
                          backgroundColor: c.muted.withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                for (var i = 0; i < BossRules.lives; i++)
                  Icon(
                    i < battle.lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 20,
                    color: i < battle.lives ? DistrictPalette.veryHard : c.muted,
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumen del combate: resultado, cifras y las tarjetas falladas.
class _BossSummary extends ConsumerWidget {
  const _BossSummary({required this.battle, required this.result, required this.elapsed});

  final BossBattleState battle;
  final BossResult? result;
  final Duration elapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final outcome = battle.outcome ?? BossOutcome.escaped;
    final setup = battle.setup;
    final (icon, title, message) = switch (outcome) {
      BossOutcome.victory => (
          Icons.emoji_events_rounded,
          '¡Victoria!',
          'Derrotaste al ${setup.title}. La victoria da +${BossRules.victoryXp} XP '
              '(una vez por día de estudio).',
        ),
      BossOutcome.defeat => (
          Icons.heart_broken_rounded,
          'Derrota',
          'Te quedaste sin vidas. Las tarjetas que fallaste te dicen exactamente qué repasar.',
        ),
      BossOutcome.escaped => (
          Icons.shield_moon_outlined,
          'El jefe resistió',
          'Respondiste todas las tarjetas, pero le quedó ${battle.hp} de resistencia.',
        ),
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(icon, size: 64, color: outcome == BossOutcome.victory ? c.gold : c.muted),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  _row('Tarjetas respondidas', '${battle.answered} de ${battle.total}'),
                  _row('Aciertos', '${battle.correct}'),
                  _row('Resistencia del jefe', '${battle.hp} de ${battle.maxHp}'),
                  _row('Vidas', '${battle.lives} de ${BossRules.lives}'),
                  _row('Tiempo', '${elapsed.inMinutes} min ${elapsed.inSeconds % 60} s'),
                  const SizedBox(height: 6),
                  Text(
                    result == null
                        ? 'Guardando el resultado…'
                        : 'Resultado guardado en Progreso (se sincroniza con tu cuenta).',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ]),
              ),
            ),
            if (outcome == BossOutcome.victory) ...[const SizedBox(height: 8), const LevelUpBanner()],
            if (battle.missed.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Falladas en el combate', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Clasifica por qué fallaste o haz la recuperación guiada.',
                  style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 8),
              for (final id in battle.missed) _MissedCardTile(cardId: id),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => context.pushReplacement(
                  '/estudiar',
                  extra: CustomStudyRequest(
                    cardIds: battle.missed,
                    title: 'Práctica de las falladas',
                    deckIds: setup.deckIds,
                  ),
                ),
                icon: const Icon(Icons.fitness_center_rounded),
                label: const Text('Practicar las falladas sin afectar a FSRS'),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () => startBossBattle(context, ref, setup.deckIds, replace: true),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Revancha'),
              ),
              FilledButton(onPressed: () => context.pop(), child: const Text('Terminar')),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(a)), Text(b, style: const TextStyle(fontWeight: FontWeight.w600))]),
      );
}

/// Una tarjeta fallada en el combate, con su clasificación.
class _MissedCardTile extends ConsumerStatefulWidget {
  const _MissedCardTile({required this.cardId});
  final String cardId;

  @override
  ConsumerState<_MissedCardTile> createState() => _MissedCardTileState();
}

class _MissedCardTileState extends ConsumerState<_MissedCardTile> {
  StudyItem? _item;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final item = await ref.read(databaseProvider).cards.studyItem(widget.cardId);
    if (mounted) setState(() => _item = item);
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    if (item == null) return const SizedBox.shrink();
    final front = Markup.toPlainText(item.note.field(item.type.sortFieldKey)).trim();
    final type = ErrorType.fromTags(item.note.tags);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(front.isEmpty ? '(sin texto)' : front, maxLines: 2, overflow: TextOverflow.ellipsis),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            PopupMenuButton<String>(
              tooltip: 'Por qué fallaste',
              onSelected: (id) async {
                await classifyError(context, ref, item.note.id, ErrorType.fromId(id));
                await _load();
              },
              itemBuilder: (_) => [
                for (final t in ErrorType.values)
                  PopupMenuItem(value: t.id, child: ListTile(title: Text(t.label), subtitle: Text(t.hint))),
              ],
              child: Chip(label: Text(type?.label ?? 'Clasificar el error')),
            ),
            TextButton(
              onPressed: () => context.push('/recuperar?carta=${Uri.encodeQueryComponent(item.card.id)}'),
              child: const Text('Recuperación guiada'),
            ),
          ]),
        ]),
      ),
    );
  }
}
