import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../util/file_io.dart';
import '../widgets/common.dart';
import 'companions.dart';
import 'district_providers.dart';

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
Future<void> showCompanionEditor(BuildContext context, String companionId) =>
    showDialog<void>(
      context: context,
      builder: (_) => _CompanionEditor(companionId: companionId),
    );

class _CompanionEditor extends ConsumerStatefulWidget {
  const _CompanionEditor({required this.companionId});

  final String companionId;

  @override
  ConsumerState<_CompanionEditor> createState() => _CompanionEditorState();
}

class _CompanionEditorState extends ConsumerState<_CompanionEditor> {
  late final CompanionSpec _original = CompanionSpec.byId(widget.companionId);
  final _name = TextEditingController();
  final _role = TextEditingController();
  final _bio = TextEditingController();
  String? _imageId;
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
      _imageId = look?.imageId;
      _name.text = look?.name ?? '';
      _role.text = look?.role ?? '';
      _bio.text = look?.bio ?? '';
      _loaded = true;
    });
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

  CompanionLook get _look => CompanionLook(
        imageId: _imageId,
        name: _custom(_name, _original.name),
        role: _custom(_role, _original.role),
        bio: _custom(_bio, _original.bio),
      );

  Future<void> _pickImage() async {
    setState(() => _busy = true);
    try {
      final m = await pickSyncedImage(context, ref);
      if (m != null && mounted) setState(() => _imageId = m.id);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(CompanionLook? look) async {
    setState(() => _busy = true);
    await updatePersonalization(ref, (p) => p.withCompanionLook(widget.companionId, look));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final preview = _original.withLook(_look);
    return AlertDialog(
      title: Text('Personalizar a ${_original.name}'),
      content: SizedBox(
        width: 420,
        child: !_loaded
            ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CompanionPortrait(
                    spec: preview,
                    expression: CompanionExpression.happy,
                    size: 120,
                    aura: false,
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : _pickImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(_imageId == null ? 'Elegir imagen…' : 'Cambiar imagen…'),
                    ),
                    if (_imageId != null)
                      TextButton.icon(
                        onPressed: _busy ? null : () => setState(() => _imageId = null),
                        icon: const Icon(Icons.brush_outlined),
                        label: const Text('Usar el dibujo original'),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    'PNG, JPEG, GIF animado, WebP o BMP, hasta 8 MB. Se guarda en tu '
                    'cuenta y se ve en todos tus dispositivos.',
                    textAlign: TextAlign.center,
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
          onPressed: _busy || !_loaded ? null : () => _save(null),
          child: const Text('Restablecer original'),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy || !_loaded ? null : () => _save(_look),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
