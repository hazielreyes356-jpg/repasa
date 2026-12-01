import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/flashcard_surface.dart';
import '../mentor/mentor_providers.dart';
import '../mentor/mentor_widgets.dart';
import '../screens/study_screen.dart';
import '../state/providers.dart';
import '../widgets/card_view.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'errors_screen.dart';

/// "hoy", "mañana", "el 3/12/2026 (en 4 días)".
String dueLabel(int dueMs, {DateTime? now}) {
  final due = DateTime.fromMillisecondsSinceEpoch(dueMs);
  final n = now ?? DateTime.now();
  final days = DateTime(due.year, due.month, due.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (days < 0) return 'ya le toca (está pendiente)';
  if (days == 0) return 'hoy';
  if (days == 1) return 'mañana';
  return 'el ${due.day}/${due.month}/${due.year} (en $days días)';
}

/// Cómo se plantea la pregunta del paso 3.
enum _AltKind { sibling, inverse, same }

/// RECUPERACIÓN GUIADA para una tarjeta olvidada varias veces, en cuatro
/// pasos: explicación, con tus palabras, otra pregunta y la próxima
/// recuperación que programa FSRS. Nada de esto cambia los intervalos: la
/// pregunta del paso 3 se registra como práctica.
class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({super.key, required this.cardId});

  final String cardId;

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  static const _steps = ['Explicación', 'Con tus palabras', 'Otra pregunta', 'Nueva recuperación'];

  StudyItem? _item;
  Object? _error;
  bool _loading = true;
  int _step = 0;

  // Paso 2
  final _words = TextEditingController();
  bool _appendToNote = true;
  bool _saving = false;
  bool _wordsSaved = false;

  // Paso 3
  _AltKind _altKind = _AltKind.same;
  StudyItem? _alt;
  bool _altRevealed = false;
  ReviewRating? _selfGrade;

  /// Comentario del mentor según cómo fue la pregunta distinta.
  MentorLine? _mentorLine;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = ref.read(databaseProvider);
      final item = await db.cards.studyItem(widget.cardId);
      if (item == null) throw StateError('Esa tarjeta ya no existe.');
      // Paso 3: otra tarjeta de la misma nota (p. ej. la inversa o otra
      // omisión); si no hay, la pregunta al revés; si tampoco, la misma.
      StudyItem? alt;
      var kind = _AltKind.same;
      for (final c in await db.cards.forNote(item.note.id)) {
        if (c.id == item.card.id || c.suspended) continue;
        alt = await db.cards.studyItem(c.id);
        if (alt != null) {
          kind = _AltKind.sibling;
          break;
        }
      }
      if (alt == null && _canInvert(item)) kind = _AltKind.inverse;
      if (!mounted) return;
      setState(() {
        _item = item;
        _alt = alt ?? item;
        _altKind = kind;
        _loading = false;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  static CardTemplate? _template(StudyItem i) {
    if (i.type.kind == NoteKind.cloze || i.type.templates.isEmpty) return null;
    return i.card.ord < i.type.templates.length ? i.type.templates[i.card.ord] : i.type.templates.first;
  }

  static bool _canInvert(StudyItem i) {
    final t = _template(i);
    if (t == null || t.back.isEmpty) return false;
    return t.back.any((k) => !Markup.isBlank(i.note.field(k)));
  }

  bool get _hasExplanationField => _item?.type.fieldDef('explanation') != null;

  Future<void> _saveWords() async {
    final item = _item;
    final text = _words.text.trim();
    if (item == null || text.isEmpty || !_appendToNote || !_hasExplanationField || _wordsSaved) return;
    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final note = await db.notes.byId(item.note.id) ?? item.note;
      final prev = note.field('explanation').trim();
      final added = '*Con mis palabras:* $text';
      final result = await db.notes.update(note, fields: {
        ...note.fields,
        'explanation': prev.isEmpty ? added : '$prev\n\n$added',
      });
      if (!mounted) return;
      setState(() {
        _item = StudyItem(card: item.card, note: result.note, type: item.type);
        if (_altKind != _AltKind.sibling) _alt = _item;
        _wordsSaved = true;
      });
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _grade(ReviewRating r) async {
    final alt = _alt;
    if (alt == null || _selfGrade != null) return;
    try {
      await ref.read(databaseProvider).reviews.recordCram(cardId: alt.card.id, rating: r);
      final settings = ref.read(mentorSettingsProvider).value ?? const MentorSettings();
      if (mounted) {
        setState(() {
          _selfGrade = r;
          _mentorLine = Mentor.onRecoveryCheck(r, settings);
        });
      }
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudo guardar: $e');
    }
  }

  Future<void> _nextStep() async {
    if (_step == 1) await _saveWords();
    if (!mounted) return;
    if (_step < _steps.length - 1) {
      setState(() => _step++);
    } else {
      context.pop();
    }
  }

  bool get _canContinue => switch (_step) {
        2 => _selfGrade != null,
        _ => !_saving,
      };

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    ref.watch(mentorSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperación guiada')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? EmptyState(icon: Icons.error_outline, title: 'No se pudo abrir', message: '$_error')
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(children: [
                      for (var i = 0; i < _steps.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              height: 4,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: i <= _step ? c.gold : c.muted.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${i + 1}. ${_steps[i]}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == _step ? FontWeight.w700 : FontWeight.w400,
                                color: i == _step ? c.text : c.muted,
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ]),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: _stepBody(context),
                        ),
                      ),
                    ),
                  ),
                  Material(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Row(children: [
                        if (_step > 0)
                          TextButton(
                            onPressed: () => setState(() => _step--),
                            child: const Text('Atrás'),
                          ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _canContinue ? _nextStep : null,
                          child: Text(_step == _steps.length - 1 ? 'Terminar' : 'Siguiente'),
                        ),
                      ]),
                    ),
                  ),
                ]),
    );
  }

  Widget _intro(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: TextStyle(color: DistrictColors.of(context).muted)),
      );

  Widget _surface(Widget child) => FlashcardSurface(style: personalizationOf(ref).cardStyle, child: child);

  Widget _stepBody(BuildContext context) {
    final item = _item!;
    switch (_step) {
      case 0:
        final hasExplanation = !Markup.isBlank(item.note.field('explanation'));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _intro(hasExplanation
              ? 'Lee con calma la respuesta completa y la explicación. Busca qué parte se te escapa '
                  'cada vez que la fallas.'
              : 'Lee con calma la respuesta completa. Esta nota no tiene explicación: en el paso '
                  'siguiente puedes escribir una con tus palabras.'),
          _surface(CardFace(card: item.card, note: item.note, type: item.type, showBack: true)),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _intro('Sin mirar la tarjeta, explica la respuesta como se la explicarías a un compañero. '
              'Reconstruirla con tus palabras te obliga a entenderla, no solo a reconocerla. '
              'Puedes dejarlo en blanco.'),
          TextField(
            controller: _words,
            minLines: 4,
            maxLines: 10,
            maxLength: 2000,
            enabled: !_wordsSaved,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Con mis palabras…',
              alignLabelWithHint: true,
            ),
          ),
          if (_hasExplanationField)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _appendToNote,
              onChanged: _wordsSaved ? null : (v) => setState(() => _appendToNote = v ?? false),
              title: const Text('Añadirlo a la explicación de la nota'),
              subtitle: Text(_wordsSaved
                  ? 'Guardado: lo verás al girar la tarjeta.'
                  : 'Se añade al final; lo que ya había no se borra.'),
            )
          else
            _intro('Este tipo de nota no tiene campo de explicación, así que no se guarda en la nota.'),
        ]);
      case 2:
        return _altStep(context, item);
      default:
        return _finalStep(context, item);
    }
  }

  Widget _altStep(BuildContext context, StudyItem item) {
    final alt = _alt ?? item;
    final intro = switch (_altKind) {
      _AltKind.sibling => 'La misma idea, preguntada de otra forma (otra tarjeta de esta nota). Respóndela '
          'mentalmente y luego mira la respuesta.',
      _AltKind.inverse => 'Ahora al revés: a partir de la respuesta, ¿cuál era la pregunta?',
      _AltKind.same => 'Esta nota no tiene otra pregunta, así que vuelve a intentar la original sin mirar.',
    };
    final Widget face;
    if (_altKind == _AltKind.inverse) {
      final t = _template(item)!;
      final theme = Theme.of(context);
      face = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final k in t.back)
          MarkupView(item.note.field(k), style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        if (_altRevealed) ...[
          const Divider(height: 40),
          for (final k in t.front)
            MarkupView(item.note.field(k), style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        ],
      ]);
    } else {
      face = CardFace(card: alt.card, note: alt.note, type: alt.type, showBack: _altRevealed);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _intro(intro),
      _surface(face),
      const SizedBox(height: 16),
      if (!_altRevealed)
        FilledButton(onPressed: () => setState(() => _altRevealed = true), child: const Text('Mostrar respuesta'))
      else if (_selfGrade == null) ...[
        const Text('¿Cómo te fue?', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          OutlinedButton(onPressed: () => _grade(ReviewRating.again), child: const Text('No me salió')),
          OutlinedButton(onPressed: () => _grade(ReviewRating.hard), child: const Text('Con dudas')),
          FilledButton(onPressed: () => _grade(ReviewRating.good), child: const Text('Me salió bien')),
        ]),
      ] else
        Text(
          _selfGrade == ReviewRating.again
              ? 'Anotado como práctica. Vuelve a leer la explicación antes de seguir; no cambia la programación.'
              : 'Anotado como práctica; no cambia la programación.',
          textAlign: TextAlign.center,
        ),
    ]);
  }

  Widget _finalStep(BuildContext context, StudyItem item) {
    final current = ErrorType.fromTags(item.note.tags);
    final due = item.card.schedule.dueMs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_mentorLine case final m?) ...[MentorNote(line: m, speak: true), const SizedBox(height: 12)],
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tu próxima recuperación', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(due <= DateTime.now().millisecondsSinceEpoch
                ? 'Ya le toca repaso: aparecerá en tu próxima sesión de estudio.'
                : 'FSRS te la volverá a preguntar ${dueLabel(due)}.'),
            const SizedBox(height: 6),
            const Text(
              'La recuperación guiada no cambia sus intervalos: esa será la prueba de verdad. Si para '
              'entonces la recuerdas, el olvido queda corregido.',
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Text('¿Por qué la fallabas?', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in ErrorType.values)
          Tooltip(
            message: t.hint,
            child: ChoiceChip(
              label: Text(t.label),
              selected: current == t,
              onSelected: (on) async {
                await classifyError(context, ref, item.note.id, on ? t : null);
                final fresh = await ref.read(databaseProvider).notes.byId(item.note.id);
                if (mounted && fresh != null) {
                  setState(() => _item = StudyItem(card: item.card, note: fresh, type: item.type));
                }
              },
            ),
          ),
      ]),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => context.pushReplacement(
            '/estudiar',
            extra: CustomStudyRequest(cardIds: [item.card.id], title: 'Práctica de una tarjeta'),
          ),
          icon: const Icon(Icons.fitness_center_rounded),
          label: const Text('Practicarla ahora sin afectar a FSRS'),
        ),
      ),
    ]);
  }
}
