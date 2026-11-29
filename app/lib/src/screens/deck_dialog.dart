import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Crea un mazo nuevo (opcionalmente dentro de [parentId]) o edita [deck].
Future<Deck?> showDeckDialog(
  BuildContext context,
  WidgetRef ref, {
  Deck? deck,
  String? parentId,
}) {
  return showDialog<Deck>(
    context: context,
    builder: (_) => _DeckDialog(deck: deck, parentId: parentId),
  );
}

class _DeckDialog extends ConsumerStatefulWidget {
  const _DeckDialog({this.deck, this.parentId});
  final Deck? deck;
  final String? parentId;

  @override
  ConsumerState<_DeckDialog> createState() => _DeckDialogState();
}

class _DeckDialogState extends ConsumerState<_DeckDialog> {
  late final _name = TextEditingController(text: widget.deck?.name ?? '');
  late final _description = TextEditingController(text: widget.deck?.description ?? '');
  late final _newLimit =
      TextEditingController(text: widget.deck?.newLimit?.toString() ?? '');
  late final _reviewLimit =
      TextEditingController(text: widget.deck?.reviewLimit?.toString() ?? '');
  late String? _parentId = widget.deck?.parentId ?? widget.parentId;
  late int? _color = widget.deck?.color;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _newLimit.dispose();
    _reviewLimit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final db = ref.read(databaseProvider);
    final newLimit = int.tryParse(_newLimit.text.trim());
    final reviewLimit = int.tryParse(_reviewLimit.text.trim());
    try {
      final Deck result;
      if (widget.deck == null) {
        result = await db.decks.create(
          name: _name.text,
          parentId: _parentId,
          description: _description.text,
          color: _color,
          newLimit: newLimit,
          reviewLimit: reviewLimit,
        );
      } else {
        result = widget.deck!.copyWith(
          name: _name.text,
          description: _description.text,
          parentId: _parentId,
          color: _color,
          newLimit: newLimit,
          reviewLimit: reviewLimit,
        );
        await db.decks.update(result);
      }
      if (mounted) Navigator.of(context).pop(result);
    } on DeckValidationException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tree = ref.watch(deckTreeProvider).value;
    final excluded = widget.deck == null || tree == null
        ? <String>{}
        : tree.subtreeIds(widget.deck!.id);
    final parents = tree == null
        ? <DeckNode>[]
        : tree.flatten().where((n) => !excluded.contains(n.deck.id)).toList();
    return AlertDialog(
      title: Text(widget.deck == null ? 'Nuevo mazo' : 'Editar mazo'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 120,
              decoration: InputDecoration(labelText: 'Nombre', errorText: _error),
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
              minLines: 1,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            LabeledDropdown<String?>(
              label: 'Mazo padre',
              value: parents.any((n) => n.deck.id == _parentId) ? _parentId : null,
              items: [
                const DropdownMenuItem(value: null, child: Text('— Ninguno (mazo principal) —')),
                for (final n in parents)
                  DropdownMenuItem(
                    value: n.deck.id,
                    child: Text('${'   ' * n.depth}${n.deck.name}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _parentId = v),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Color', style: Theme.of(context).textTheme.labelLarge),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _ColorChoice(
                color: null,
                selected: _color == null,
                onTap: () => setState(() => _color = null),
              ),
              for (final c in seedPalette)
                _ColorChoice(
                  color: c,
                  selected: _color == c,
                  onTap: () => setState(() => _color = c),
                ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _newLimit,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Nuevas por día',
                    helperText: 'Vacío = global',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _reviewLimit,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Repasos por día',
                    helperText: 'Vacío = global',
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(widget.deck == null ? 'Crear' : 'Guardar'),
        ),
      ],
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({required this.color, required this.selected, required this.onTap});
  final int? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: color == null ? 'Color del tema' : 'Color',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color == null ? scheme.secondaryContainer : Color(color!),
            border: Border.all(
              color: selected ? scheme.onSurface : Colors.transparent,
              width: 3,
            ),
          ),
          child: color == null ? Icon(Icons.auto_awesome, size: 16, color: scheme.onSecondaryContainer) : null,
        ),
      ),
    );
  }
}
