import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart' show PadButton;

import 'pad_icons.dart';
import 'pad_scope.dart';

/// Teclado en pantalla para usar solo con el mando. Se abre con ✕/A sobre un
/// campo de texto y escribe en el propio campo (su controlador, sus
/// formateadores y su `onChanged`), de modo que las validaciones de cada
/// pantalla siguen igual. ○ cancela y deja el texto como estaba.
class PadKeyboard {
  PadKeyboard._();

  static bool _open = false;
  static bool get isOpen => _open;

  /// El campo de texto al que pertenece [context] (un foco dentro de él).
  static EditableTextState? editableOf(BuildContext context) {
    if (context is StatefulElement && context.state is EditableTextState) {
      return context.state as EditableTextState;
    }
    return context.findAncestorStateOfType<EditableTextState>();
  }

  /// Abre el teclado para el campo enfocado. No hace nada si el campo es de
  /// solo lectura o ya hay un teclado abierto.
  static void open(BuildContext focusContext, PadScope scope) {
    final state = editableOf(focusContext);
    if (state == null || _open || state.widget.readOnly) return;
    unawaited(_show(state, scope));
  }

  static Future<void> _show(EditableTextState state, PadScope scope) async {
    _open = true;
    final original = state.textEditingValue;
    bool? accepted;
    try {
      accepted = await showDialog<bool>(
        context: state.context,
        builder: (_) => _KeyboardDialog(state: state, scope: scope),
      );
    } finally {
      _open = false;
    }
    if (!state.mounted) return;
    if (accepted != true) {
      state.userUpdateTextEditingValue(original, SelectionChangedCause.keyboard);
      return;
    }
    // Como pulsar «Intro» en un campo de una línea que lo escucha.
    if (state.widget.maxLines == 1 && state.widget.onSubmitted != null) {
      state.performAction(TextInputAction.done);
    }
  }
}

enum _Layer {
  lower('minúsculas'),
  upper('mayúsculas'),
  accents('acentos y signos'),
  symbols('números y símbolos'),
  numbers('números');

  const _Layer(this.title);
  final String title;
}

const _rows = <_Layer, List<String>>{
  _Layer.lower: ['qwertyuiop', 'asdfghjklñ', 'zxcvbnm,.-'],
  _Layer.upper: ['QWERTYUIOP', 'ASDFGHJKLÑ', 'ZXCVBNM;:_'],
  _Layer.accents: ['áéíóúüñ¿¡°', 'ÁÉÍÓÚÜÑ±µ%', '≥≤→←↑↓²³½·'],
  _Layer.symbols: [
    '1234567890',
    r'@#$%&*+-=/',
    r'()[]{}<>_\|',
    '.,;:!?"\'~^',
  ],
  _Layer.numbers: ['123', '456', '789', '.0-,'],
};

class _KeyboardDialog extends StatefulWidget {
  const _KeyboardDialog({required this.state, required this.scope});
  final EditableTextState state;
  final PadScope scope;

  @override
  State<_KeyboardDialog> createState() => _KeyboardDialogState();
}

class _KeyboardDialogState extends State<_KeyboardDialog> {
  late final PadClaim _claim;
  late final List<_Layer> _layers;
  late _Layer _layer;
  bool _done = false;

  EditableTextState get _s => widget.state;
  TextEditingController get _controller => _s.widget.controller;
  bool get _multiline => _s.widget.maxLines != 1;

  @override
  void initState() {
    super.initState();
    final type = _s.widget.keyboardType;
    final numeric =
        type.index == TextInputType.number.index ||
        type.index == TextInputType.phone.index;
    _layers = numeric
        ? [_Layer.numbers]
        : [_Layer.lower, _Layer.upper, _Layer.accents, _Layer.symbols];
    _layer = _layers.first;
    _controller.addListener(_changed);
    // Los botones del mando que este teclado usa; el resto (✕, ○, cruceta)
    // los maneja la capa global.
    _claim = PadClaim(owns: () => false, overrides: () => true, onPress: _onPad);
    widget.scope.addClaim(_claim);
  }

  @override
  void dispose() {
    // Si el árbol se destruye con el teclado abierto, no queda «abierto».
    PadKeyboard._open = false;
    widget.scope.removeClaim(_claim);
    _controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  bool _onPad(PadButton button) {
    switch (button) {
      case PadButton.west:
        _backspace();
      case PadButton.north:
        _insert(' ');
      case PadButton.leftBumper:
        _cursor(-1);
      case PadButton.rightBumper:
        _cursor(1);
      case PadButton.leftTrigger:
        _cycle(-1);
      case PadButton.rightTrigger:
        _cycle(1);
      case PadButton.start:
        _finish(true);
      default:
        return false;
    }
    return true;
  }

  void _finish(bool accept) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(accept);
  }

  TextSelection _selection(TextEditingValue v) {
    final s = v.selection;
    if (!s.isValid) return TextSelection.collapsed(offset: v.text.length);
    final len = v.text.length;
    return TextSelection(
      baseOffset: s.start.clamp(0, len),
      extentOffset: s.end.clamp(0, len),
    );
  }

  void _set(String text, int offset) => _s.userUpdateTextEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    ),
    SelectionChangedCause.keyboard,
  );

  void _insert(String text) {
    final v = _s.textEditingValue;
    final sel = _selection(v);
    _set(v.text.replaceRange(sel.start, sel.end, text), sel.start + text.length);
  }

  void _backspace() {
    final v = _s.textEditingValue;
    final sel = _selection(v);
    if (!sel.isCollapsed) {
      _set(v.text.replaceRange(sel.start, sel.end, ''), sel.start);
      return;
    }
    final end = sel.start;
    if (end <= 0) return;
    var from = end - 1;
    final units = v.text.codeUnits;
    if (from > 0 &&
        units[from] >= 0xDC00 &&
        units[from] <= 0xDFFF &&
        units[from - 1] >= 0xD800 &&
        units[from - 1] <= 0xDBFF) {
      from--;
    }
    _set(v.text.replaceRange(from, end, ''), from);
  }

  void _cursor(int delta) {
    final v = _s.textEditingValue;
    final sel = _selection(v);
    var offset = delta < 0 ? sel.start : sel.end;
    if (sel.isCollapsed) offset = (offset + delta).clamp(0, v.text.length);
    _s.userUpdateTextEditingValue(
      v.copyWith(selection: TextSelection.collapsed(offset: offset)),
      SelectionChangedCause.keyboard,
    );
  }

  void _cycle(int delta) {
    if (_layers.length < 2) return;
    final next = (_layers.indexOf(_layer) + delta) % _layers.length;
    setState(() => _layer = _layers[next]);
  }

  void _shift() =>
      setState(() => _layer = _layer == _Layer.lower ? _Layer.upper : _Layer.lower);

  Widget _button(
    String label,
    VoidCallback onTap, {
    int flex = 1,
    bool primary = false,
    bool autofocus = false,
    String? tooltip,
  }) {
    final child = Text(label, maxLines: 1, overflow: TextOverflow.clip);
    final style = FilledButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 44),
    );
    Widget button = primary
        ? FilledButton(
            autofocus: autofocus,
            onPressed: onTap,
            style: style,
            child: child,
          )
        : FilledButton.tonal(
            autofocus: autofocus,
            onPressed: onTap,
            style: style,
            child: child,
          );
    if (tooltip != null) button = Tooltip(message: tooltip, child: button);
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: SizedBox(height: 44, child: button),
      ),
    );
  }

  Widget _preview() {
    final v = _s.textEditingValue;
    final text = _s.widget.obscureText ? '•' * v.text.length : v.text;
    final offset = (v.selection.isValid ? v.selection.baseOffset : text.length)
        .clamp(0, text.length);
    final from = (offset - 50).clamp(0, offset);
    final to = (offset + 50).clamp(offset, text.length);
    final shown =
        '${from > 0 ? '…' : ''}${text.substring(from, offset)}│'
        '${text.substring(offset, to)}${to < text.length ? '…' : ''}';
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        shown.replaceAll('\n', '↵'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }

  Widget _hints() {
    final family = widget.scope.family.value;
    const items = <(PadButton, String)>[
      (PadButton.west, 'Borrar'),
      (PadButton.north, 'Espacio'),
      (PadButton.leftBumper, 'Cursor ◀'),
      (PadButton.rightBumper, 'Cursor ▶'),
      (PadButton.leftTrigger, 'Teclas ◂'),
      (PadButton.rightTrigger, 'Teclas ▸'),
      (PadButton.start, 'Listo'),
      (PadButton.east, 'Salir sin cambios'),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        for (final (button, text) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PadIcon(button, family: family, size: 22),
              const SizedBox(width: 3),
              Text(text, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows[_layer]!;
    final switchable = _layers.length > 1;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Teclado · ${_layer.title}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                _preview(),
                const SizedBox(height: 8),
                for (var r = 0; r < rows.length; r++)
                  Row(
                    children: [
                      for (var i = 0; i < rows[r].length; i++)
                        _button(
                          rows[r][i],
                          () => _insert(rows[r][i]),
                          autofocus: r == 0 && i == 0,
                        ),
                    ],
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (switchable) ...[
                      _button(
                        _layer == _Layer.lower ? 'ABC' : 'abc',
                        _shift,
                        tooltip: 'Mayúsculas y minúsculas',
                      ),
                      _button(
                        'áñ',
                        () => setState(() => _layer = _Layer.accents),
                        tooltip: 'Acentos y signos',
                      ),
                      _button(
                        '123#',
                        () => setState(() => _layer = _Layer.symbols),
                        tooltip: 'Números y símbolos',
                      ),
                    ],
                    _button('Espacio', () => _insert(' '), flex: 3),
                    _button('⌫', _backspace, tooltip: 'Borrar'),
                  ],
                ),
                Row(
                  children: [
                    _button('◀', () => _cursor(-1), tooltip: 'Cursor a la izquierda'),
                    _button('▶', () => _cursor(1), tooltip: 'Cursor a la derecha'),
                    if (_multiline)
                      _button('↵', () => _insert('\n'), tooltip: 'Salto de línea'),
                    _button('Cancelar', () => _finish(false), flex: 2),
                    _button('Aceptar', () => _finish(true), flex: 2, primary: true),
                  ],
                ),
                const SizedBox(height: 8),
                _hints(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
