import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_providers.dart';
import '../district/district_theme.dart';
import '../district/flashcard_surface.dart';
import '../district/scenes.dart';
import '../media/image_intake.dart';
import '../media/image_processor.dart';
import '../media/paste_drop.dart';
import '../state/providers.dart';
import '../study/study_kit.dart';
import '../util/file_io.dart';
import '../widgets/card_view.dart';
import '../widgets/common.dart';
import '../widgets/markup_view.dart';
import 'editor_images.dart';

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

  /// La vista previa muestra solo la pregunta (anverso) en vez de la tarjeta
  /// completa.
  bool _previewFront = false;
  bool _dirty = false;
  bool _saving = false;
  String? _savedLabel;
  List<String> _problems = [];
  Timer? _autosave;

  // Imágenes: alta definición para las siguientes, progreso real y cola (se
  // procesan de una en una aunque se peguen varias seguidas).
  bool _hd = false;
  String? _imageStatus;
  double? _imageProgress;
  Future<void> _imageQueue = Future.value();
  void Function()? _stopListening;
  late final ImageIntake _intake = ImageIntake(_db);

  bool get _isNew => widget.noteId == null;

  /// Se captura al iniciar para poder guardar también desde dispose().
  late final RepasaDatabase _db;

  @override
  void initState() {
    super.initState();
    _db = ref.read(databaseProvider);
    unawaited(_load());
    // Web: Ctrl+V con una captura o soltar imágenes sobre la página.
    _stopListening = listenForPastedImages((files) {
      if (!_loading) unawaited(_addImages(files));
    });
  }

  @override
  void dispose() {
    _stopListening?.call();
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

  /// Aplica un cambio de formato de [MarkupEdit] al campo activo.
  void _edit(MarkupEditResult Function(String text, int start, int end) change) {
    final c = _active;
    if (c == null) return;
    final sel = c.selection;
    final text = c.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final r = change(text, start, end);
    c.value = TextEditingValue(
      text: r.text,
      selection: TextSelection(baseOffset: r.start, extentOffset: r.end),
    );
    _focus[_activeField]?.requestFocus();
    _changed();
  }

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

  // ------------------------------------------------------------- imágenes

  String _fieldLabel(String key) => _type.fieldDef(key)?.label ?? key;

  /// Texto alternativo inicial a partir del nombre del archivo (las capturas
  /// pegadas no tienen un nombre útil).
  static String _altFromName(String name) {
    final base = name.replaceAll(RegExp(r'\.[A-Za-z0-9]{1,5}$'), '').trim();
    final generic = RegExp(r'^(image|imagen|pegada|captura|screenshot)([-_ ]?\d*)?$', caseSensitive: false);
    return generic.hasMatch(base) ? '' : base;
  }

  Future<void> _addImages(List<IncomingFile> files, {String? field, int? replaceIndex}) {
    final target = field ?? _activeField ?? _type.fields.first.key;
    _imageQueue = _imageQueue
        .then((_) => _processImages(files, target, replaceIndex))
        .catchError((Object _) {});
    return _imageQueue;
  }

  Future<void> _processImages(List<IncomingFile> files, String field, int? replaceIndex) async {
    var added = 0;
    for (var i = 0; i < files.length; i++) {
      if (!mounted) return;
      final f = files[i];
      void stage(ImageStage s) {
        if (!mounted) return;
        setState(() {
          final prefix = files.length > 1 ? 'Imagen ${i + 1} de ${files.length} · ' : '';
          _imageStatus = '$prefix${s.label}…';
          _imageProgress = (i + (s.index + 1) / ImageStage.values.length) / files.length;
        });
      }

      try {
        final rec = await _intake.add(f.bytes, fileName: f.name, hd: _hd, onStage: stage);
        final c = _controllers[field];
        if (c == null || !mounted) continue;
        if (replaceIndex != null && i == 0) {
          c.text = Markup.replaceImageAt(c.text, replaceIndex, mediaId: rec.id);
        } else {
          c.text = Markup.appendImage(c.text, Markup.imageRef(rec.id, alt: _altFromName(f.name)));
        }
        added++;
        _changed();
      } on MediaValidationException catch (e) {
        if (mounted) showMessage(context, e.message);
      } on Object {
        if (mounted) showMessage(context, 'No se pudo agregar la imagen.');
      }
    }
    if (!mounted) return;
    setState(() {
      _imageStatus = null;
      _imageProgress = null;
    });
    if (added > 0 && replaceIndex == null) {
      final label = _fieldLabel(field);
      showMessage(context, added == 1 ? 'Imagen agregada a «$label»' : '$added imágenes agregadas a «$label»');
    }
  }

  Future<void> _pickImage({String? field, int? replaceIndex}) async {
    final target = field ?? _activeField;
    final file = await pickFile(image: true);
    if (file == null) return;
    await _addImages([IncomingFile(file.name, file.bytes)], field: target, replaceIndex: replaceIndex);
  }

  Future<void> _pasteImage() async {
    final target = _activeField;
    try {
      final files = await readClipboardImages();
      if (files.isEmpty) {
        if (mounted) showMessage(context, 'No hay una imagen en el portapapeles.');
        return;
      }
      await _addImages(files, field: target);
    } on Object {
      if (mounted) {
        showMessage(context,
            'El navegador no dejó leer el portapapeles con el botón. Usa Ctrl+V (en el teléfono, mantén pulsado un campo y elige «Pegar»).');
      }
    }
  }

  Future<void> _imageAction(String field, int index, FieldImageAction action) async {
    final c = _controllers[field];
    if (c == null) return;
    final images = Markup.images(c.text);
    if (index < 0 || index >= images.length) return;
    switch (action) {
      case FieldImageAction.view:
        viewFieldImages(context, c.text, index);
        return;
      case FieldImageAction.left:
        c.text = Markup.swapImages(c.text, index, index - 1);
      case FieldImageAction.right:
        c.text = Markup.swapImages(c.text, index, index + 1);
      case FieldImageAction.text:
        final res = await editImageTexts(context, alt: images[index].alt, caption: images[index].caption);
        if (res == null || !mounted) return;
        c.text = Markup.replaceImageAt(c.text, index, alt: res.alt, caption: res.caption);
      case FieldImageAction.replace:
        await _pickImage(field: field, replaceIndex: index);
        return;
      case FieldImageAction.delete:
        final ok = await confirmDialog(
          context,
          title: 'Quitar imagen',
          message: 'La imagen ${index + 1} se quitará de «${_fieldLabel(field)}».',
          confirmLabel: 'Quitar',
          destructive: true,
        );
        if (!ok || !mounted) return;
        c.text = Markup.removeImageAt(c.text, index);
    }
    _changed();
  }

  Future<void> _resetProgress() async {
    final note = _note;
    if (note == null) return;
    final cards = await _db.cards.forNote(note.id);
    if (!mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Reiniciar progreso',
      message: cards.length == 1
          ? 'La tarjeta volverá a ser nueva: se pierden su intervalo, estabilidad, dificultad, '
              'repeticiones, fallos y la fecha del próximo repaso. El historial de repasos se '
              'conserva. Guardar la nota nunca hace esto.'
          : 'Las ${cards.length} tarjetas de esta nota volverán a ser nuevas: se pierden su '
              'intervalo, estabilidad, dificultad, repeticiones, fallos y la fecha del próximo '
              'repaso. El historial de repasos se conserva. Guardar la nota nunca hace esto.',
      confirmLabel: 'Reiniciar',
      destructive: true,
    );
    if (!ok) return;
    final n = await _db.reviews.resetToNew([for (final c in cards) c.id]);
    if (mounted) {
      showMessage(context, n == 0 ? 'Las tarjetas ya eran nuevas.' : 'Progreso reiniciado ($n).');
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
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;
    final narrow = width < 720;
    final cinematic = DistrictColors.of(context).cinematic;
    final editor = _editor(context);
    final preview = _previewPane(context);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!_isNew) {
          // Una nota existente se guarda al salir; solo se avisa si no se pudo
          // guardar (por ejemplo, si quedó vacío un campo obligatorio).
          while (_saving) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          _autosave?.cancel();
          final saved = !_dirty || await _save(silent: true);
          if (!context.mounted) return;
          if (saved) {
            Navigator.of(context).pop();
            return;
          }
        }
        final discard = await confirmDialog(
          context,
          title: _isNew ? '¿Descartar la tarjeta?' : '¿Salir sin guardar?',
          message: _isNew
              ? 'No se ha guardado.'
              : 'Los cambios no se pudieron guardar${_problems.isEmpty ? '.' : ': ${_problems.join(' ')}'}',
          confirmLabel: _isNew ? 'Descartar' : 'Salir sin guardar',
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
        child: _backdrop(cinematic, Scaffold(
          backgroundColor: cinematic ? Colors.transparent : null,
          appBar: AppBar(
            backgroundColor: cinematic ? Colors.transparent : null,
            surfaceTintColor: Colors.transparent,
            iconTheme: const IconThemeData(color: DistrictPalette.gold),
            actionsIconTheme: const IconThemeData(color: DistrictPalette.gold),
            titleSpacing: 4,
            title: Row(children: [
              Icon(_isNew ? Icons.note_add_outlined : Icons.edit_note_rounded,
                  color: DistrictPalette.gold, size: narrow ? 26 : 32),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  _isNew ? 'NUEVA TARJETA' : 'EDITAR NOTA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: displayFont(size: narrow ? 20 : 26, weight: 700, color: DistrictPalette.gold, spacing: 1.8),
                ),
              ),
            ]),
            actions: [
              if (_savedLabel != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Text(_savedLabel!, style: const TextStyle(fontSize: 12, color: DistrictPalette.muted)),
                  ),
                ),
              if (!wide)
                IconButton(
                  tooltip: _preview ? 'Editar' : 'Vista previa',
                  icon: Icon(_preview ? Icons.edit_outlined : Icons.visibility_outlined, color: DistrictPalette.gold),
                  onPressed: () => setState(() => _preview = !_preview),
                ),
              if (!_isNew)
                PopupMenuButton<String>(
                  tooltip: 'Más opciones de la nota',
                  icon: const Icon(Icons.more_vert, color: DistrictPalette.gold),
                  onSelected: (v) {
                    if (v == 'dup') unawaited(_duplicate());
                    if (v == 'reset') unawaited(_resetProgress());
                    if (v == 'del') unawaited(_delete());
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'dup', child: Text('Duplicar')),
                    PopupMenuItem(value: 'reset', child: Text('Reiniciar progreso…')),
                    PopupMenuItem(value: 'del', child: Text('Eliminar')),
                  ],
                ),
            ],
          ),
          body: SafeArea(
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 11, child: editor),
                    Expanded(flex: 10, child: preview),
                  ])
                : (_preview ? preview : editor),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(narrow ? 12 : 16, 8, narrow ? 12 : 16, 12),
              child: Row(children: [
                if (_isNew)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: DistrictPalette.gold,
                        side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.7)),
                        backgroundColor: Colors.black.withValues(alpha: 0.35),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _save(addAnother: true),
                      child: const Text('Guardar y añadir otra', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                if (_isNew) const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: DistrictPalette.crimson,
                      foregroundColor: DistrictPalette.ivory,
                      side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.75)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 0.6),
                    ),
                    onPressed: () => _isNew ? _save() : _save().then((_) {
                      if (context.mounted && !_dirty) context.pop();
                    }),
                    child: Text(_isNew ? 'Guardar' : 'Listo'),
                  ),
                ),
              ]),
            ),
          ),
        )),
      ),
    );
  }

  /// En el tema del Distrito, la escena de fondo (atenuada) detrás de la
  /// pantalla, como en el estudio.
  Widget _backdrop(bool cinematic, Widget child) {
    if (!cinematic) return child;
    return Stack(fit: StackFit.expand, children: [
      CinematicScene(background: personalizationOf(ref).background, particles: false, dim: 0.78),
      child,
    ]);
  }

  Widget _editor(BuildContext context) {
    final decks = ref.watch(deckTreeProvider).value;
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    return ListView(
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 20, 8, 12, 16),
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
          onColor: (color) => _edit((t, a, b) => MarkupEdit.color(t, a, b, color)),
          onHeading: (level) => _edit((t, a, b) => MarkupEdit.heading(t, a, b, level)),
          onCallout: (kind) => _edit((t, a, b) => MarkupEdit.callout(t, a, b, kind)),
          onRule: () => _edit(MarkupEdit.rule),
          onAlign: (align) => _edit((t, a, b) => MarkupEdit.align(t, a, b, align)),
          imagesBusy: _imageStatus != null,
          hd: _hd,
          onImageFile: () => unawaited(_pickImage()),
          onImagePaste: pasteAndDropSupported ? () => unawaited(_pasteImage()) : null,
          onToggleHd: () => setState(() => _hd = !_hd),
        ),
        if (pasteAndDropSupported)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'Pega (Ctrl+V) o arrastra imágenes: se agregan a «${_fieldLabel(_activeField ?? _type.fields.first.key)}»'
              '${_hd ? ' en alta definición' : ''}.',
              style: const TextStyle(fontSize: 12, color: DistrictPalette.muted),
            ),
          ),
        if (_imageStatus != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LinearProgressIndicator(value: _imageProgress),
              const SizedBox(height: 4),
              Text(_imageStatus!, style: const TextStyle(fontSize: 12)),
            ]),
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
              // Rótulo siempre arriba, en dorado, como en la maqueta.
              floatingLabelBehavior: FloatingLabelBehavior.always,
              floatingLabelStyle: const TextStyle(color: DistrictPalette.gold, fontWeight: FontWeight.w600),
              labelStyle: const TextStyle(color: DistrictPalette.gold),
              helperStyle: const TextStyle(color: DistrictPalette.muted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.35)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: DistrictPalette.gold, width: 1.4),
              ),
            ),
            onChanged: (_) => _changed(),
          ),
          FieldImageStrip(
            text: _controllers[f.key]?.text ?? '',
            enabled: _imageStatus == null,
            onAction: (i, a) => unawaited(_imageAction(f.key, i, a)),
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
        const Text(
          'Formato: **negrita**, *cursiva*, __subrayado__, ==resaltado==, '
          'x^2^, H~2~O, \$fórmula\$, listas con "- ", tablas con "| a | b |", '
          '{rojo: color}, "# título", "> recuadro", "---" (línea) y "::: centro" … ":::" (alineación). '
          'Atajos: Ctrl+B/I/U, Ctrl+Shift+C (cloze), Ctrl+S (guardar), Ctrl+Enter (guardar y otra).',
          style: TextStyle(fontSize: 12, color: DistrictPalette.muted),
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
    final look = personalizationOf(ref);
    final cinematic = DistrictColors.of(context).cinematic;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    // Misma superficie que en el estudio: así se ve la tarjeta tal cual.
    Widget surface(Widget child) =>
        cinematic ? StudyCardFrame(child: child) : FlashcardSurface(style: look.cardStyle, child: child);
    return ListView(
      padding: EdgeInsets.fromLTRB(12, 8, narrow ? 12 : 20, 16),
      children: [
        Row(children: [
          const Icon(Icons.visibility_outlined, size: 18, color: DistrictPalette.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Vista previa',
                style: displayFont(size: 15, weight: 600, color: DistrictPalette.gold, spacing: 1.2)),
          ),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: DistrictPalette.ivory,
              selectedForegroundColor: DistrictPalette.ivory,
              selectedBackgroundColor: DistrictPalette.crimson.withValues(alpha: 0.85),
              side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.55)),
            ),
            segments: const [
              ButtonSegment(value: true, label: Text('Pregunta')),
              ButtonSegment(value: false, label: Text('Completa')),
            ],
            selected: {_previewFront},
            onSelectionChanged: (s) => setState(() => _previewFront = s.first),
          ),
        ]),
        const SizedBox(height: 12),
        for (final ord in ords) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(_type.cardName(ord),
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: DistrictPalette.muted)),
          ),
          surface(
            CardFace(
              card: CardRecord(id: 'p$ord', noteId: note.id, deckId: '', ord: ord, createdAt: 0, updatedAt: 0),
              note: note,
              type: _type,
              showBack: !_previewFront,
              textScale: appearance.cardTextScale * 0.85,
            ),
          ),
          const SizedBox(height: 20),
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
    required this.onColor,
    required this.onHeading,
    required this.onCallout,
    required this.onRule,
    required this.onAlign,
    required this.imagesBusy,
    required this.hd,
    required this.onImageFile,
    required this.onImagePaste,
    required this.onToggleHd,
  });

  final bool isCloze;
  final UndoHistoryController? undo;
  final void Function(String before, String after, {String placeholder}) onWrap;
  final void Function(String) onInsert;
  final VoidCallback onCloze;
  final VoidCallback onList;
  final ValueChanged<MarkupColor> onColor;
  final ValueChanged<int> onHeading;
  final ValueChanged<CalloutKind?> onCallout;
  final VoidCallback onRule;
  final ValueChanged<MarkupAlign?> onAlign;
  final bool imagesBusy;
  final bool hd;
  final VoidCallback onImageFile;
  final VoidCallback? onImagePaste;
  final VoidCallback onToggleHd;

  static const _symbols = [
    'α', 'β', 'γ', 'δ', 'μ', 'π', 'Δ', '±', '×', '÷', '≈', '≠', '≤', '≥',
    '→', '←', '↑', '↓', '↔', '°', '‰', '²', '³', '½', '√', '∞', '♂', '♀',
  ];

  @override
  Widget build(BuildContext context) {
    final u = undo;
    final scheme = Theme.of(context).colorScheme;
    Widget b(IconData icon, String tip, VoidCallback onTap) =>
        IconButton(tooltip: tip, icon: Icon(icon), onPressed: onTap, visualDensity: VisualDensity.compact);
    Widget item(IconData icon, String label, {Color? color}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ]);
    return _ToolbarFrame(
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
          PopupMenuButton<MarkupColor>(
            tooltip: 'Color del texto',
            icon: const Icon(Icons.format_color_text),
            onSelected: onColor,
            itemBuilder: (_) => [
              for (final c in MarkupColor.values)
                PopupMenuItem(
                  value: c,
                  height: 40,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: resolveMarkupColor(c, scheme).color,
                        shape: BoxShape.circle,
                        border: Border.all(color: scheme.outline),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: Text(c.label, overflow: TextOverflow.ellipsis)),
                  ]),
                ),
            ],
          ),
          PopupMenuButton<int>(
            tooltip: 'Título',
            icon: const Icon(Icons.title),
            onSelected: onHeading,
            itemBuilder: (_) => [
              PopupMenuItem(value: 1, child: Text('Título', style: Theme.of(context).textTheme.titleLarge)),
              PopupMenuItem(value: 2, child: Text('Subtítulo', style: Theme.of(context).textTheme.titleMedium)),
              const PopupMenuItem(value: 0, child: Text('Texto normal')),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'Recuadro',
            icon: const Icon(Icons.format_quote),
            onSelected: (v) => onCallout(v == 'quitar' ? null : CalloutKind.fromName(v)),
            itemBuilder: (_) => [
              for (final k in CalloutKind.values)
                PopupMenuItem(
                  value: k.id,
                  child: item(
                    calloutStyle(k, scheme).$2 ?? Icons.format_quote,
                    k == CalloutKind.nota ? 'Recuadro simple' : k.label,
                    color: calloutStyle(k, scheme).$1,
                  ),
                ),
              PopupMenuItem(value: 'quitar', child: item(Icons.format_clear, 'Quitar recuadro')),
            ],
          ),
          b(Icons.horizontal_rule, 'Línea separadora', onRule),
          PopupMenuButton<String>(
            tooltip: 'Alineación',
            icon: const Icon(Icons.format_align_center),
            onSelected: (v) => onAlign(v == 'quitar' ? null : MarkupAlign.fromName(v)),
            itemBuilder: (_) => [
              for (final a in MarkupAlign.values)
                PopupMenuItem(
                  value: a.id,
                  child: item(
                    switch (a) {
                      MarkupAlign.izquierda => Icons.format_align_left,
                      MarkupAlign.centro => Icons.format_align_center,
                      MarkupAlign.derecha => Icons.format_align_right,
                      MarkupAlign.justificado => Icons.format_align_justify,
                    },
                    a.label,
                  ),
                ),
              PopupMenuItem(value: 'quitar', child: item(Icons.format_clear, 'Quitar alineación')),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'Imagen',
            enabled: !imagesBusy,
            icon: Icon(hd ? Icons.hd_outlined : Icons.image_outlined),
            onSelected: (v) {
              if (v == 'file') onImageFile();
              if (v == 'paste') onImagePaste?.call();
              if (v == 'hd') onToggleHd();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'file', child: Text('Agregar desde archivo o galería…')),
              if (onImagePaste != null) const PopupMenuItem(value: 'paste', child: Text('Pegar imagen')),
              CheckedPopupMenuItem(
                value: 'hd',
                checked: hd,
                child: const Text('Alta definición (hasta 3200 px)'),
              ),
            ],
          ),
          if (isCloze)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: DistrictPalette.gold),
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

/// Marco de la barra de formato: fondo oscuro, borde dorado e iconos dorados.
class _ToolbarFrame extends StatelessWidget {
  const _ToolbarFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.black.withValues(alpha: 0.4),
        border: Border.all(color: DistrictPalette.gold.withValues(alpha: 0.4)),
      ),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            foregroundColor: DistrictPalette.gold,
            disabledForegroundColor: DistrictPalette.gold.withValues(alpha: 0.3),
          ),
        ),
        child: IconTheme(data: const IconThemeData(color: DistrictPalette.gold), child: child),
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
            label: Text(t, style: const TextStyle(color: DistrictPalette.ivory)),
            backgroundColor: Colors.black.withValues(alpha: 0.35),
            side: BorderSide(color: DistrictPalette.gold.withValues(alpha: 0.5)),
            deleteIconColor: DistrictPalette.gold,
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
            prefixIcon: Icon(Icons.sell_outlined, color: DistrictPalette.gold),
            floatingLabelStyle: TextStyle(color: DistrictPalette.gold, fontWeight: FontWeight.w600),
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
