import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../characters/character_art.dart';
import '../characters/character_kit.dart';
import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import 'companions.dart';
import 'district_providers.dart';
import 'district_theme.dart';

/// Elige una imagen del dispositivo y la guarda en `media`, que se sincroniza
/// con la cuenta (se ve en todos los dispositivos). Admite PNG, JPEG, GIF
/// animado, WebP y BMP de hasta 8 MB. `null` si se cancela o no es válida.
Future<MediaRecord?> pickSyncedImage(BuildContext context, WidgetRef ref) async {
  final f = await pickFile(image: true);
  if (f == null || !context.mounted) return null;
  try {
    return await ref.read(databaseProvider).media.addImage(f.bytes, fileName: f.name);
  } on MediaValidationException catch (e) {
    if (context.mounted) showMessage(context, e.message);
    return null;
  }
}

/// Cambia la imagen, el nombre, el papel o la descripción de un acompañante.
/// Nada de esto toca tarjetas, historial ni FSRS.
///
/// Todo se ve en una vista previa antes de guardar: la imagen elegida no se
/// guarda en tu cuenta hasta pulsar «Guardar», y «Restablecer original» pide
/// confirmación. Con [pickImageFirst] se abre el selector de imagen nada más
/// mostrar el editor.
Future<void> showCompanionEditor(
  BuildContext context,
  String companionId, {
  bool pickImageFirst = false,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _CompanionEditor(companionId: companionId, pickImageFirst: pickImageFirst),
    );

class _CompanionEditor extends ConsumerStatefulWidget {
  const _CompanionEditor({required this.companionId, required this.pickImageFirst});

  final String companionId;
  final bool pickImageFirst;

  @override
  ConsumerState<_CompanionEditor> createState() => _CompanionEditorState();
}

class _CompanionEditorState extends ConsumerState<_CompanionEditor> {
  late final CompanionSpec _original = CompanionSpec.byId(widget.companionId);
  final _name = TextEditingController();
  final _role = TextEditingController();
  final _bio = TextEditingController();

  /// Imagen ya guardada del personaje (la de su aspecto actual).
  String? _imageId;

  /// Imagen elegida ahora y todavía sin guardar (se guarda con «Guardar»).
  Uint8List? _pending;
  String _pendingName = '';

  /// Hay un aspecto propio guardado (se puede restablecer).
  bool _hasSaved = false;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await ref.read(databaseProvider).settings.personalization();
    final look = p.companionLooks[widget.companionId];
    if (!mounted) return;
    setState(() {
      _hasSaved = look != null && !look.isEmpty;
      _imageId = look?.imageId;
      _name.text = look?.name ?? '';
      _role.text = look?.role ?? '';
      _bio.text = look?.bio ?? '';
      _loaded = true;
    });
    if (widget.pickImageFirst) unawaited(_pickImage());
  }

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _bio.dispose();
    super.dispose();
  }

  /// Texto propio, o `null` si está vacío o es igual al original.
  static String? _custom(TextEditingController c, String original) {
    final t = c.text.trim();
    return (t.isEmpty || t == original) ? null : t;
  }

  /// Aspecto con lo que hay en pantalla (sin la imagen nueva, que aún no
  /// tiene identificador hasta guardarse).
  CompanionLook get _look => CompanionLook(
        imageId: _pending == null ? _imageId : null,
        name: _custom(_name, _original.name),
        role: _custom(_role, _original.role),
        bio: _custom(_bio, _original.bio),
      );

  Future<void> _pickImage() async {
    setState(() => _busy = true);
    try {
      final PickedFile? picked;
      try {
        picked = await pickFile(image: true);
      } on Exception {
        if (mounted) showMessage(context, 'No se pudo abrir el selector de imágenes.');
        return;
      }
      if (picked == null || !mounted) return;
      final f = picked;
      // La misma revisión que hace «Guardar», para avisar antes.
      if (f.bytes.isEmpty) {
        showMessage(context, 'El archivo está vacío.');
      } else if (f.bytes.length > MediaRepository.maxBytes) {
        showMessage(context, 'La imagen supera 8 MB. Redúcela antes de añadirla.');
      } else if (!MediaRepository.allowedMimes.contains(MediaRepository.sniffMime(f.bytes))) {
        showMessage(context, 'Formato no admitido. Usa PNG, JPEG, GIF, WebP o BMP.');
      } else {
        setState(() {
          _pending = f.bytes;
          _pendingName = f.name;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Vuelve al dibujo original en la vista previa (se aplica al guardar).
  void _useOriginalImage() => setState(() {
        _pending = null;
        _pendingName = '';
        _imageId = null;
      });

  Future<void> _save() async {
    setState(() => _busy = true);
    var look = _look;
    final bytes = _pending;
    if (bytes != null) {
      try {
        final m = await ref.read(databaseProvider).media.addImage(bytes, fileName: _pendingName);
        look = look.withImage(m.id);
      } on MediaValidationException catch (e) {
        if (mounted) {
          setState(() => _busy = false);
          showMessage(context, e.message);
        }
        return;
      }
    }
    await updatePersonalization(ref, (p) => p.withCompanionLook(widget.companionId, look));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Restablecer a ${_original.name}?'),
        content: const Text(
          'Vuelven su dibujo, nombre, cargo y descripción originales. Lo que '
          'personalizaste dejará de usarse.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Restablecer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    await updatePersonalization(ref, (p) => p.withCompanionLook(widget.companionId, null));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final preview = _original.withLook(_look);
    final hasImage = _pending != null || _imageId != null;
    return AlertDialog(
      title: Text('Personalizar a ${_original.name}'),
      content: SizedBox(
        width: 460,
        child: !_loaded
            ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Vista previa', style: TextStyle(fontSize: 12, letterSpacing: 0.6, color: c.muted)),
                  const SizedBox(height: 6),
                  _EditorPreview(spec: preview, bytes: _pending),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.tonalIcon(
                      key: const ValueKey('editor-imagen'),
                      onPressed: _busy ? null : _pickImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(hasImage ? 'Cambiar imagen…' : 'Elegir imagen…'),
                    ),
                    if (hasImage)
                      TextButton.icon(
                        onPressed: _busy ? null : _useOriginalImage,
                        icon: const Icon(Icons.brush_outlined),
                        label: const Text('Usar el dibujo original'),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    _pending != null
                        ? 'La imagen se guarda en tu cuenta al pulsar «Guardar».'
                        : 'PNG, JPEG, GIF animado, WebP o BMP, hasta 8 MB. Se guarda en tu '
                            'cuenta y se ve en todos tus dispositivos.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _name,
                    maxLength: CompanionLook.maxName,
                    decoration: InputDecoration(labelText: 'Nombre', hintText: _original.name),
                    onChanged: (_) => setState(() {}),
                  ),
                  TextField(
                    controller: _role,
                    maxLength: CompanionLook.maxRole,
                    decoration: InputDecoration(labelText: 'Papel', hintText: _original.role),
                    onChanged: (_) => setState(() {}),
                  ),
                  TextField(
                    controller: _bio,
                    maxLength: CompanionLook.maxBio,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(labelText: 'Descripción', hintText: _original.bio),
                    onChanged: (_) => setState(() {}),
                  ),
                ]),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _busy || !_loaded || !_hasSaved ? null : _reset,
          child: const Text('Restablecer original'),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy || !_loaded ? null : _save,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Cómo se verá el personaje: su ilustración y los textos que se verán en la
/// tarjeta y el expediente. Una imagen aún sin guardar se ve igual que ya guardada.
class _EditorPreview extends StatelessWidget {
  const _EditorPreview({required this.spec, required this.bytes});

  final CompanionSpec spec;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    return DecoratedBox(
      decoration: characterPanelDecoration(context, border: c.gold.withValues(alpha: 0.5), bevel: 12),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 112,
            child: AspectRatio(
              aspectRatio: 0.8,
              child: ClipPath(
                clipper: ShapeBorderClipper(shape: BeveledRectangleBorder(borderRadius: BorderRadius.circular(10))),
                child: CharacterArt(
                  key: const ValueKey('editor-vista'),
                  spec: spec,
                  bytes: bytes,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(spec.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayFont(size: 18, color: c.text)),
              const SizedBox(height: 4),
              Text(spec.role,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c.gold)),
              const SizedBox(height: 6),
              Text(spec.bio, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
