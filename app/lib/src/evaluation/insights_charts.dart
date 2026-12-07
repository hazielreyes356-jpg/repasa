import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/district_theme.dart';

/// Fila con barra de porcentaje (escala fija de 0 a 100) y SIEMPRE el número
/// de preguntas. Con muestra insuficiente no se da el porcentaje como dato:
/// solo los conteos.
class PercentBarRow extends StatelessWidget {
  const PercentBarRow({
    super.key,
    required this.label,
    required this.correct,
    required this.total,
    required this.sufficient,
    this.color,
    this.onTap,
  });

  /// Construye la fila de un desglose.
  factory PercentBarRow.of(RateRow row, {Key? key, Color? color}) => PercentBarRow(
        key: key,
        label: row.label,
        correct: row.correct,
        total: row.total,
        sufficient: row.sufficient,
        color: color,
      );

  final String label;
  final int correct;
  final int total;
  final bool sufficient;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final percent = total == 0 ? 0.0 : correct * 100 / total;
    final counts = '$correct de $total';
    final value = sufficient ? '${formatPercent(percent)} · $counts' : 'muestra insuficiente · $counts';
    final tone = color ?? c.accent;
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Los dos textos se ajustan de línea: en un teléfono angosto (o con
        // letra grande) «muestra insuficiente · 12 de 345» no cabe junto a
        // una etiqueta larga.
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(width: 10),
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: sufficient ? c.text : c.muted, fontSize: 12.5),
            ),
          ),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: sufficient ? percent / 100 : 0,
            minHeight: 8,
            color: tone,
            backgroundColor: c.panelBorder.withValues(alpha: 0.45),
          ),
        ),
      ]),
    );
    return Semantics(
      label: '$label: ${sufficient ? '${formatPercent(percent)} de aciertos' : 'muestra insuficiente'}, '
          '$correct de $total ${total == 1 ? 'pregunta' : 'preguntas'}',
      excludeSemantics: true,
      button: onTap != null,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Barra horizontal proporcional al máximo (p. ej. veces fallada).
class CountBarRow extends StatelessWidget {
  const CountBarRow({
    super.key,
    required this.label,
    required this.count,
    required this.max,
    required this.unit,
    this.onTap,
  });

  final String label;
  final int count;
  final int max;
  final String unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 10),
          Flexible(
            child: Text('$count $unit', textAlign: TextAlign.end, style: TextStyle(color: c.muted, fontSize: 12.5)),
          ),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: max <= 0 ? 0 : count / max,
            minHeight: 8,
            color: c.crimson,
            backgroundColor: c.panelBorder.withValues(alpha: 0.45),
          ),
        ),
      ]),
    );
    return Semantics(
      label: '$label: $count $unit',
      excludeSemantics: true,
      button: onTap != null,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Evolución de la nota examen a examen (escala fija de 0 a 100 %). Dibujada
/// con CustomPaint: funciona igual en web, iOS, Android y Windows.
class ScoreTrendChart extends StatelessWidget {
  const ScoreTrendChart({super.key, required this.scores, this.height = 170});

  /// Notas en orden cronológico (0–100).
  final List<double> scores;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = DistrictColors.of(context);
    final summary = scores.isEmpty
        ? 'Sin exámenes terminados'
        : 'Evolución de ${scores.length} ${scores.length == 1 ? 'examen' : 'exámenes'}: '
            'primero ${formatPercent(scores.first)}, último ${formatPercent(scores.last)}, '
            'mejor ${formatPercent(scores.reduce(math.max))}';
    return Semantics(
      label: summary,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _TrendPainter(
            scores: scores,
            line: c.accent,
            grid: c.panelBorder,
            label: c.muted,
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.scores, required this.line, required this.grid, required this.label});

  final List<double> scores;
  final Color line;
  final Color grid;
  final Color label;

  static const _left = 40.0;
  static const _top = 8.0;
  static const _bottom = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - _top - _bottom;
    final w = size.width - _left - 8;
    if (w <= 0 || h <= 0) return;
    double y(double v) => _top + h * (1 - v.clamp(0, 100) / 100);
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final v in const [0.0, 50.0, 100.0]) {
      canvas.drawLine(Offset(_left, y(v)), Offset(_left + w, y(v)), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '${v.round()} %', style: TextStyle(color: label, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(_left - tp.width - 6, y(v) - tp.height / 2));
    }
    if (scores.isEmpty) return;
    double x(int i) => scores.length == 1 ? _left + w / 2 : _left + w * i / (scores.length - 1);
    final path = Path()..moveTo(x(0), y(scores[0]));
    for (var i = 1; i < scores.length; i++) {
      path.lineTo(x(i), y(scores[i]));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = line;
    final radius = scores.length > 40 ? 2.0 : 3.5;
    for (var i = 0; i < scores.length; i++) {
      canvas.drawCircle(Offset(x(i), y(scores[i])), radius, dot);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.line != line || old.grid != grid || old.label != label || !_same(old.scores, scores);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
