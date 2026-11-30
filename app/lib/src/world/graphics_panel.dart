import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'world_providers.dart';

/// Perfil gráfico, momento del día y clima de ESTE dispositivo.
class GraphicsSettingsPanel extends ConsumerWidget {
  const GraphicsSettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = DistrictColors.of(context);
    final s = ref.watch(graphicsSettingsProvider).value ?? const GraphicsSettings();
    final reason = ref.watch(atmosphereProvider).value?.reason;
    Future<void> save(GraphicsSettings next) => ref.read(databaseProvider).atmosphere.saveGraphics(next);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in GraphicsProfile.values)
          ChoiceChip(
            label: Text(p.label),
            selected: s.profile == p,
            onSelected: (_) => save(s.copyWith(profile: p)),
          ),
      ]),
      const SizedBox(height: 6),
      Text(s.profile.description, style: TextStyle(fontSize: 12.5, color: c.muted)),
      const SizedBox(height: 12),
      LabeledDropdown<TimeOfDayMode>(
        label: 'Momento del día en las escenas',
        value: s.timeOfDay,
        items: [for (final m in TimeOfDayMode.values) DropdownMenuItem(value: m, child: Text(m.label))],
        onChanged: (m) {
          if (m != null) save(s.copyWith(timeOfDay: m));
        },
      ),
      const SizedBox(height: 10),
      LabeledDropdown<WeatherMode>(
        label: 'Clima en las escenas',
        value: s.weather,
        items: [for (final m in WeatherMode.values) DropdownMenuItem(value: m, child: Text(m.label))],
        onChanged: (m) {
          if (m != null) save(s.copyWith(weather: m));
        },
      ),
      const SizedBox(height: 6),
      Text(
        s.weather == WeatherMode.study
            ? '«Según tu estudio» usa tus repasos pendientes, no el clima real (no se pide tu ubicación).'
                '${reason == null ? '' : ' Ahora: $reason'}'
            : 'El clima no cambia nada del estudio: solo cómo se ven las escenas.',
        style: TextStyle(fontSize: 12.5, color: c.muted),
      ),
    ]);
  }
}
