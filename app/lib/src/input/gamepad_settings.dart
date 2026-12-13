import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'gamepad_input.dart';

class GamepadSettingsScreen extends StatefulWidget {
  const GamepadSettingsScreen({super.key});
  @override
  State<GamepadSettingsScreen> createState() => _GamepadSettingsState();
}

class _GamepadSettingsState extends State<GamepadSettingsScreen> {
  final profiles = PadProfiles.instance;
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
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(action.label),
        children: [
          for (var i = 0; i < 16; i++)
            Builder(
              builder: (context) {
                final used = profiles.actionFor(family, action.mode, i);
                final conflict = used != null && used != action;
                return ListTile(
                  leading: PadGlyph(family, i),
                  title: Text(used?.label ?? 'Disponible'),
                  selected: used == action,
                  enabled: !conflict,
                  onTap: conflict ? null : () => Navigator.pop(context, i),
                );
              },
            ),
        ],
      ),
    );
    if (selected != null && mounted) {
      await save(() => profiles.assign(family, action, selected));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Control')),
    body: ListenableBuilder(
      listenable: Listenable.merge([
        profiles,
        input.family,
        PadStyleSettings.instance,
      ]),
      builder: (context, _) {
        final connected = input.family.value;
        final family = editing ?? connected ?? PadFamily.playStation;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              connected == null
                  ? 'Sin mando conectado'
                  : 'Mando conectado · ${connected.label}',
            ),
            const SizedBox(height: 12),
            Text(
              'Estilo de los botones',
              style: Theme.of(context).textTheme.titleSmall,
            ),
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
              'Solo cambia el dibujo de los botones en pantalla; no cambia lo '
              'que hace cada uno.',
            ),
            const SizedBox(height: 12),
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
                title: Text(action.label),
                enabled: !saving,
                subtitle: action == PadAction.undo || action == PadAction.pause
                    ? const Text('Solo flashcards')
                    : null,
                trailing: PadGlyph(family, profiles.button(family, action)),
                onTap: () => choose(family, action),
              ),
            OutlinedButton.icon(
              onPressed: saving
                  ? null
                  : () => save(() => profiles.reset(family)),
              icon: const Icon(Icons.restore),
              label: Text('Restaurar predeterminados de ${family.label}'),
            ),
          ],
        );
      },
    ),
  );
}
