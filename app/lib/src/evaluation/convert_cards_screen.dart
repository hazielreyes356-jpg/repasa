import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'eval_common.dart';

/// Convertir preguntas de un examen en tarjetas (nota «Básica»): vista
/// previa, sin duplicados (si ya existe, se ofrece abrirla). Las tarjetas
/// nuevas empiezan como cualquier tarjeta nueva de FSRS.
class ConvertCardsScreen extends ConsumerStatefulWidget {
  const ConvertCardsScreen({super.key, required this.sessionId, this.position});

  final String sessionId;

  /// Solo esta pregunta (desde la revisión); `null` = elegir entre todas.
  final int? position;

  @override
  ConsumerState<ConvertCardsScreen> createState() => _ConvertCardsScreenState();
}

class _ConvertCardsScreenState extends ConsumerState<ConvertCardsScreen> {
  List<QuestionCardDraft>? _drafts;
  final Set<int> _selected = {};
  String? _deckId;
  String? _error;
  bool _busy = false;
  ConvertOutcome? _last;

  @override
  void initState() {
    super.initState();
    unawaited(_load(first: true));
  }

  Future<void> _load({bool first = false}) async {
    try {
      final ev = ref.read(databaseProvider).evaluation;
      final r = await ev.result(widget.sessionId);
      final answers = widget.position == null
          ? r.answers
          : [for (final a in r.answers) if (a.position == widget.position) a];
      final drafts = await ev.cardDrafts(answers);
      if (!mounted) return;
      setState(() {
        _drafts = drafts;
        if (first) {
          _selected.clear();
          for (var i = 0; i < drafts.length; i++) {
            final a = answers.firstWhere((x) => x.questionId == drafts[i].questionId, orElse: () => answers.first);
            final wanted = widget.position != null || !r.isCorrect(a);
            if (drafts[i].canCreate && wanted) _selected.add(i);
          }
          _deckId ??= [for (final d in drafts) ?d.snapshot.deckId].firstOrNull;
        } else {
          _selected.removeWhere((i) => i >= drafts.length || !drafts[i].canCreate);
        }
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _create() async {
    final drafts = _drafts;
    final deck = _deckId;
    if (drafts == null || deck == null || _selected.isEmpty) return;
    setState(() => _busy = true);
    try {
      final chosen = [for (final i in _selected.toList()..sort()) drafts[i]];
      final out = await ref.read(databaseProvider).evaluation.convertToCards(chosen, deck);
      if (!mounted) return;
      setState(() => _last = out);
      showMessage(
        context,
        out.created.length == 1 ? '1 tarjeta creada' : '${out.created.length} tarjetas creadas',
      );
      await _load();
    } on Object catch (e) {
      if (mounted) showMessage(context, 'No se pudieron crear: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final tree = ref.watch(deckTreeProvider).value;
    final drafts = _drafts;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 600 ? 12.0 : 24.0;
    final validDeck = _deckId != null && tree?.deck(_deckId!) != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Convertir en tarjetas')),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline, title: 'No se pudo abrir', message: _error)
          : drafts == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 32),
                  children: [
                    ReadingWidth(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(
                          'Cada pregunta se convierte en una nota «Básica»: el frente lleva el caso y el enunciado; el '
                          'reverso, la respuesta correcta, la explicación, la perla y las referencias. Empiezan como '
                          'tarjetas nuevas: el examen no les da historial.',
                          style: TextStyle(color: c.muted),
                        ),
                        const SizedBox(height: 12),
                        LabeledDropdown<String?>(
                          label: 'Mazo de destino',
                          value: validDeck ? _deckId : null,
                          items: [
                            const DropdownMenuItem<String?>(value: null, child: Text('Elige un mazo')),
                            if (tree != null)
                              for (final n in tree.flatten())
                                DropdownMenuItem<String?>(value: n.deck.id, child: Text(tree.fullName(n.deck.id))),
                          ],
                          onChanged: (v) => setState(() => _deckId = v),
                        ),
                        if (_last != null && _last!.skipped.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'No se crearon ${_last!.skipped.length}: ${_last!.skipped.values.toSet().join(' ')}',
                              style: TextStyle(color: c.muted),
                            ),
                          ),
                        const SizedBox(height: 12),
                        if (drafts.isEmpty)
                          Text('Este examen no tiene preguntas.', style: TextStyle(color: c.muted)),
                        for (var i = 0; i < drafts.length; i++) _draftTile(context, i, drafts[i]),
                      ]),
                    ),
                  ],
                ),
      bottomNavigationBar: drafts == null
          ? null
          : SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(pad, 8, pad, 12),
                child: ReadingWidth(
                  child: FilledButton.icon(
                    onPressed: _busy || !validDeck || _selected.isEmpty ? null : () => unawaited(_create()),
                    icon: const Icon(Icons.style_outlined),
                    label: Text(_selected.length == 1 ? 'Crear 1 tarjeta' : 'Crear ${_selected.length} tarjetas'),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _draftTile(BuildContext context, int i, QuestionCardDraft d) {
    final c = DistrictColors.of(context);
    final plain = Markup.toPlainText(d.snapshot.stem).replaceAll('\n', ' ');
    final reason = d.blockedReason;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        highlighted: _selected.contains(i),
        child: ExpansionTile(
          leading: Checkbox(
            value: _selected.contains(i),
            onChanged: d.canCreate
                ? (v) => setState(() {
                      if (v == true) {
                        _selected.add(i);
                      } else {
                        _selected.remove(i);
                      }
                    })
                : null,
          ),
          title: Text(plain, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: reason == null ? null : Text(reason, style: TextStyle(color: c.muted, fontSize: 12.5)),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Frente', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            MarkupView(d.fields['front'] ?? ''),
            const SizedBox(height: 10),
            Text('Reverso', style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            MarkupView(d.fields['back'] ?? ''),
            for (final (key, label) in const [
              ('explanation', 'Explicación'),
              ('extra', 'Perla'),
              ('source', 'Referencias'),
            ])
              if ((d.fields[key] ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(label, style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                MarkupView(d.fields[key]!),
              ],
            if (d.existingNoteId != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.push('/nota/${d.existingNoteId}'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Abrir la tarjeta que ya existe'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
