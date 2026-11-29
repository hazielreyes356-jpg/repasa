import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/flashcard_surface.dart';
import '../district/motion.dart';
import '../district/scenes.dart';
import '../game/progress_providers.dart';
import '../game/progress_widgets.dart';
import '../music/music_controller.dart';
import '../state/providers.dart';
import '../survival/survival_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/card_view.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'extra_study.dart';

/// Repaso personalizado: tarjetas concretas, sin alterar intervalos salvo
/// que el usuario lo autorice ([reschedule]).
class CustomStudyRequest {
  const CustomStudyRequest({
    required this.cardIds,
    this.reschedule = false,
    this.title = 'Repaso personalizado',
    this.deckIds = const [],
  });
  final List<String> cardIds;
  final bool reschedule;
  final String title;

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
  });

  final List<String> deckIds;
  final CustomStudyRequest? custom;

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
  Map<ReviewRating, ReviewOutcome>? _preview;
  Object? _error;
  String _title = 'Estudiar';
  final _cardWatch = Stopwatch();
  final _sessionWatch = Stopwatch();
  int? _xpAtStart;
  Timer? _ticker;
  Timer? _waitTimer;
  final _focus = FocusNode(debugLabel: 'study');
  CharacterMood? _mood;
  int _reactSerial = 0;
  Timer? _reactTimer;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_paused) setState(() {});
    });
    unawaited(_start());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _waitTimer?.cancel();
    _reactTimer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final db = ref.read(databaseProvider);
      final prefs = await db.settings.study();
      final StudySession session;
      final custom = widget.custom;
      if (custom != null) {
        _title = custom.title;
        session = await StudySession.custom(
          db: db,
          cardIds: custom.cardIds,
          prefs: prefs,
          reschedule: custom.reschedule,
        );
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
    if (status == SessionStatus.finished) _sessionWatch.stop();
    if (status == SessionStatus.waitingForLearning) {
      final due = s.nextLearningDueMs ?? DateTime.now().millisecondsSinceEpoch;
      final wait = math.max(1000, math.min(30000, due - DateTime.now().millisecondsSinceEpoch));
      _waitTimer = Timer(Duration(milliseconds: wait), _next);
    }
    _focus.requestFocus();
  }

  void _reveal() {
    if (_status != SessionStatus.card || _showBack || _paused) return;
    setState(() {
      _showBack = true;
      _preview = _session?.previewCurrent();
    });
  }

  Future<void> _answer(ReviewRating rating) async {
    final s = _session;
    if (s == null || !_showBack || _busy || _paused) return;
    setState(() => _busy = true);
    try {
      await s.answer(rating, durationMs: _cardWatch.elapsedMilliseconds);
      _react(rating);
      await _next();
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar la respuesta: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// El acompañante reacciona a la calificación (solo visual).
  void _react(ReviewRating rating) {
    final game = ref.read(gamePrefsProvider).value ?? const GamePreferences();
    if (!game.showCharacter || !mounted) return;
    setState(() {
      _mood = CharacterMood.forGrade(GameGrade.fromRating(rating));
      _reactSerial++;
    });
    _reactTimer?.cancel();
    _reactTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _mood = null);
    });
  }

  Future<void> _undo() async {
    final s = _session;
    if (s == null || !s.canUndo || _busy) return;
    setState(() => _busy = true);
    final ok = await s.undo();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = ok ? SessionStatus.card : _status;
      _showBack = false;
      _preview = null;
    });
    _cardWatch
      ..reset()
      ..start();
    showMessage(context, 'Última respuesta deshecha');
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _cardWatch.stop();
      _sessionWatch.stop();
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

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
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

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider).value ?? const AppearancePreferences();
    final s = _session;
    final q = QueueColors.of(context);
    final colors = DistrictColors.of(context);
    final musicLoaded = ref.watch(musicControllerProvider.select((m) => m.current != null));
    final musicPlaying = ref.watch(musicControllerProvider.select((m) => m.playing));
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Salir (Esc)',
            icon: const Icon(Icons.close),
            onPressed: () => context.pop(),
          ),
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(_title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: colors.cinematic ? displayFont(size: 19, color: colors.text) : null),
            Text(widget.custom == null ? 'Estudio libre · sin vidas · FSRS' : 'Repaso personalizado',
                style: TextStyle(fontSize: 11.5, color: colors.muted)),
          ]),
          actions: [
            if (musicLoaded)
              IconButton(
                tooltip: musicPlaying ? 'Pausar música' : 'Reanudar música',
                icon: Icon(musicPlaying ? Icons.music_note_rounded : Icons.music_off_rounded),
                onPressed: ref.read(musicControllerProvider.notifier).toggle,
              ),
            if (s != null && _status != SessionStatus.finished) ...[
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
              Text(_clock(_sessionWatch.elapsed),
                  style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            ],
            IconButton(
              tooltip: 'Deshacer (Ctrl+Z)',
              icon: const Icon(Icons.undo),
              onPressed: s != null && s.canUndo && !_busy ? _undo : null,
            ),
            IconButton(
              tooltip: _paused ? 'Reanudar (P)' : 'Pausar (P)',
              icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
              onPressed: _status == SessionStatus.card ? _togglePause : null,
            ),
            PopupMenuButton<String>(
              tooltip: 'Más',
              onSelected: (v) {
                if (v == 'edit') unawaited(_editCurrent());
                if (v == 'suspend') unawaited(_suspendCurrent());
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Editar nota (E)')),
                const PopupMenuItem(value: 'suspend', child: Text('Suspender tarjeta')),
              ],
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
              value: s == null ? null : s.progress,
              minHeight: 4,
              semanticsLabel: 'Progreso de la sesión',
            ),
          ),
        ),
        body: Stack(fit: StackFit.expand, children: [
          if (colors.cinematic)
            CinematicScene(background: personalizationOf(ref).background, particles: false, dim: 0.72),
          SafeArea(child: _body(context, appearance)),
        ]),
      ),
    );
  }

  Widget _body(BuildContext context, AppearancePreferences appearance) {
    if (_error != null) {
      return EmptyState(icon: Icons.error_outline, title: 'No se pudo iniciar la sesión', message: '$_error');
    }
    final s = _session;
    if (s == null || _status == null) return const Center(child: CircularProgressIndicator());
    switch (_status!) {
      case SessionStatus.finished:
        return _Summary(
          summary: s.summary,
          elapsed: _sessionWatch.elapsed,
          deckIds: widget.custom?.deckIds ?? widget.deckIds,
          xpAtStart: _xpAtStart,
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
          return EmptyState(
            icon: Icons.pause_circle_outline,
            title: 'Sesión en pausa',
            message: 'El tiempo no corre mientras está en pausa.',
            action: FilledButton.icon(
              onPressed: _togglePause,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Reanudar'),
            ),
          );
        }
        final look = personalizationOf(ref);
        final spec = ref.watch(companionProvider);
        final wide = MediaQuery.sizeOf(context).width >= 1100;
        final mood = _mood;
        final reaction = mood == null
            ? null
            : CompanionCallout(
                spec: spec,
                expression: mood.expression,
                message: mood.message,
                serial: _reactSerial,
                size: wide ? 150 : 64,
                bubbleMaxWidth: wide ? 200 : 260,
              );
        return Column(children: [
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
            child: Row(children: [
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
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: FlashcardSurface(
                      style: look.cardStyle,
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
                          child: CardFace(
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
            ]),
          ),
          _AnswerBar(
            showBack: _showBack,
            busy: _busy,
            preview: _preview,
            onReveal: _reveal,
            onAnswer: _answer,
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
  });

  final bool showBack;
  final bool busy;
  final Map<ReviewRating, ReviewOutcome>? preview;
  final VoidCallback onReveal;
  final void Function(ReviewRating) onAnswer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: DistrictColors.of(context).cinematic ? const Color(0xE6101319) : scheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: !showBack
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
                    for (final r in ReviewRating.values) ...[
                      if (r != ReviewRating.again) const SizedBox(width: 8),
                      Expanded(
                        child: _RatingButton(
                          rating: r,
                          interval: preview?[r]?.interval,
                          enabled: !busy,
                          onPressed: () => onAnswer(r),
                        ),
                      ),
                    ],
                  ]),
          ),
        ),
      ),
    );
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
  const _Summary({required this.summary, required this.elapsed, required this.deckIds, this.xpAtStart});
  final SessionSummary summary;
  final Duration elapsed;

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
              summary.answered == 0 ? 'Todo al día por hoy' : '¡Sesión terminada!',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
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
              const SizedBox(height: 16),
              const LevelUpBanner(),
              const SizedBox(height: 4),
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
