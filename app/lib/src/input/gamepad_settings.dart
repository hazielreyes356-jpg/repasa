import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'gamepad_input.dart';
import 'gamepad_reader_native.dart'
    if (dart.library.js_interop) 'gamepad_reader_web.dart';
import 'gamepad_sample.dart';
import 'pad_guide.dart';
import 'pad_scope.dart';

/// Ajustes → Control: estado del mando, probador de botones, estilo de los
/// iconos, sensibilidad, atajos L3/R3 y asignación de botones por perfil.
/// Todo se puede usar solo con el mando.
class GamepadSettingsScreen extends StatefulWidget {
  const GamepadSettingsScreen({super.key});
  @override
  State<GamepadSettingsScreen> createState() => _GamepadSettingsState();
}

class _GamepadSettingsState extends State<GamepadSettingsScreen> {
  final profiles = PadProfiles.instance;
  final prefs = PadPrefs.instance;
  late final GamepadInput input;
  PadFamily? editing;
  PadMode mode = PadMode.cards;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    input = GamepadInput(isActive: () => false, onPress: (_) {});
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> save(Future<void> Function() operation) async {
    setState(() => saving = true);
    try {
      await operation();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar el perfil. Vuelve a intentarlo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> choose(PadFamily family, PadAction action) async {
    final current = profiles.button(family, action);
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(action.label),
        children: [
          if (canReadGamepads)
            ListTile(
              autofocus: true,
              leading: const Icon(Icons.sports_esports_outlined),
              title: const Text('Pulsar un botón del mando'),
              subtitle: const Text('Pulsa en el mando el botón que quieres usar'),
              onTap: () async {
                final value = await showDialog<int>(
                  context: context,
                  builder: (_) => _CaptureDialog(action: action),
                );
                if (value != null && context.mounted) {
                  Navigator.pop(context, value);
                }
              },
            ),
          for (var i = 0; i < 20; i++)
            Builder(
              builder: (context) {
                final used = profiles.actionFor(family, action.mode, i);
                final conflict = used != null && used != action;
                return ListTile(
                  autofocus: !canReadGamepads && i == current,
                  leading: PadGlyph(family, i),
                  title: Text(used?.label ?? 'Disponible'),
                  subtitle: conflict
                      ? const Text('En uso · al elegirlo se intercambian')
                      : (i >= 16
                            ? const Text('Solo si el mando o el navegador lo expone')
                            : null),
                  selected: used == action,
                  onTap: () => Navigator.pop(context, i),
                );
              },
            ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    final other = profiles.actionFor(family, action.mode, selected);
    await save(() => profiles.swap(family, action, selected));
    if (mounted && other != null && other != action) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('«${action.label}» y «${other.label}» intercambiaron botón.'),
        ),
      );
    }
  }

  Future<void> confirmReset(PadFamily family) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Restaurar ${family.label}?'),
        content: const Text(
          'Los botones de este perfil vuelven a los predeterminados.',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await save(() => profiles.reset(family));
  }

  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );

  Widget slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(label),
      ),
      Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
        onChangeEnd: (_) => unawaited(prefs.persist()),
      ),
    ],
  );

  Widget shortcutRow(
    PadFamily family,
    int button,
    String label,
    PadShortcut value,
    ValueChanged<PadShortcut> onChanged,
  ) => Row(
    children: [
      PadGlyph(family, button),
      const SizedBox(width: 12),
      Expanded(
        child: DropdownButton<PadShortcut>(
          value: value,
          isExpanded: true,
          items: [
            for (final s in PadShortcut.values)
              DropdownMenuItem(value: s, child: Text('$label · ${s.label}')),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Control')),
    body: ListenableBuilder(
      listenable: Listenable.merge([
        profiles,
        prefs,
        input.family,
        PadStyleSettings.instance,
      ]),
      builder: (context, _) {
        final connected = input.family.value;
        final family = editing ?? connected ?? PadFamily.playStation;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            section('Mando', [
              Text(
                connected == null
                    ? 'Sin mando conectado'
                    : 'Mando conectado · ${connected.label}',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usar el mando en Repasa'),
                subtitle: const Text(
                  'Apagado, el mando no hace nada aquí. Para volver a '
                  'encenderlo usa el ratón, el teclado o la pantalla.',
                ),
                value: prefs.enabled,
                onChanged: (v) => prefs.update(enabled: v),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => PadGuide.toggle(context, family: connected),
                  icon: const Icon(Icons.help_outline),
                  label: const Text('Ver la guía del mando'),
                ),
              ),
            ]),
            section('Probar el mando', [const _PadTester()]),
            section('Estilo de los botones', [
              DropdownButton<PadStyle>(
                value: PadStyleSettings.instance.style,
                isExpanded: true,
                items: [
                  for (final style in PadStyle.values)
                    DropdownMenuItem(value: style, child: Text(style.label)),
                ],
                onChanged: (value) {
                  if (value != null) {
                    unawaited(PadStyleSettings.instance.set(value));
                  }
                },
              ),
              const Text(
                'Solo cambia el dibujo de los botones en pantalla; no cambia '
                'lo que hace cada uno.',
              ),
            ]),
            section('Sensibilidad', [
              slider(
                label:
                    'Zona muerta de las palancas · '
                    '${(prefs.deadzone * 100).round()} %',
                value: prefs.deadzone,
                min: 0.2,
                max: 0.7,
                divisions: 10,
                onChanged: (v) => prefs.update(deadzone: v, save: false),
              ),
              slider(
                label:
                    'Velocidad de desplazamiento (palanca derecha) · '
                    '${prefs.scrollSpeed.round()} px/s',
                value: prefs.scrollSpeed,
                min: 300,
                max: 2000,
                divisions: 17,
                onChanged: (v) => prefs.update(scrollSpeed: v, save: false),
              ),
              slider(
                label:
                    'Espera antes de repetir una dirección · '
                    '${prefs.repeatDelayMs} ms',
                value: prefs.repeatDelayMs.toDouble(),
                min: 200,
                max: 800,
                divisions: 12,
                onChanged: (v) =>
                    prefs.update(repeatDelayMs: v.round(), save: false),
              ),
              slider(
                label: 'Intervalo de repetición · ${prefs.repeatIntervalMs} ms',
                value: prefs.repeatIntervalMs.toDouble(),
                min: 60,
                max: 300,
                divisions: 12,
                onChanged: (v) =>
                    prefs.update(repeatIntervalMs: v.round(), save: false),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: prefs.isDefault ? null : prefs.resetSensitivity,
                  icon: const Icon(Icons.restore),
                  label: const Text('Valores predeterminados'),
                ),
              ),
            ]),
            section('Atajos de las palancas', [
              const Text(
                'Pulsar la palanca (L3 / R3) puede abrir algo de la aplicación. '
                'No actúan dentro de las sesiones de estudio.',
              ),
              shortcutRow(family, 10, 'L3', prefs.l3, (s) => prefs.update(l3: s)),
              shortcutRow(family, 11, 'R3', prefs.r3, (s) => prefs.update(r3: s)),
            ]),
            section('Botones de estudio', [
              DropdownButton<PadFamily>(
                value: family,
                isExpanded: true,
                items: [
                  for (final f in PadFamily.values)
                    DropdownMenuItem(
                      value: f,
                      child: Text('Perfil · ${f.label}'),
                    ),
                ],
                onChanged: saving
                    ? null
                    : (value) => setState(() => editing = value),
              ),
              DropdownButton<PadMode>(
                value: mode,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: PadMode.cards,
                    child: Text('Flashcards y supervivencia'),
                  ),
                  DropdownMenuItem(
                    value: PadMode.exam,
                    child: Text('Simulador de exámenes'),
                  ),
                ],
                onChanged: saving
                    ? null
                    : (value) => setState(() => mode = value!),
              ),
              for (final action in PadAction.values.where((a) => a.mode == mode))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(action.label),
                  enabled: !saving,
                  subtitle: action == PadAction.undo || action == PadAction.pause
                      ? const Text('Solo flashcards')
                      : null,
                  trailing: PadGlyph(family, profiles.button(family, action)),
                  onTap: () => choose(family, action),
                ),
              const SizedBox(height: 8),
              const Text(
                'Create, panel táctil, PS y Silenciar solo se pueden asignar '
                'si tu mando, el navegador o el sistema los expone.',
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: saving ? null : () => confirmReset(family),
                icon: const Icon(Icons.restore),
                label: Text('Restaurar predeterminados de ${family.label}'),
              ),
            ]),
          ],
        );
      },
    ),
  );
}

/// Muestra en vivo qué botones se pulsan y cuánto se mueven las palancas.
class _PadTester extends StatefulWidget {
  const _PadTester();
  @override
  State<_PadTester> createState() => _PadTesterState();
}

class _PadTesterState extends State<_PadTester> {
  Timer? _timer;
  PadReading? _reading;
  String _signature = '';

  @override
  void initState() {
    super.initState();
    if (canReadGamepads) {
      _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _poll());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _poll() {
    final reading = PadPrefs.instance.enabled ? readGamepadFull() : null;
    final pressed = reading == null ? <int>[] : (reading.pressed.toList()..sort());
    final signature = reading == null
        ? ''
        : '${reading.id}|$pressed|${reading.leftX.toStringAsFixed(1)}|'
              '${reading.leftY.toStringAsFixed(1)}|'
              '${reading.rightX.toStringAsFixed(1)}|'
              '${reading.rightY.toStringAsFixed(1)}|'
              '${reading.leftTrigger.toStringAsFixed(1)}|'
              '${reading.rightTrigger.toStringAsFixed(1)}';
    if (!mounted || signature == _signature) return;
    setState(() {
      _signature = signature;
      _reading = reading;
    });
  }

  String _fmt(double v) => v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final reading = _reading;
    if (reading == null) {
      return Text(
        PadPrefs.instance.enabled
            ? 'Conecta un mando y pulsa cualquier botón. En el navegador, la '
                  'página debe tener el foco.'
            : 'El mando está apagado en Repasa.',
      );
    }
    final pressed = reading.pressed.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Mando: ${reading.family.label}'),
        const SizedBox(height: 8),
        if (pressed.isEmpty)
          const Text('Ningún botón pulsado.')
        else
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final i in pressed)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PadGlyph(reading.family, i),
                    const SizedBox(width: 4),
                    Text('n.º $i'),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 8),
        Text('Palanca izquierda · X ${_fmt(reading.leftX)}  Y ${_fmt(reading.leftY)}'),
        Text('Palanca derecha · X ${_fmt(reading.rightX)}  Y ${_fmt(reading.rightY)}'),
        Text(
          'Gatillos · izquierdo ${(reading.leftTrigger * 100).round()} %  '
          'derecho ${(reading.rightTrigger * 100).round()} %',
        ),
      ],
    );
  }
}

/// Espera a que se pulse un botón del mando para asignarlo. Mientras está
/// abierto, la navegación global del mando se aparta (no cierra ni activa).
class _CaptureDialog extends StatefulWidget {
  const _CaptureDialog({required this.action});
  final PadAction action;
  @override
  State<_CaptureDialog> createState() => _CaptureDialogState();
}

class _CaptureDialogState extends State<_CaptureDialog> {
  late final PadClaim _claim = PadClaim(owns: () => true);
  Timer? _timer;
  bool _armed = false;
  String? _device;
  int _ticks = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    PadScope.instance.addClaim(_claim);
    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    PadScope.instance.removeClaim(_claim);
    super.dispose();
  }

  void _finish([int? button]) {
    if (_done) return;
    _done = true;
    _timer?.cancel();
    Navigator.of(context).pop(button);
  }

  void _poll() {
    if (_done) return;
    _ticks++;
    if (_ticks > 375) {
      _finish();
      return;
    }
    final pad = readGamepadFull();
    if (pad == null) {
      _armed = false;
      _device = null;
      return;
    }
    if (_device != pad.id) {
      _device = pad.id;
      _armed = false;
    }
    if (pad.pressed.isEmpty) {
      _armed = true;
      return;
    }
    final single = pad.pressed.length == 1 ? pad.pressed.single : null;
    if (_armed && single != null && single < 20) {
      _finish(single);
      return;
    }
    _armed = false;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Pulsa un botón para «${widget.action.label}»'),
    content: const Text(
      'Pulsa ahora, una sola vez, el botón del mando que quieres usar. '
      'Se cancela solo a los 15 segundos.',
    ),
    actions: [
      TextButton(
        autofocus: true,
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
    ],
  );
}
