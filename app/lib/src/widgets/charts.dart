import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Gráfico de barras sencillo y accesible (sin dependencias).
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 160,
    this.color,
    this.semanticLabel,
    this.labelEvery = 1,
  });

  final List<num> values;
  final List<String> labels;
  final double height;
  final Color? color;
  final String? semanticLabel;

  /// Mostrar una etiqueta del eje X cada N barras.
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxV = values.isEmpty ? 0 : values.map((v) => v.toDouble()).reduce(math.max);
    final summary = semanticLabel ??
        'Gráfico de ${values.length} barras, máximo ${maxV.round()}';
    return Semantics(
      label: summary,
      child: SizedBox(
        height: height + 22,
        child: LayoutBuilder(builder: (context, c) {
          final n = values.length;
          if (n == 0) return const SizedBox.shrink();
          final slot = c.maxWidth / n;
          final barW = math.max(2.0, slot * 0.7);
          return Column(children: [
            SizedBox(
              height: height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < n; i++)
                    SizedBox(
                      width: slot,
                      child: Tooltip(
                        message: '${labels[i]}: ${values[i]}',
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: barW,
                            height: maxV == 0 ? 0 : (values[i] / maxV) * height,
                            decoration: BoxDecoration(
                              color: color ?? scheme.primary,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: Row(children: [
                for (var i = 0; i < n; i++)
                  SizedBox(
                    width: slot,
                    child: i % labelEvery == 0
                        ? Text(labels[i],
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.visible,
                            softWrap: false,
                            style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant))
                        : null,
                  ),
              ]),
            ),
          ]);
        }),
      ),
    );
  }
}

/// Calendario de actividad (estilo "mapa de calor") de las últimas semanas.
class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({
    super.key,
    required this.countsByDay,
    required this.lastDay,
    this.weeks = 26,
  });

  /// Repasos por día (fecha civil UTC → cantidad).
  final Map<DateTime, int> countsByDay;
  final DateTime lastDay;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxV = countsByDay.values.fold<int>(0, math.max);
    final end = DateTime.utc(lastDay.year, lastDay.month, lastDay.day);
    // Lunes de la primera columna: lunes de la semana de [end] menos [weeks].
    final start = end.subtract(Duration(days: weeks * 7 + (end.weekday - 1)));
    final total = countsByDay.values.fold<int>(0, (a, b) => a + b);
    return Semantics(
      label: 'Calendario de actividad: $total repasos en las últimas $weeks semanas',
      child: LayoutBuilder(builder: (context, c) {
        final cols = weeks + 1;
        final cell = math.min(16.0, (c.maxWidth - 24) / cols - 3);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(children: [
              for (final d in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
                SizedBox(
                  height: cell + 3,
                  width: 20,
                  child: Text(d, style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant)),
                ),
            ]),
            for (var w = 0; w < cols; w++)
              Column(children: [
                for (var d = 0; d < 7; d++)
                  Builder(builder: (context) {
                    final day = start.add(Duration(days: w * 7 + d));
                    if (day.isAfter(end)) return SizedBox(width: cell + 3, height: cell + 3);
                    final v = countsByDay[day] ?? 0;
                    final t = maxV == 0 ? 0.0 : v / maxV;
                    return Tooltip(
                      message: '${day.day}/${day.month}/${day.year}: $v repasos',
                      child: Container(
                        width: cell,
                        height: cell,
                        margin: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          color: v == 0
                              ? scheme.surfaceContainerHighest
                              : Color.lerp(scheme.primaryContainer, scheme.primary, 0.25 + 0.75 * t),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }),
              ]),
          ],
        );
      }),
    );
  }
}

/// Barra horizontal apilada (p. ej. distribución de calificaciones).
class StackedBar extends StatelessWidget {
  const StackedBar({super.key, required this.parts});

  final List<(String label, int value, Color color)> parts;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold<int>(0, (a, p) => a + p.$2);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 14,
          child: total == 0
              ? Container(color: Theme.of(context).colorScheme.surfaceContainerHighest)
              : Row(children: [
                  for (final p in parts)
                    if (p.$2 > 0) Expanded(flex: p.$2, child: Container(color: p.$3)),
                ]),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 4, children: [
        for (final p in parts)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$3, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Flexible(
              child: Text('${p.$1}: ${p.$2}'
                  '${total == 0 ? '' : ' (${(p.$2 * 100 / total).round()} %)'}'),
            ),
          ]),
      ]),
    ]);
  }
}

/// Barras por pares (OBSERVADO frente a ESTIMADO) en escala de 0 a 100 %.
/// Al tocar un grupo se muestra su detalle debajo. Un valor null (sin datos
/// suficientes) no dibuja barra.
class ComparisonBarChart extends StatefulWidget {
  const ComparisonBarChart({
    super.key,
    required this.labels,
    required this.observed,
    required this.estimated,
    required this.details,
    this.observedLabel = 'Observada',
    this.estimatedLabel = 'Esperada por FSRS',
    this.height = 150,
    this.semanticLabel,
  });

  final List<String> labels;
  final List<double?> observed;
  final List<double?> estimated;

  /// Texto que se muestra al elegir cada grupo.
  final List<String> details;
  final String observedLabel;
  final String estimatedLabel;
  final double height;
  final String? semanticLabel;

  @override
  State<ComparisonBarChart> createState() => _ComparisonBarChartState();
}

class _ComparisonBarChartState extends State<ComparisonBarChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final obsColor = scheme.primary;
    final estColor = scheme.tertiary;
    final n = widget.labels.length;
    final selected = _selected;
    Widget bar(double? v, Color color, bool dim) => Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: v == null
                ? Container(width: double.infinity, height: 2, color: scheme.outlineVariant)
                : Container(
                    width: double.infinity,
                    height: math.max(2, widget.height * v.clamp(0.0, 1.0)),
                    decoration: BoxDecoration(
                      color: dim ? color.withValues(alpha: 0.35) : color,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    ),
                  ),
          ),
        );
    return Semantics(
      label: widget.semanticLabel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 16, runSpacing: 4, children: [
          for (final (label, color) in [(widget.observedLabel, obsColor), (widget.estimatedLabel, estColor)])
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, color: color),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: const TextStyle(fontSize: 12.5))),
            ]),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: InkWell(
                  key: ValueKey('comparison-group-$i'),
                  onTap: () => setState(() => _selected = _selected == i ? null : i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      bar(widget.observed[i], obsColor, selected != null && selected != i),
                      const SizedBox(width: 2),
                      bar(widget.estimated[i], estColor, selected != null && selected != i),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        Row(children: [
          for (var i = 0; i < n; i++)
            Expanded(
              child: Text(
                widget.labels[i],
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected == i ? FontWeight.w700 : FontWeight.w400,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Text(
          selected == null ? 'Toca un grupo para ver sus cifras.' : widget.details[selected],
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
      ]),
    );
  }
}
