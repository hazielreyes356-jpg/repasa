import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PadFamily {
  playStation('PlayStation'),
  xbox('Xbox'),
  nintendo('Nintendo Switch'),
  generic('Genérico');

  const PadFamily(this.label);
  final String label;
}

PadFamily detectPadFamily(String id) {
  final name = id.toLowerCase();
  if (RegExp(r'playstation|dualshock|dualsense|054c').hasMatch(name)) {
    return PadFamily.playStation;
  }
  if (RegExp(r'nintendo|switch pro|^pro controller$|joy-con|057e')
      .hasMatch(name)) {
    return PadFamily.nintendo;
  }
  if (RegExp(r'xbox|xinput|045e').hasMatch(name)) {
    return PadFamily.xbox;
  }
  return PadFamily.generic;
}

enum PadMode { cards, exam }

enum PadAction {
  reveal('Mostrar', 0),
  again('Muy difícil', 1),
  hard('Difícil', 5),
  medium('Medio', 2),
  good('Bien', 3),
  undo('Deshacer', 4),
  pause('Pausa', 9),
  optionUp('Opción anterior', 12, PadMode.exam),
  optionDown('Opción siguiente', 13, PadMode.exam),
  confirm('Confirmar opción', 0, PadMode.exam),
  previous('Pregunta anterior', 4, PadMode.exam),
  next('Pregunta siguiente', 5, PadMode.exam),
  flag('Marcar', 3, PadMode.exam),
  clear('Limpiar respuesta', 2, PadMode.exam),
  previousAlt('Pregunta anterior (alternativo)', 14, PadMode.exam),
  nextAlt('Pregunta siguiente (alternativo)', 15, PadMode.exam);

  const PadAction(this.label, this.defaultButton, [this.mode = PadMode.cards]);
  final String label;
  final int defaultButton;
  final PadMode mode;
}

String padButtonLabel(PadFamily family, int button) {
  const labels = {
    PadFamily.playStation: [
      '✕',
      '○',
      '□',
      '△',
      'L1',
      'R1',
      'L2',
      'R2',
      'Share/Create',
      'Options',
      'L3',
      'R3',
    ],
    PadFamily.xbox: [
      'A',
      'B',
      'X',
      'Y',
      'LB',
      'RB',
      'LT',
      'RT',
      'View',
      'Menu',
      'LS',
      'RS',
    ],
    PadFamily.nintendo: [
      'B',
      'A',
      'Y',
      'X',
      'L',
      'R',
      'ZL',
      'ZR',
      '−',
      '+',
      'LS',
      'RS',
    ],
    PadFamily.generic: [
      'Sur',
      'Este',
      'Oeste',
      'Norte',
      'L1',
      'R1',
      'L2',
      'R2',
      'Select',
      'Start',
      'LS',
      'RS',
    ],
  };
  if (button >= 16) {
    const extra = ['Inicio', 'Extra', 'Silenciar', 'Emparejar'];
    return button - 16 < extra.length ? extra[button - 16] : '?';
  }
  return button >= 12
      ? const ['↑', '↓', '←', '→'][button - 12]
      : labels[family]![button];
}

class PadProfiles extends ChangeNotifier {
  static final instance = PadProfiles();
  final _profiles = <PadFamily, Map<PadAction, int>>{};
  bool _saving = false;

  String _key(PadFamily family) => 'repasa.controls.v1.${family.name}';
  int button(PadFamily family, PadAction action) =>
      _profiles[family]?[action] ?? action.defaultButton;

  PadAction? actionFor(PadFamily family, PadMode mode, int physical) {
    for (final action in PadAction.values) {
      if (action.mode == mode && button(family, action) == physical) {
        return action;
      }
    }
    return null;
  }

  Future<void> load() async {
    for (final family in PadFamily.values) {
      try {
        final raw = await SharedPreferencesAsync().getString(_key(family));
        if (raw == null) {
          _profiles.remove(family);
          continue;
        }
        final values = jsonDecode(raw) as Map<String, dynamic>;
        final mapping = <PadAction, int>{};
        for (final action in PadAction.values) {
          final value = values[action.name] ?? action.defaultButton;
          if (value is! int ||
              value < 0 ||
              value > 19 ||
              mapping.entries.any(
                (e) => e.key.mode == action.mode && e.value == value,
              )) {
            throw const FormatException('Perfil inválido');
          }
          mapping[action] = value;
        }
        _profiles[family] = mapping;
      } on Object {
        _profiles.remove(family);
      }
    }
    notifyListeners();
  }

  Future<void> assign(PadFamily family, PadAction action, int physical) {
    RangeError.checkValueInInterval(physical, 0, 19);
    final used = actionFor(family, action.mode, physical);
    if (used != null && used != action) {
      throw StateError('El botón ya se usa para ${used.label}.');
    }
    return _save(family, {...?_profiles[family], action: physical});
  }

  /// Asigna [physical] a [action]; si otra acción del mismo modo lo usaba,
  /// esa recibe el botón que [action] tenía (intercambio).
  Future<void> swap(PadFamily family, PadAction action, int physical) {
    RangeError.checkValueInInterval(physical, 0, 19);
    final other = actionFor(family, action.mode, physical);
    final previous = button(family, action);
    final next = {...?_profiles[family], action: physical};
    if (other != null && other != action) next[other] = previous;
    return _save(family, next);
  }

  Future<void> reset(PadFamily family) => _save(family, {});
  Future<void> _save(PadFamily family, Map<PadAction, int> next) async {
    if (_saving) throw StateError('Ya se está guardando el perfil.');
    _saving = true;
    try {
      final prefs = SharedPreferencesAsync();
      if (next.isEmpty) {
        await prefs.remove(_key(family));
      } else {
        await prefs.setString(
          _key(family),
          jsonEncode({
            for (final entry in next.entries) entry.key.name: entry.value,
          }),
        );
      }
      _profiles[family] = next;
      notifyListeners();
    } finally {
      _saving = false;
    }
  }
}
