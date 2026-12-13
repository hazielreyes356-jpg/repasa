import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/components.dart';
import '../district/district_theme.dart';
import '../evaluation/eval_common.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'official_providers.dart';
import 'official_screens.dart';

/// Mensaje cuando no hay conexión o sesión (las sugerencias solo funcionan
/// en línea: no se guardan para después).
const offlineSuggestions = 'Las sugerencias necesitan conexión y sesión iniciada. Inténtalo cuando tengas internet.';

Color suggestionStatusColor(DistrictColors c, SuggestionStatus s) => switch (s) {
      SuggestionStatus.sent => c.muted,
      SuggestionStatus.reviewing => c.accent,
      SuggestionStatus.accepted => c.gold,
      SuggestionStatus.rejected => c.crimson,
    };

String _date(DateTime? d) {
  if (d == null) return '';
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.day)}/${two(l.month)}/${l.year}';
}

/// Datos que escribe el usuario en el formulario.
typedef SuggestionText = ({String title, String body});

/// Formulario de título y texto. Es dueño de sus campos de texto.
class SuggestionTextDialog extends StatefulWidget {
  const SuggestionTextDialog({
    super.key,
    required this.heading,
    required this.intro,
    this.initialTitle = '',
    this.bodyRequired = true,
    this.bodyLabel = 'Tu propuesta',
  });

  final String heading;
  final String intro;
  final String initialTitle;
  final bool bodyRequired;
  final String bodyLabel;

  @override
  State<SuggestionTextDialog> createState() => _SuggestionTextDialogState();
}

class _SuggestionTextDialogState extends State<SuggestionTextDialog> {
  late final _title = TextEditingController(text: widget.initialTitle);
  final _body = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _send() {
    final title = _title.text.trim();
    final body = _body.text.trim();
    final problem = title.isEmpty
        ? 'Escribe un título.'
        : widget.bodyRequired && body.isEmpty
            ? 'Cuéntale al administrador qué propones.'
            : null;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop<SuggestionText>(context, (title: title, body: body));
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return AlertDialog(
      title: Text(widget.heading),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.intro, style: TextStyle(color: c.muted)),
            const SizedBox(height: 12),
            TextField(
              key: const Key('suggestion-title'),
              controller: _title,
              maxLength: CaseSuggestion.maxTitle,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            TextField(
              key: const Key('suggestion-body'),
              controller: _body,
              maxLength: CaseSuggestion.maxBody,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(labelText: widget.bodyLabel, alignLabelWithHint: true),
            ),
            if (_problem != null) Text(_problem!, style: TextStyle(color: c.crimson)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _send, child: const Text('Enviar')),
      ],
    );
  }
}

/// Envía [s] y avisa el resultado. Devuelve si se envió.
Future<bool> _submit(BuildContext context, WidgetRef ref, CaseSuggestion s) async {
  final source = ref.read(suggestionSourceProvider);
  if (source == null || ref.read(officialOwnerProvider)() == null) {
    showMessage(context, offlineSuggestions);
    return false;
  }
  final problems = s.validate();
  if (problems.isNotEmpty) {
    showMessage(context, problems.first);
    return false;
  }
  try {
    await source.submit(s);
  } on Object {
    if (context.mounted) {
      showMessage(
        context,
        'No se pudo enviar. Revisa tu conexión (también hay un límite de 10 sugerencias al día).',
      );
    }
    return false;
  }
  if (context.mounted) {
    showMessage(
      context,
      'Enviada. Verás la respuesta en «Mis sugerencias».',
      action: SnackBarAction(
        label: 'Ver',
        onPressed: () => unawaited(GoRouter.of(context).push('/evaluacion/distrito/sugerencias')),
      ),
    );
  }
  return true;
}

/// Sugerir una mejora para el caso oficial [copy].
Future<void> suggestImprovement(BuildContext context, WidgetRef ref, OfficialCaseCopy copy) async {
  final officialId = copy.data.officialId;
  if (officialId == null) return;
  final text = await showDialog<SuggestionText>(
    context: context,
    builder: (_) => SuggestionTextDialog(
      heading: 'Sugerir una mejora',
      intro: 'Para «${copy.data.title}». Di qué cambiarías y por qué (por ejemplo una pregunta confusa o '
          'una referencia más reciente). El administrador lo revisa y te responde.',
      initialTitle: 'Mejora: ${copy.data.title}',
    ),
  );
  if (text == null || !context.mounted) return;
  await _submit(
    context,
    ref,
    CaseSuggestion(
      id: ref.read(databaseProvider).ids.newId(),
      kind: SuggestionKind.improve,
      officialCaseId: officialId,
      title: text.title,
      body: text.body,
    ),
  );
}

/// Pedir un caso nuevo.
Future<void> requestNewCase(BuildContext context, WidgetRef ref) async {
  final text = await showDialog<SuggestionText>(
    context: context,
    builder: (_) => const SuggestionTextDialog(
      heading: 'Pedir un caso nuevo',
      intro: 'Di qué tema o situación te gustaría practicar. El administrador decide si lo escribe.',
    ),
  );
  if (text == null || !context.mounted) return;
  await _submit(
    context,
    ref,
    CaseSuggestion(
      id: ref.read(databaseProvider).ids.newId(),
      kind: SuggestionKind.request,
      title: text.title,
      body: text.body,
    ),
  );
}

/// Enviar un caso completo de tu banco (escrito con el editor de casos).
Future<void> sendFullCase(BuildContext context, WidgetRef ref) async {
  final db = ref.read(databaseProvider);
  final local = [
    for (final x in await db.evaluation.cases())
      if (!x.isOfficial) x,
  ];
  if (!context.mounted) return;
  if (local.isEmpty) {
    showMessage(context, 'Primero escribe el caso en «Casos clínicos» con sus preguntas.');
    return;
  }
  final chosen = await showDialog<QuestionCase>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('¿Qué caso de tu banco envías?'),
      children: [
        for (final x in local) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, x), child: Text(x.title)),
      ],
    ),
  );
  if (chosen == null || !context.mounted) return;
  final questions = await db.evaluation.questions(QuestionQuery(caseId: chosen.id, limit: 500));
  if (!context.mounted) return;
  if (questions.isEmpty) {
    showMessage(context, 'Ese caso aún no tiene preguntas.');
    return;
  }
  final oc = OfficialCase.fromBank(chosen, questions, officialId: db.ids.newId());
  if (oc.mediaIds.isNotEmpty) {
    showMessage(context, 'Por ahora los casos con imágenes no se pueden enviar. Quita las imágenes y vuelve a intentarlo.');
    return;
  }
  final text = await showDialog<SuggestionText>(
    context: context,
    builder: (_) => SuggestionTextDialog(
      heading: 'Enviar caso completo',
      intro: '«${oc.title}» (${officialSummary(oc.data, oc.questions.length)}). El administrador lo revisa; '
          'si lo acepta, lo edita y lo publica él. Tu banco no cambia.',
      initialTitle: oc.title,
      bodyRequired: false,
      bodyLabel: 'Nota para el administrador (opcional)',
    ),
  );
  if (text == null || !context.mounted) return;
  final s = CaseSuggestion.fullCase(id: db.ids.newId(), oc: oc, body: text.body);
  await _submit(
    context,
    ref,
    CaseSuggestion(
      id: s.id,
      kind: s.kind,
      title: text.title,
      body: s.body,
      caseContent: s.caseContent,
    ),
  );
}

/// Tarjeta de una sugerencia (para el usuario o el administrador).
class SuggestionTile extends StatelessWidget {
  const SuggestionTile({super.key, required this.s, this.caseTitle, this.onTap, this.trailing});

  final CaseSuggestion s;
  final String? caseTitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: EdgeInsets.zero,
        child: ListTile(
          onTap: onTap,
          trailing: trailing,
          title: Text(s.title),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              [s.kind.label, if (caseTitle != null) '«$caseTitle»', _date(s.createdAt)]
                  .where((x) => x.isNotEmpty)
                  .join(' · '),
            ),
            Text(s.status.label, style: TextStyle(color: suggestionStatusColor(c, s.status), fontWeight: FontWeight.w600)),
            if (s.body.isNotEmpty) Text(s.body, maxLines: 3, overflow: TextOverflow.ellipsis),
            if (s.adminReply.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Respuesta: ${s.adminReply}', style: TextStyle(color: c.gold)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// «Mis sugerencias»: lo que envió el usuario, con su estado y la respuesta.
class MySuggestionsScreen extends ConsumerStatefulWidget {
  const MySuggestionsScreen({super.key});

  @override
  ConsumerState<MySuggestionsScreen> createState() => _MySuggestionsScreenState();
}

class _MySuggestionsScreenState extends ConsumerState<MySuggestionsScreen> {
  List<CaseSuggestion>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final source = ref.read(suggestionSourceProvider);
    if (source == null || ref.read(officialOwnerProvider)() == null) {
      setState(() => _error = offlineSuggestions);
      return;
    }
    try {
      final items = await source.mine();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on Object {
      if (mounted) setState(() => _error = offlineSuggestions);
    }
  }

  Future<void> _withdraw(CaseSuggestion s) async {
    final ok = await confirmDialog(
      context,
      title: 'Retirar sugerencia',
      message: '«${s.title}» se borrará. Solo se puede mientras nadie la ha revisado.',
      confirmLabel: 'Retirar',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(suggestionSourceProvider)?.withdraw(s.id);
    } on Object {
      if (mounted) showMessage(context, offlineSuggestions);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final pad = MediaQuery.sizeOf(context).width < 600 ? 12.0 : 24.0;
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis sugerencias'),
        actions: [IconButton(tooltip: 'Actualizar', onPressed: () => unawaited(_load()), icon: const Icon(Icons.refresh_rounded))],
      ),
      body: _error != null
          ? EmptyState(icon: Icons.cloud_off_rounded, title: 'Sin conexión', message: _error)
          : items == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
                  children: [
                    ReadingWidth(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(
                          'Solo tú y el administrador ven tus sugerencias. Puedes retirarlas mientras '
                          'sigan como «Enviada».',
                          style: TextStyle(color: c.muted),
                        ),
                        const SizedBox(height: 14),
                        if (items.isEmpty)
                          const EmptyState(
                            icon: Icons.lightbulb_outline_rounded,
                            title: 'Aún no has enviado sugerencias',
                            message: 'Desde «Casos del Distrito» puedes pedir un caso, sugerir una mejora o enviar uno tuyo.',
                          ),
                        for (final s in items)
                          SuggestionTile(
                            s: s,
                            trailing: s.editable
                                ? IconButton(
                                    tooltip: 'Retirar',
                                    onPressed: () => unawaited(_withdraw(s)),
                                    icon: const Icon(Icons.delete_outline_rounded),
                                  )
                                : null,
                          ),
                      ]),
                    ),
                  ],
                ),
    );
  }
}

/// Bandeja de sugerencias del administrador (el servidor solo se las
/// muestra completas a la cuenta administradora).
class SuggestionInboxScreen extends ConsumerStatefulWidget {
  const SuggestionInboxScreen({super.key});

  @override
  ConsumerState<SuggestionInboxScreen> createState() => _SuggestionInboxScreenState();
}

class _SuggestionInboxScreenState extends ConsumerState<SuggestionInboxScreen> {
  List<CaseSuggestion>? _items;
  Map<String, String> _caseTitles = const {};
  SuggestionStatus? _filter = SuggestionStatus.sent;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final source = ref.read(suggestionSourceProvider);
    final catalog = ref.read(officialSourceProvider);
    if (source == null || catalog == null) {
      setState(() => _error = offlineSuggestions);
      return;
    }
    try {
      final items = await source.all();
      final titles = {for (final oc in await catalog.all()) oc.id: oc.title};
      if (mounted) {
        setState(() {
          _items = items;
          _caseTitles = titles;
          _error = null;
        });
      }
    } on Object {
      if (mounted) setState(() => _error = 'No se pudieron leer las sugerencias. Revisa tu conexión.');
    }
  }

  Future<void> _open(CaseSuggestion s) async {
    final result = await showDialog<_Review>(
      context: context,
      builder: (_) => _ReviewDialog(s: s, caseTitle: _caseTitles[s.officialCaseId]),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(suggestionSourceProvider)?.review(s.id, result.status, result.reply);
      if (result.copyToBank) {
        final db = ref.read(databaseProvider);
        final oc = s.submittedCase(db.ids.newId);
        if (oc == null) throw StateError('sin caso');
        final local = await db.officialCases.toBank(oc);
        if (mounted) {
          showMessage(context, 'Copiado a tu banco como borrador: revísalo y publícalo desde aquí cuando quieras.');
          unawaited(context.push('/evaluacion/caso/${local.id}'));
        }
      }
    } on Object {
      if (mounted) showMessage(context, 'No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final admin = ref.watch(isAdminProvider);
    final pad = MediaQuery.sizeOf(context).width < 600 ? 12.0 : 24.0;
    final items = [
      for (final s in _items ?? const <CaseSuggestion>[])
        if (_filter == null || s.status == _filter) s,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sugerencias de usuarios'),
        actions: [IconButton(tooltip: 'Actualizar', onPressed: () => unawaited(_load()), icon: const Icon(Icons.refresh_rounded))],
      ),
      body: admin.isLoading
          ? const Center(child: CircularProgressIndicator())
          : !(admin.value ?? false)
              ? const EmptyState(icon: Icons.lock_outline_rounded, title: 'Solo para el administrador')
              : _error != null
                  ? EmptyState(icon: Icons.cloud_off_rounded, title: 'Sin conexión', message: _error)
                  : _items == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
                          children: [
                            ReadingWidth(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Text(
                                  'Aquí no aparece quién envió cada sugerencia. Al aceptar un caso completo '
                                  'puedes copiarlo a tu banco como borrador; nada se publica solo.',
                                  style: TextStyle(color: c.muted),
                                ),
                                const SizedBox(height: 10),
                                Wrap(spacing: 8, runSpacing: 8, children: [
                                  for (final f in <SuggestionStatus?>[null, ...SuggestionStatus.values])
                                    ChoiceChip(
                                      label: Text(
                                        '${f?.label ?? 'Todas'} '
                                        '(${(_items ?? const <CaseSuggestion>[]).where((s) => f == null || s.status == f).length})',
                                      ),
                                      selected: _filter == f,
                                      onSelected: (_) => setState(() => _filter = f),
                                    ),
                                ]),
                                if (_busy) ...[const SizedBox(height: 10), const LinearProgressIndicator()],
                                const SizedBox(height: 14),
                                if (items.isEmpty)
                                  const EmptyState(icon: Icons.inbox_outlined, title: 'No hay sugerencias aquí'),
                                for (final s in items)
                                  SuggestionTile(
                                    s: s,
                                    caseTitle: _caseTitles[s.officialCaseId],
                                    onTap: _busy ? null : () => unawaited(_open(s)),
                                  ),
                              ]),
                            ),
                          ],
                        ),
    );
  }
}

typedef _Review = ({SuggestionStatus status, String reply, bool copyToBank});

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.s, this.caseTitle});

  final CaseSuggestion s;
  final String? caseTitle;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late final _reply = TextEditingController(text: widget.s.adminReply);
  late SuggestionStatus _status =
      widget.s.status == SuggestionStatus.sent ? SuggestionStatus.reviewing : widget.s.status;
  bool _copy = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final s = widget.s;
    final oc = s.kind == SuggestionKind.fullCase ? s.submittedCase(() => 'vista') : null;
    return AlertDialog(
      title: Text(s.title),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              [s.kind.label, if (widget.caseTitle != null) '«${widget.caseTitle}»', _date(s.createdAt)]
                  .where((x) => x.isNotEmpty)
                  .join(' · '),
              style: TextStyle(color: c.muted),
            ),
            if (oc != null) Text(officialSummary(oc.data, oc.questions.length), style: TextStyle(color: c.muted)),
            if (s.body.isNotEmpty) ...[const SizedBox(height: 10), SelectableText(s.body)],
            const SizedBox(height: 14),
            Text('Estado', style: TextStyle(color: c.muted)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in SuggestionStatus.values)
                ChoiceChip(
                  label: Text(x.label),
                  selected: _status == x,
                  onSelected: (_) => setState(() => _status = x),
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              key: const Key('suggestion-reply'),
              controller: _reply,
              maxLength: CaseSuggestion.maxReply,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Respuesta para el usuario', alignLabelWithHint: true),
            ),
            if (oc != null && _status == SuggestionStatus.accepted)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _copy,
                onChanged: (v) => setState(() => _copy = v ?? false),
                title: const Text('Copiar el caso a mi banco como borrador'),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop<_Review>(
            context,
            (status: _status, reply: _reply.text, copyToBank: _copy && _status == SuggestionStatus.accepted && oc != null),
          ),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Estadísticas anónimas por pregunta oficial (solo el administrador): cuántas
/// personas respondieron, el porcentaje de aciertos y la opción incorrecta
/// más elegida. Nunca quién respondió; con menos de 5 personas no hay números.
class OfficialStatsScreen extends ConsumerStatefulWidget {
  const OfficialStatsScreen({super.key});

  @override
  ConsumerState<OfficialStatsScreen> createState() => _OfficialStatsScreenState();
}

class _OfficialStatsScreenState extends ConsumerState<OfficialStatsScreen> {
  List<OfficialCase>? _cases;
  Map<String, OfficialQuestionStats> _stats = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final source = ref.read(suggestionSourceProvider);
    final catalog = ref.read(officialSourceProvider);
    if (source == null || catalog == null) {
      setState(() => _error = offlineSuggestions);
      return;
    }
    try {
      final stats = {for (final s in await source.stats()) s.officialQuestionId: s};
      final cases = [
        for (final oc in await catalog.all())
          if (oc.publishedAt != null) oc,
      ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      if (mounted) {
        setState(() {
          _cases = cases;
          _stats = stats;
          _error = null;
        });
      }
    } on Object {
      if (mounted) setState(() => _error = 'No se pudieron leer las estadísticas. Revisa tu conexión.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final admin = ref.watch(isAdminProvider);
    final pad = MediaQuery.sizeOf(context).width < 600 ? 12.0 : 24.0;
    final cases = _cases;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Estadísticas anónimas'),
        actions: [IconButton(tooltip: 'Actualizar', onPressed: () => unawaited(_load()), icon: const Icon(Icons.refresh_rounded))],
      ),
      body: admin.isLoading
          ? const Center(child: CircularProgressIndicator())
          : !(admin.value ?? false)
              ? const EmptyState(icon: Icons.lock_outline_rounded, title: 'Solo para el administrador')
              : _error != null
                  ? EmptyState(icon: Icons.cloud_off_rounded, title: 'Sin conexión', message: _error)
                  : cases == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
                          children: [
                            ReadingWidth(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Text(
                                  'Totales de todos los usuarios que respondieron cada pregunta en sus exámenes. '
                                  'No se muestra quién respondió, y si son menos de 5 personas no se dan números.',
                                  style: TextStyle(color: c.muted),
                                ),
                                const SizedBox(height: 14),
                                if (cases.isEmpty)
                                  const EmptyState(icon: Icons.bar_chart_rounded, title: 'Aún no hay casos publicados'),
                                for (final oc in cases)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: GlassPanel(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                        Text(oc.title, style: Theme.of(context).textTheme.titleMedium),
                                        const SizedBox(height: 6),
                                        for (final (i, q) in oc.orderedQuestions.indexed)
                                          _questionLine(context, i + 1, q, _stats[q.id]),
                                      ]),
                                    ),
                                  ),
                              ]),
                            ),
                          ],
                        ),
    );
  }

  Widget _questionLine(BuildContext context, int n, BankQuestion q, OfficialQuestionStats? s) {
    final c = DistrictColors.of(context);
    final pct = s?.percentCorrect;
    String? wrongText;
    if (s?.topWrongKey case final String key) {
      for (final o in q.options) {
        if (o.key == key) wrongText = '$key) ${o.text}';
      }
      wrongText ??= key;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$n. ${q.stem}', maxLines: 2, overflow: TextOverflow.ellipsis),
        Text(
          s == null
              ? 'Nadie la ha respondido todavía.'
              : !s.enough || pct == null
                  ? 'Menos de 5 personas: aún sin números.'
                  : '${s.people} personas · ${s.answers} respuestas · ${pct.round()} % de aciertos'
                      '${wrongText == null ? '' : '\nIncorrecta más elegida: $wrongText (${s.topWrongCount})'}',
          style: TextStyle(color: c.muted),
        ),
      ]),
    );
  }
}
