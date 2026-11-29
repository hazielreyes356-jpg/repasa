import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/card_view.dart';
import '../widgets/common.dart';

class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId, this.initialDeckId});

  /// Nota a editar; `null` para crear una nueva.
  final String? noteId;
  final String? initialDeckId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  NoteType _type = BuiltinNoteTypes.basic;
  String? _deckId;
  String? _originalDeckId;
  NoteRecord? _note;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, UndoHistoryController> _undo = {};
  final Map<String, FocusNode> _focus = {};
  final _tagInput = TextEditingController();
  List<String> _tags = [];
  String? _activeField;
  bool _loading = true;
  bool _preview = false;
  bool _dirty = false;
  bool _saving = false;
  String? _savedLabel;
  List<String> _problems = [];
  Timer? _autosave;

  bool get _isNew => widget.noteId == null;

  /// Se captura al iniciar para poder guardar también desde dispose().
  late final RepasaDatabase _db;

  @override
  void initState() {
    super.initState();
    _db = ref.read(databaseProvider);
    unawaited(_load());
  }

  @override
  void dispose() {
    _autosave?.cancel();
    if (!_isNew && _dirty) unawaited(_save(silent: true));
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final u in _undo.values) {
      u.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    _tagInput.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = _db;
    if (!_isNew) {
      final note = await db.notes.byId(widget.noteId!);
      if (note == null) {
        if (mounted) {
          showMessage(context, 'La nota ya no existe.');
          context.pop();
        }
        return;
      }
      _note = note;
      _type = await db.notes.noteType(note.noteTypeId);
      _tags = [...note.tags];
      final cards = await db.cards.forNote(note.id);
      _deckId = cards.isEmpty ? null : cards.first.deckId;
      _originalDeckId = _deckId;
    } else {
      final decks = await db.decks.all(includeArchived: false);
      final initial = widget.initialDeckId;
      _deckId = initial != null && decks.any((d) => d.id == initial)
          ? initial
          : (decks.isEmpty ? null : decks.first.id);
      final last = await db.getMeta('last_note_type');
      _type = BuiltinNoteTypes.byId(last ?? '') ?? BuiltinNoteTypes.basic;
    }
    _setupFields();
    if (mounted) setState(() => _loading = false);
  }

  void _setupFields() {
    final old = {for (final e in _controllers.entries) e.key: e.value.text};
    for (final f in _type.fields) {
      final text = _note?.field(f.key) ?? old[f.key] ?? '';
      final c = _controllers.putIfAbsent(f.key, TextEditingController.new);
      c.text = text;
      _undo.putIfAbsent(f.key, UndoHistoryController.new);
      _focus.putIfAbsent(f.key, () {
        final node = FocusNode(debugLabel: f.key);
        node.addListener(() {
          if (node.hasFocus && mounted) setState(() => _activeField = f.key);
        });
        return node;
      });
    }
    _activeField ??= _type.fields.first.key;
  }

  Map<String, String> _fields() => {
        for (final f in _type.fields) f.key: _controllers[f.key]?.text ?? '',
      };

  void _changed() {
    setState(() {
      _dirty = true;
      _savedLabel = null;
      _problems = _type.kind == NoteKind.cloze
          ? Cloze.validate(_controllers[_type.clozeField]?.text ?? '')
          : const [];
    });
    if (!_isNew) {
      _autosave?.cancel();
      _autosave = Timer(const Duration(milliseconds: 1200), () => _save(silent: true));
    }
  }

  Future<bool> _save({bool silent = false, bool addAnother = false}) async {
    if (_saving) return false;
    final db = _db;
    final deckId = _deckId;
    if (deckId == null) {
      if (!silent) setState(() => _problems = ['Elige o crea un mazo primero.']);
      return false;
    }
    _saving = true;
    try {
      if (_isNew) {
        final res = await db.notes.create(
          noteTypeId: _type.id,
          fields: _fields(),
          deckId: deckId,
          tags: [..._tags, if (_tagInput.text.trim().isNotEmpty) _tagInput.text],
        );
        await db.setMeta('last_note_type', _type.id);
        if (!mounted) return true;
        showMessage(context,
            res.createdCards == 1 ? 'Tarjeta añadida' : '${res.createdCards} tarjetas añadidas');
        if (addAnother) {
          for (final c in _controllers.values) {
            c.clear();
          }
          setState(() {
            _dirty = false;
            _problems = const [];
          });
          _focus[_type.fields.first.key]?.requestFocus();
        } else {
          _dirty = false;
          Navigator.of(context).pop();
        }
      } else {
        final res = await db.notes.update(
          _note!,
          fields: _fields(),
          tags: [..._tags, if (_tagInput.text.trim().isNotEmpty) _tagInput.text],
          deckIdForNewCards: deckId,
        );
        _note = res.note;
        if (deckId != _originalDeckId) {
          final cards = await db.cards.forNote(_note!.id);
          await db.cards.moveToDeck([for (final c in cards) c.id], deckId);
          _originalDeckId = deckId;
        }
        if (!mounted) return true;
        setState(() {
          _dirty = false;
          _problems = const [];
          _savedLabel = res.createdCards + res.removedCards > 0
              ? 'Guardado · ${res.createdCards} nuevas, ${res.removedCards} retiradas'
              : 'Guardado';
        });
      }
      return true;
    } on NoteValidationException catch (e) {
      if (mounted) setState(() => _problems = e.problems);
      return false;
    } finally {
      _saving = false;
    }
  }

  // ------------------------------------------------------------- edición

  TextEditingController? get _active =>
      _activeField == null ? null : _controllers[_activeField];

  void _wrap(String before, String after, {String placeholder = ''}) {
    final c = _active;
    if (c == null) return;
    final sel = c.selection;
    final text = c.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final inner = start == end ? placeholder : text.substring(start, end);
    final replaced = '$before$inner$after';
    c.value = TextEditingValue(
      text: text.replaceRange(start, end, replaced),
      selection: inner.isEmpty
          ? TextSelection.collapsed(offset: start + before.length)
          : TextSelection(baseOffset: start + before.length, extentOffset: start + before.length + inner.length),
    );
    _focus[_activeField]?.requestFocus();
    _changed();
  }

  void _insert(String s) => _wrap(s, '');

  void _cloze() {
    final key = _type.clozeField;
    if (_type.kind != NoteKind.cloze || key == null) return;
    _activeField = key;
    final c = _controllers[key]!;
    final sel = c.selection;
    final selected = sel.isValid && !sel.isCollapsed ? sel.textInside(c.text) : '';
    final wrapped = Cloze.wrapNext(c.text, selected);
    final open = wrapped.substring(0, wrapped.indexOf('::') + 2);
    _wrap(open, '}}', placeholder: selected.isEmpty ? 'respuesta' : '');
  }

  void _bulletList() {
    final c = _active;
    if (c == null) return;
    final sel = c.selection;
    final text = c.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final lineStart = text.lastIndexOf('\n', start == 0 ? 0 : start - 1) + 1;
    final segment = text.substring(lineStart, end);
    final bulleted = segment.split('\n').map((l) => l.startsWith('- ') ? l : '- $l').join('\n');
    c.value = TextEditingValue(
      text: text.replaceRange(lineStart, end, bulleted),
      selection: TextSelection.collapsed(offset: lineStart + bulleted.length),
    );
    _changed();
  }

  Future<void> _insertImage() async {
    final field = _activeField;
    final file = await pickFile(image: true);
    if (file == null || field == null) return;
    try {
      final rec = await _db.media.addImage(file.bytes, fileName: file.name);
      _activeField = field;
      final alt = file.name.replaceAll(RegExp(r'\.[A-Za-z0-9]+$'), '');
      _insert('${Markup.imageRef(rec.id, alt: alt)}\n');
    } on MediaValidationException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _delete() async {
    final note = _note;
    if (note == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Eliminar nota',
      message: 'Se eliminarán sus tarjetas. El historial de estudio se conserva.',
      confirmLabel: 'Eliminar',
      destructive: true,
    );
    if (!ok) return;
    _autosave?.cancel();
    _dirty = false;
    await _db.notes.delete(note.id);
    if (mounted) context.pop();
  }

  Future<void> _duplicate() async {
    final note = _note;
    if (note == null) return;
    if (_dirty) await _save(silent: true);
    final res = await _db.notes.duplicate(note.id, deckId: _deckId);
    if (mounted) {
      showMessage(context, 'Nota duplicada');
      context.pushReplacement('/nota/${res.note.id}');
    }
  }

  // ------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final editor = _editor(context);
    final preview = _previewPane(context);
    return PopScope(
      canPop: !_isNew || !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirmDialog(
          context,
          title: '¿Descartar la tarjeta?',
          message: 'No se ha guardado.',
          confirmLabel: 'Descartar',
          destructive: true,
        );
        if (discard && context.mounted) {
          _dirty = false;
          Navigator.of(context).pop();
        }
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyS, control: true): () => _save(),
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () => _save(),
          const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
              _save(addAnother: _isNew),
          const SingleActivator(LogicalKeyboardKey.keyB, control: true): () => _wrap('**', '**'),
          const SingleActivator(LogicalKeyboardKey.keyI, control: true): () => _wrap('*', '*'),
          const SingleActivator(LogicalKeyboardKey.keyU, control: true): () => _wrap('__', '__'),
          const SingleActivator(LogicalKeyboardKey.keyC, control: true, shift: true): _cloze,
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_isNew ? 'Nueva tarjeta' : 'Editar nota'),
            actions: [
              if (_savedLabel != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(child: Text(_savedLabel!, style: const TextStyle(fontSize: 12))),
                ),
              if (!wide)
                IconButton(
                  tooltip: _preview ? 'Editar' : 'Vista previa',
                  icon: Icon(_preview ? Icons.edit_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _preview = !_preview),
                ),
              if (!_isNew)
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'dup') unawaited(_duplicate());
                    if (v == 'del') unawaited(_delete());
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'dup', child: Text('Duplicar')),
                    PopupMenuItem(value: 'del', child: Text('Eliminar')),
                  ],
                ),
            ],
          ),
          body: SafeArea(
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: editor),
                    const VerticalDivider(width: 1),
                    Expanded(child: preview),
                  ])
                : (_preview ? preview : editor),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(children: [
                if (_isNew)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _save(addAnother: true),
                      child: const Text('Guardar y añadir otra'),
                    ),
                  ),
                if (_isNew) const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _isNew ? _save() : _save().then((_) {
                      if (mounted && !_dirty) context.pop();
                    }),
                    child: Text(_isNew ? 'Guardar' : 'Listo'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _editor(BuildContext context) {
    final decks = ref.watch(deckTreeProvider).value;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_isNew) ...[
          SegmentedButton<String>(
            segments: [
              for (final t in BuiltinNoteTypes.all)
                ButtonSegment(value: t.id, label: Text(t.name, overflow: TextOverflow.ellipsis)),
            ],
            selected: {_type.id},
            onSelectionChanged: (s) => setState(() {
              _type = BuiltinNoteTypes.byId(s.first)!;
              _setupFields();
              _activeField = _type.fields.first.key;
              _problems = const [];
            }),
          ),
          const SizedBox(height: 16),
        ],
        LabeledDropdown<String>(
          label: 'Mazo',
          value: decks?.deck(_deckId ?? '') == null ? null : _deckId,
          items: [
            for (final n in decks?.flatten() ?? const <DeckNode>[])
              DropdownMenuItem(value: n.deck.id, child: Text('${'   ' * n.depth}${n.deck.name}')),
          ],
          onChanged: (v) {
            setState(() => _deckId = v);
            if (!_isNew) _changed();
          },
        ),
        if (decks != null && decks.roots.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Crea primero un mazo en la sección Mazos.', style: TextStyle(color: scheme.error)),
          ),
        const SizedBox(height: 12),
        _Toolbar(
          isCloze: _type.kind == NoteKind.cloze,
          undo: _activeField == null ? null : _undo[_activeField],
          onWrap: _wrap,
          onInsert: _insert,
          onCloze: _cloze,
          onList: _bulletList,
          onImage: _insertImage,
        ),
        const SizedBox(height: 8),
        for (final f in _type.fields) ...[
          TextField(
            controller: _controllers[f.key],
            focusNode: _focus[f.key],
            undoController: _undo[f.key],
            minLines: f.key == 'front' || f.key == 'back' || f.key == 'text' ? 3 : 1,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              labelText: f.label + (f.required ? ' *' : ''),
              helperText: f.hint.isEmpty ? null : f.hint,
              alignLabelWithHint: true,
            ),
            onChanged: (_) => _changed(),
          ),
          const SizedBox(height: 14),
        ],
        _TagsEditor(
          tags: _tags,
          input: _tagInput,
          suggestions: ref.watch(tagCountsProvider).value?.keys.toList() ?? const [],
          onChanged: (t) {
            setState(() => _tags = t);
            if (!_isNew) _changed();
          },
        ),
        if (_problems.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final p in _problems)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: scheme.error),
                const SizedBox(width: 6),
                Expanded(child: Text(p, style: TextStyle(color: scheme.error))),
              ]),
            ),
        ],
        const SizedBox(height: 12),
        Text(
          'Formato: **negrita**, *cursiva*, __subrayado__, ==resaltado==, '
          'x^2^, H~2~O, \$fórmula\$, listas con "- ", tablas con "| a | b |". '
          'Atajos: Ctrl+B/I/U, Ctrl+Shift+C (cloze), Ctrl+S (guardar), Ctrl+Enter (guardar y otra).',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _previewPane(BuildContext context) {
    final fields = _fields();
    final ords = _type.requiredOrdinals(fields);
    final appearance = ref.watch(appearanceProvider).value ?? const AppearancePreferences();
    if (ords.isEmpty) {
      return const EmptyState(
        icon: Icons.visibility_outlined,
        title: 'Vista previa',
        message: 'Escribe el contenido para ver cómo quedará la tarjeta.',
      );
    }
    final note = NoteRecord(
      id: _note?.id ?? 'preview',
      noteTypeId: _type.id,
      fields: fields,
      tags: _tags,
      createdAt: 0,
      updatedAt: 0,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final ord in ords) ...[
          Text(_type.cardName(ord), style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          for (final back in [false, true]) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: CardFace(
                  card: CardRecord(id: 'p$ord', noteId: note.id, deckId: '', ord: ord, createdAt: 0, updatedAt: 0),
                  note: note,
                  type: _type,
                  showBack: back,
                  textScale: appearance.cardTextScale * 0.85,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.isCloze,
    required this.undo,
    required this.onWrap,
    required this.onInsert,
    required this.onCloze,
    required this.onList,
    required this.onImage,
  });

  final bool isCloze;
  final UndoHistoryController? undo;
  final void Function(String before, String after, {String placeholder}) onWrap;
  final void Function(String) onInsert;
  final VoidCallback onCloze;
  final VoidCallback onList;
  final VoidCallback onImage;

  static const _symbols = [
    'α', 'β', 'γ', 'δ', 'μ', 'π', 'Δ', '±', '×', '÷', '≈', '≠', '≤', '≥',
    '→', '←', '↑', '↓', '↔', '°', '‰', '²', '³', '½', '√', '∞', '♂', '♀',
  ];

  @override
  Widget build(BuildContext context) {
    final u = undo;
    Widget b(IconData icon, String tip, VoidCallback onTap) =>
        IconButton(tooltip: tip, icon: Icon(icon), onPressed: onTap, visualDensity: VisualDensity.compact);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          b(Icons.format_bold, 'Negrita (Ctrl+B)', () => onWrap('**', '**')),
          b(Icons.format_italic, 'Cursiva (Ctrl+I)', () => onWrap('*', '*')),
          b(Icons.format_underlined, 'Subrayado (Ctrl+U)', () => onWrap('__', '__')),
          b(Icons.border_color_outlined, 'Resaltado', () => onWrap('==', '==')),
          b(Icons.superscript, 'Superíndice', () => onWrap('^', '^')),
          b(Icons.subscript, 'Subíndice', () => onWrap('~', '~')),
          b(Icons.format_list_bulleted, 'Lista', onList),
          b(Icons.functions, 'Fórmula LaTeX', () => onWrap(r'$', r'$', placeholder: r'\frac{a}{b}')),
          b(Icons.table_chart_outlined, 'Tabla', () => onInsert('\n| Columna 1 | Columna 2 |\n|---|---|\n| | |\n')),
          b(Icons.image_outlined, 'Insertar imagen', onImage),
          if (isCloze)
            TextButton.icon(
              onPressed: onCloze,
              icon: const Icon(Icons.data_array),
              label: const Text('Cloze'),
            ),
          PopupMenuButton<String>(
            tooltip: 'Símbolos',
            icon: const Icon(Icons.emoji_symbols),
            onSelected: onInsert,
            itemBuilder: (_) => [
              for (final s in _symbols) PopupMenuItem(value: s, height: 36, child: Text(s, style: const TextStyle(fontSize: 18))),
            ],
          ),
          if (u != null)
            ValueListenableBuilder<UndoHistoryValue>(
              valueListenable: u,
              builder: (context, v, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Deshacer',
                  icon: const Icon(Icons.undo),
                  onPressed: v.canUndo ? u.undo : null,
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: 'Rehacer',
                  icon: const Icon(Icons.redo),
                  onPressed: v.canRedo ? u.redo : null,
                  visualDensity: VisualDensity.compact,
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _TagsEditor extends StatefulWidget {
  const _TagsEditor({
    required this.tags,
    required this.input,
    required this.suggestions,
    required this.onChanged,
  });

  final List<String> tags;
  final TextEditingController input;
  final List<String> suggestions;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_TagsEditor> createState() => _TagsEditorState();
}

class _TagsEditorState extends State<_TagsEditor> {
  final _focusNode = FocusNode(debugLabel: 'tags');

  List<String> get tags => widget.tags;
  TextEditingController get input => widget.input;
  List<String> get suggestions => widget.suggestions;
  ValueChanged<List<String>> get onChanged => widget.onChanged;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final add = NotesRepository.normalizeTags([raw]);
    if (add.isEmpty) return;
    onChanged(NotesRepository.normalizeTags([...tags, ...add]));
    input.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in tags)
          InputChip(
            label: Text(t),
            onDeleted: () => onChanged([...tags]..remove(t)),
            deleteButtonTooltipMessage: 'Quitar $t',
          ),
      ]),
      const SizedBox(height: 8),
      RawAutocomplete<String>(
        textEditingController: input,
        focusNode: _focusNode,
        optionsBuilder: (v) {
          final q = v.text.trim().toLowerCase();
          if (q.isEmpty) return const Iterable<String>.empty();
          return suggestions.where((s) => s.contains(q) && !tags.contains(s)).take(8);
        },
        onSelected: _add,
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) => TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: const InputDecoration(
            labelText: 'Etiquetas',
            hintText: 'p. ej. cirugia::apendicitis (Enter para añadir)',
            prefixIcon: Icon(Icons.sell_outlined),
          ),
          onSubmitted: _add,
        ),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(dense: true, title: Text(o), onTap: () => onSelected(o)),
                ],
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
