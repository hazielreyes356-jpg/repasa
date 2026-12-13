import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../input/gamepad_input.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'eval_common.dart';
import 'eval_providers.dart';

/// Pantalla del examen: una pregunta a la vez, con temporizador basado en la
/// hora de vencimiento (sobrevive a cerrar la app), navegador, marcas,
/// confianza y guardado automático de cada acción.
class ExamRunScreen extends ConsumerStatefulWidget {
  const ExamRunScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<ExamRunScreen> createState() => _ExamRunScreenState();
}

class _ExamRunScreenState extends ConsumerState<ExamRunScreen> with WidgetsBindingObserver {
  late final RepasaDatabase _db;
  late final EvaluationRepository _ev;
  final _focus = FocusNode(debugLabel: 'examen');
  late final GamepadInput _pad;
  final _questionScroll = ScrollController();
  int _padOption = 0;
  int _padPosition = -1;
  bool _padBusy = false;
  final _watch = Stopwatch();
  Timer? _ticker;

  EvalSession? _session;
  List<EvalAnswer> _answers = const [];
  int _pos = 0;
  String? _error;
  bool _busy = false;
  bool _submitting = false;
  bool _warned5 = false;
  bool _warned1 = false;

  EvalConfig get _cfg => _session!.config;
  bool get _immediate => _cfg.feedback == EvalFeedback.immediate;
  EvalAnswer get _current => _answers[_pos];

  @override
  void initState() {
    super.initState();
    _pad = GamepadInput(
      mode: PadMode.exam,
      onScroll: (delta) => scrollGamepadCard(_questionScroll, delta),
      isActive: () => mounted && gamepadRouteActive(context) && !_busy && !_padBusy &&
          !_submitting && _session?.isOpen == true && _answers.isNotEmpty && _error == null,
      owns: () => mounted && gamepadRouteActive(context) && !_submitting &&
          _session?.isOpen == true && _answers.isNotEmpty && _error == null,
      onPress: (button) => unawaited(_onPad(button)),
    );
    _db = ref.read(databaseProvider);
    _ev = _db.evaluation;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    unawaited(_flushTime());
    _pad.dispose();
    _questionScroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      unawaited(_flushTime());
      _watch.stop();
    } else if (state == AppLifecycleState.resumed) {
      _watch.start();
      _tick();
    }
  }

  Future<void> _load() async {
    try {
      final s = await _ev.session(widget.sessionId);
      if (!mounted) return;
      if (s == null) {
        setState(() => _error = 'Este examen ya no existe.');
        return;
      }
      if (!s.isOpen || s.isExpired(_db.nowMs())) {
        if (s.isOpen) await _ev.submit(s.id);
        if (mounted) context.pushReplacement('/evaluacion/resultado/${s.id}');
        return;
      }
      final answers = await _ev.answers(s.id);
      if (!mounted) return;
      if (answers.isEmpty) {
        setState(() => _error = 'Este examen no tiene preguntas.');
        return;
      }
      setState(() {
        _session = s;
        _answers = answers;
        _pos = s.currentPosition.clamp(0, answers.length - 1).toInt();
      });
      _watch
        ..reset()
        ..start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _focus.requestFocus();
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Tiempo dedicado a una pregunta, contando lo que aún no se guardó.
  int _spent(EvalAnswer a) => a.timeSpentMs + (a.position == _pos ? _watch.elapsedMilliseconds : 0);

  bool _lockedByTime(EvalAnswer a) {
    final per = _cfg.perQuestionSeconds;
    return per != null && _spent(a) >= per * 1000;
  }

  /// Etapas de los casos progresivos (se deduce de las respuestas).
  CaseStageGate get _gate => CaseStageGate.of(_answers);

  bool _locked(EvalAnswer a) =>
      _lockedByTime(a) || (_immediate && a.firstSelectedKey != null) || _gate.frozen(a);

  void _tick() {
    final s = _session;
    if (s == null || _submitting || !mounted) return;
    final rem = s.remainingMs(_db.nowMs());
    if (rem != null) {
      if (rem <= 0) {
        unawaited(_submit(auto: true));
        return;
      }
      final total = s.expiresAt! - s.startedAt;
      if (!_warned5 && rem <= 5 * 60000 && total > 6 * 60000) {
        _warned5 = true;
        showMessage(context, 'Quedan 5 minutos.');
      }
      if (!_warned1 && rem <= 60000 && total > 2 * 60000) {
        _warned1 = true;
        showMessage(context, 'Queda 1 minuto.');
      }
    }
    final per = _cfg.perQuestionSeconds;
    if (per != null && !_busy) {
      final a = _current;
      final answeredBefore = _immediate && a.firstSelectedKey != null;
      if (!answeredBefore && a.timeSpentMs < per * 1000 && _spent(a) >= per * 1000) {
        unawaited(_questionTimeUp());
      }
    }
    // Guarda el tiempo cada 15 s por si la app se cierra de golpe.
    if (_watch.elapsedMilliseconds >= 15000) unawaited(_flushTime());
    setState(() {});
  }

  Future<void> _flushTime() async {
    final s = _session;
    if (s == null) return;
    final ms = _watch.elapsedMilliseconds;
    if (ms <= 0) return;
    final running = _watch.isRunning;
    _watch.reset();
    if (running) _watch.start();
    final pos = _pos;
    try {
      await _ev.addTime(s.id, pos, ms);
      await _refreshAnswer(pos);
    } on Object {
      // Si falla, solo se pierde ese tiempo; las respuestas están guardadas.
    }
  }

  Future<void> _refreshAnswer(int pos) async {
    final s = _session;
    if (s == null) return;
    final a = await _ev.answerAt(s.id, pos);
    if (a == null || !mounted) return;
    setState(() {
      _answers = [for (final x in _answers) x.position == pos ? a : x];
    });
  }

  Future<void> _questionTimeUp() async {
    await _flushTime();
    if (!mounted) return;
    if (_pos < _answers.length - 1) {
      showMessage(context, 'Se acabó el tiempo de la pregunta ${_pos + 1}.');
      await _goTo(_pos + 1, force: true);
    }
  }

  Future<void> _select(String key) async {
    final s = _session;
    if (s == null || _busy || _submitting) return;
    final a = _current;
    if (_locked(a)) return;
    setState(() => _busy = true);
    final ms = _watch.elapsedMilliseconds;
    _watch
      ..reset()
      ..start();
    try {
      final updated = await _ev.select(s.id, _pos, key, addTimeMs: ms);
      if (!mounted) return;
      setState(() => _answers = [for (final x in _answers) x.position == updated.position ? updated : x]);
    } on EvalStateException catch (e) {
      if (!mounted) return;
      showMessage(context, e.message);
      final now = await _ev.session(s.id);
      if (mounted && now != null && !now.isOpen) context.pushReplacement('/evaluacion/resultado/${s.id}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setConfidence(EvalConfidence? c) async {
    final s = _session;
    if (s == null || _locked(_current)) return;
    try {
      await _ev.setConfidence(s.id, _pos, c);
      await _refreshAnswer(_pos);
    } on EvalStateException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _toggleFlag() async {
    final s = _session;
    if (s == null) return;
    try {
      await _ev.setFlag(s.id, _pos, !_current.flagged);
      await _refreshAnswer(_pos);
    } on EvalStateException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _clear() async {
    final s = _session;
    if (s == null || _immediate || _locked(_current)) return;
    await _ev.clearSelection(s.id, _pos);
    await _refreshAnswer(_pos);
  }

  bool _canGoTo(int pos) {
    if (pos < 0 || pos >= _answers.length || pos == _pos) return false;
    // Una etapa del caso que aún no se revela se abre con «Continuar el caso».
    if (_gate.hidden(_answers[pos])) return false;
    return _cfg.freeNavigation || pos > _pos;
  }

  /// Revela la siguiente etapa del caso actual y va a su primera pregunta.
  /// Las respuestas de la etapa anterior ya no se cambian.
  Future<void> _continueCase() async {
    final a = _current;
    final gate = _gate;
    final next = gate.nextStage(a);
    if (next == null) return;
    final target = CaseStageGate.firstPositionOf(_answers, a, next);
    if (target == null) return;
    final blanks = CaseStageGate.blanksInStage(_answers, a, gate.revealedFor(a));
    final ok = await confirmDialog(
      context,
      title: 'Continuar el caso',
      message: '${blanks == 0 ? '' : 'Te ${blanks == 1 ? 'queda 1 pregunta' : 'quedan $blanks preguntas'} '
          'de esta etapa en blanco. '}Verás información nueva del caso y ya no podrás cambiar '
          'las respuestas de esta etapa.',
      confirmLabel: 'Continuar',
    );
    if (!ok || !mounted) return;
    await _goTo(target, force: true);
  }

  Future<void> _goTo(int pos, {bool force = false}) async {
    final s = _session;
    if (s == null) return;
    if (!force && !_canGoTo(pos)) return;
    if (pos < 0 || pos >= _answers.length) return;
    await _flushTime();
    if (!mounted) return;
    if (_gate.hidden(_answers[pos])) {
      // Revelar la etapa queda guardado (un instante de tiempo en su primera
      // pregunta), así sigue igual al volver o en otro dispositivo.
      try {
        await _ev.addTime(s.id, pos, 1);
        await _refreshAnswer(pos);
      } on EvalStateException {
        return;
      }
      if (!mounted) return;
    }
    setState(() {
      _pos = pos;
      _padPosition = -1;
      _padOption = 0;
    });
    _watch
      ..reset()
      ..start();
    try {
      await _ev.setPosition(s.id, pos);
    } on EvalStateException {
      // El examen se cerró en otro dispositivo; el temporizador lo detectará.
    }
  }

  Future<void> _confirmSubmit() async {
    final answered = _answers.where((a) => a.answered).length;
    final blank = _answers.length - answered;
    final flagged = _answers.where((a) => a.flagged).length;
    final ok = await confirmDialog(
      context,
      title: 'Entregar examen',
      message: 'Respondiste $answered de ${_answers.length}.'
          '${blank > 0 ? ' $blank en blanco (cuentan como no acertadas).' : ''}'
          '${flagged > 0 ? ' Tienes $flagged marcadas para revisar.' : ''}'
          '\n\nDespués de entregar ya no se pueden cambiar las respuestas.',
      confirmLabel: 'Entregar',
    );
    if (ok) await _submit();
  }

  Future<void> _submit({bool auto = false}) async {
    final s = _session;
    if (s == null || _submitting) return;
    _submitting = true;
    _ticker?.cancel();
    await _flushTime();
    try {
      await _ev.submit(s.id);
    } on Object catch (e) {
      _submitting = false;
      if (mounted) showMessage(context, 'No se pudo entregar: $e');
      return;
    }
    if (!mounted) return;
    if (auto) showMessage(context, 'Se acabó el tiempo: el examen se entregó con lo que respondiste.');
    context.pushReplacement('/evaluacion/resultado/${s.id}');
  }

  Future<void> _leave() async {
    final s = _session;
    final timed = s?.expiresAt != null;
    final ok = s == null ||
        await confirmDialog(
          context,
          title: 'Salir del examen',
          message: 'Tus respuestas están guardadas y puedes continuar después, en este o en otro dispositivo.'
              '${timed ? ' El tiempo sigue corriendo: al vencer, el examen se entrega solo.' : ''}',
          confirmLabel: 'Salir',
        );
    if (!ok || !mounted) return;
    await _flushTime();
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/evaluacion');
    }
  }

  int get _padCursor => _padPosition == _pos ? _padOption : 0;

  Future<void> _onPad(PadAction button) async {
    final order = _current.optionsOrder;
    if (order.isEmpty) return;
    if (button == PadAction.optionUp || button == PadAction.optionDown) {
      setState(() {
        _padOption = (_padCursor + (button == PadAction.optionDown ? 1 : -1))
            .clamp(0, order.length - 1).toInt();
        _padPosition = _pos;
      });
      return;
    }
    _padBusy = true;
    try {
      switch (button) {
        case PadAction.confirm:
          if (!_locked(_current) && _padCursor < order.length) {
            await _select(order[_padCursor]);
          }
          break;
        case PadAction.previous:
        case PadAction.previousAlt:
          await _goTo(_pos - 1);
          break;
        case PadAction.next:
        case PadAction.nextAlt:
          await _goTo(_pos + 1);
          break;
        case PadAction.flag:
          await _toggleFlag();
          break;
        case PadAction.clear:
          await _clear();
          break;
        default:
          return;
      }
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo realizar la acción: $e');
    } finally {
      _padBusy = false;
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (isGamepadKey(e)) return KeyEventResult.handled;
    if (e is! KeyDownEvent || _session == null) return KeyEventResult.ignored;
    // No interferir si se está escribiendo en un campo de texto.
    final focused = FocusManager.instance.primaryFocus?.context?.widget;
    if (focused is EditableText) return KeyEventResult.ignored;
    final k = e.logicalKey;
    const letters = [
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyB,
      LogicalKeyboardKey.keyC,
      LogicalKeyboardKey.keyD,
      LogicalKeyboardKey.keyE,
    ];
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
    ];
    const numpad = [
      LogicalKeyboardKey.numpad1,
      LogicalKeyboardKey.numpad2,
      LogicalKeyboardKey.numpad3,
      LogicalKeyboardKey.numpad4,
      LogicalKeyboardKey.numpad5,
    ];
    var index = letters.indexOf(k);
    if (index < 0) index = digits.indexOf(k);
    if (index < 0) index = numpad.indexOf(k);
    if (index >= 0) {
      final order = _current.optionsOrder;
      if (index < order.length) unawaited(_select(order[index]));
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight) {
      unawaited(_goTo(_pos + 1));
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft) {
      unawaited(_goTo(_pos - 1));
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyF) {
      unawaited(_toggleFlag());
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      unawaited(_leave());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Examen')),
        body: EmptyState(icon: Icons.error_outline, title: 'No se pudo abrir el examen', message: _error),
      );
    }
    if (s == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Salir (Esc)',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => unawaited(_leave()),
            ),
            title: Text(s.name, overflow: TextOverflow.ellipsis),
            actions: [
              _TimerChip(remainingMs: s.remainingMs(_db.nowMs())),
              if (!wide)
                IconButton(
                  tooltip: 'Navegador de preguntas',
                  icon: const Icon(Icons.grid_view_rounded),
                  onPressed: _openNavigator,
                ),
              const SizedBox(width: 6),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(
                value: _answers.isEmpty ? 0 : _answers.where((a) => a.answered).length / _answers.length,
                minHeight: 4,
              ),
            ),
          ),
          body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _questionView(context)),
            if (wide)
              SizedBox(
                width: 300,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
                  child: GlassPanel(child: _navigator(context, closeOnTap: false)),
                ),
              ),
          ]),
          bottomNavigationBar: _bottomBar(context),
        ),
      ),
    );
  }

  Widget _questionView(BuildContext context) {
    final c = DistrictColors.of(context);
    final a = _current;
    final snap = a.snapshot;
    final locked = _locked(a);
    final revealed = _immediate && a.firstSelectedKey != null;
    final per = _cfg.perQuestionSeconds;
    final graded = a.gradedKey(_cfg.feedback);
    return SingleChildScrollView(
      controller: _questionScroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: ReadingWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(
                'Pregunta ${_pos + 1} de ${_answers.length}'
                '${snap.topicPath.isEmpty ? '' : ' · ${snap.topicPath}'}',
                style: TextStyle(color: c.muted),
              ),
            ),
            IconButton(
              tooltip: a.flagged ? 'Quitar marca (F)' : 'Marcar para revisar (F)',
              onPressed: () => unawaited(_toggleFlag()),
              icon: Icon(a.flagged ? Icons.flag_rounded : Icons.outlined_flag_rounded,
                  color: a.flagged ? c.gold : c.muted),
            ),
          ]),
          if (per != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _QuestionClock(spentMs: _spent(a), limitMs: per * 1000),
            ),
          if (snap.caseData != null)
            CasePanel(data: snap.caseData!, revealUpTo: snap.progressiveCase ? _gate.revealedFor(a) : null),
          MarkupView(snap.stem, style: const TextStyle(fontSize: 18, height: 1.4)),
          const SizedBox(height: 16),
          if (_cfg.confidenceEnabled) ...[
            Text('¿Qué tan seguro estás?', style: TextStyle(color: c.muted, fontSize: 12.5)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final conf in EvalConfidence.values)
                ChoiceChip(
                  label: Text(conf.label),
                  selected: a.confidence == conf,
                  onSelected: locked ? null : (on) => unawaited(_setConfidence(on ? conf : null)),
                ),
            ]),
            const SizedBox(height: 14),
          ],
          GamepadHint(
            input: _pad,
            actions: const [PadAction.optionUp, PadAction.optionDown, PadAction.confirm, PadAction.previous, PadAction.next, PadAction.flag, PadAction.clear],
            cursor: _padCursor < a.optionsOrder.length ? optionKeys[_padCursor] : '—',
          ),
          for (var i = 0; i < a.optionsOrder.length; i++)
            if (snap.option(a.optionsOrder[i]) case final QuestionOption o)
              OptionTile(
                letter: optionKeys[i],
                text: o.text,
                mark: revealed
                    ? (o.key == snap.answer
                        ? (o.key == graded ? OptionMark.correct : OptionMark.missedCorrect)
                        : (o.key == graded ? OptionMark.wrong : OptionMark.none))
                    : (o.key == a.selectedKey ? OptionMark.selected : OptionMark.none),
                onTap: locked ? null : () => unawaited(_select(o.key)),
              ),
          if (!_immediate && a.selectedKey != null && !locked)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => unawaited(_clear()),
                icon: const Icon(Icons.backspace_outlined, size: 18),
                label: const Text('Dejar en blanco'),
              ),
            ),
          if (_lockedByTime(a) && !revealed)
            Text('Se acabó el tiempo de esta pregunta.', style: TextStyle(color: c.muted)),
          if (_gate.frozen(a))
            Text('Esta etapa del caso ya pasó: su respuesta queda como estaba.', style: TextStyle(color: c.muted)),
          if (revealed) ...[
            const SizedBox(height: 6),
            ExplanationPanel(snapshot: snap, selectedKey: graded, letterOf: a.displayLetter),
          ],
        ]),
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    final last = _pos == _answers.length - 1;
    // La siguiente pregunta es de una etapa del caso que aún no se ve.
    final nextStage = !last && _gate.hidden(_answers[_pos + 1]);
    // En teléfonos los botones de navegación quedan solo con icono.
    final narrow = MediaQuery.sizeOf(context).width < 560;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Row(children: [
          if (_cfg.freeNavigation)
            narrow
                ? IconButton(
                    tooltip: 'Anterior (←)',
                    onPressed: _pos > 0 ? () => unawaited(_goTo(_pos - 1)) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  )
                : OutlinedButton.icon(
                    onPressed: _pos > 0 ? () => unawaited(_goTo(_pos - 1)) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Anterior'),
                  ),
          const Spacer(),
          if (nextStage)
            FilledButton.tonalIcon(
              onPressed: () => unawaited(_continueCase()),
              icon: const Icon(Icons.fast_forward_rounded),
              label: Text(narrow ? 'Continuar' : 'Continuar el caso'),
            )
          else if (!last)
            narrow
                ? Tooltip(
                    message: 'Siguiente (→)',
                    child: FilledButton.tonal(
                      onPressed: () => unawaited(_goTo(_pos + 1)),
                      child: const Icon(Icons.chevron_right_rounded),
                    ),
                  )
                : FilledButton.tonalIcon(
                    onPressed: () => unawaited(_goTo(_pos + 1)),
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Siguiente'),
                  ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _submitting ? null : () => unawaited(_confirmSubmit()),
            icon: const Icon(Icons.task_alt_rounded),
            label: const Text('Entregar'),
          ),
        ]),
      ),
    );
  }

  void _openNavigator() {
    unawaited(showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: _navigator(ctx, closeOnTap: true),
        ),
      ),
    ));
  }

  Widget _navigator(BuildContext context, {required bool closeOnTap}) {
    final c = DistrictColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Preguntas', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final a in _answers)
          _NavCell(
            number: a.position + 1,
            state: navStateOf(a, isCurrent: a.position == _pos),
            enabled: a.position == _pos || _canGoTo(a.position),
            onTap: () {
              if (closeOnTap) Navigator.of(context).pop();
              unawaited(_goTo(a.position));
            },
          ),
      ]),
      const SizedBox(height: 12),
      const _NavLegend(),
      if (!_cfg.freeNavigation) ...[
        const SizedBox(height: 8),
        Text('En este modo no se vuelve a preguntas anteriores.', style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    ]);
  }
}

class _NavCell extends StatelessWidget {
  const _NavCell({required this.number, required this.state, required this.enabled, required this.onTap});

  final int number;
  final EvalNavState state;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final (IconData? icon, String label) = navLook(state);
    final current = state == EvalNavState.current;
    final answered = state == EvalNavState.answered || state == EvalNavState.answeredFlagged;
    final flagged = state == EvalNavState.flagged || state == EvalNavState.answeredFlagged;
    return Semantics(
      button: true,
      label: 'Pregunta $number, $label',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: answered ? c.accent.withValues(alpha: 0.25) : null,
            borderRadius: BorderRadius.circular(current ? 23 : 8),
            border: Border.all(color: current ? c.gold : c.panelBorder, width: current ? 2.5 : 1),
          ),
          child: Stack(children: [
            Center(
              child: Text(
                '$number',
                style: TextStyle(fontWeight: current ? FontWeight.w800 : FontWeight.w500, color: c.text),
              ),
            ),
            if (icon != null)
              Positioned(right: 2, top: 2, child: Icon(icon, size: 12, color: flagged ? c.gold : c.muted)),
          ]),
        ),
      ),
    );
  }
}

/// Icono y texto de cada estado del navegador.
(IconData?, String) navLook(EvalNavState s) => switch (s) {
      EvalNavState.current => (Icons.my_location_rounded, 'actual'),
      EvalNavState.answered => (Icons.check_rounded, 'respondida'),
      EvalNavState.flagged => (Icons.outlined_flag_rounded, 'marcada sin responder'),
      EvalNavState.answeredFlagged => (Icons.flag_rounded, 'respondida y marcada'),
      EvalNavState.skipped => (Icons.remove_rounded, 'vista sin responder'),
      EvalNavState.unseen => (null, 'sin ver'),
    };

class _NavLegend extends StatelessWidget {
  const _NavLegend();

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Wrap(spacing: 12, runSpacing: 4, children: [
      for (final s in EvalNavState.values)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(navLook(s).$1 ?? Icons.crop_square_rounded, size: 14, color: c.muted),
          const SizedBox(width: 4),
          Flexible(child: Text(navLook(s).$2, style: TextStyle(fontSize: 12, color: c.muted))),
        ]),
    ]);
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({required this.remainingMs});

  final int? remainingMs;

  @override
  Widget build(BuildContext context) {
    final r = remainingMs;
    if (r == null) return const SizedBox.shrink();
    final c = DistrictColors.of(context);
    final low = r <= 5 * 60000;
    return Semantics(
      label: 'Tiempo restante ${formatDuration(r)}',
      child: Chip(
        avatar: Icon(Icons.timer_outlined, size: 18, color: low ? wrongColor : c.text),
        label: Text(
          formatDuration(r),
          style: TextStyle(
            fontFeatures: const [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w700,
            color: low ? wrongColor : c.text,
          ),
        ),
      ),
    );
  }
}

class _QuestionClock extends StatelessWidget {
  const _QuestionClock({required this.spentMs, required this.limitMs});

  final int spentMs;
  final int limitMs;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final left = (limitMs - spentMs).clamp(0, limitMs).toInt();
    final frac = limitMs == 0 ? 0.0 : left / limitMs;
    return Row(children: [
      Icon(Icons.hourglass_bottom_rounded, size: 16, color: frac < 0.25 ? wrongColor : c.muted),
      const SizedBox(width: 6),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: frac, minHeight: 6),
        ),
      ),
      const SizedBox(width: 8),
      Text('${(left / 1000).ceil()} s', style: TextStyle(color: c.muted)),
    ]);
  }
}
