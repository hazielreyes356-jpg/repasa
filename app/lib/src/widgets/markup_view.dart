import 'package:flutter_math_fork/flutter_math.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import 'media_image.dart';

/// Cómo mostrar las omisiones de una tarjeta cloze.
class ClozeRender {
  const ClozeRender({required this.active, required this.revealed});

  /// Número de cloze que se pregunta en esta tarjeta.
  final int active;

  /// `false` en el frente (se oculta), `true` en el reverso (se resalta).
  final bool revealed;
}

/// Dibuja texto en el formato de marcado de Repasa con widgets nativos.
/// No interpreta HTML ni carga recursos remotos.
class MarkupView extends StatelessWidget {
  const MarkupView(
    this.source, {
    super.key,
    this.cloze,
    this.style,
    this.textAlign = TextAlign.start,
  });

  final String source;
  final ClozeRender? cloze;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final blocks = Markup.parse(source);
    final center = textAlign == TextAlign.center;
    return Column(
      crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final b in blocks) _block(context, b, base, null),
      ],
    );
  }

  static TextAlign _textAlignOf(MarkupAlign a) => switch (a) {
        MarkupAlign.izquierda => TextAlign.left,
        MarkupAlign.centro => TextAlign.center,
        MarkupAlign.derecha => TextAlign.right,
        MarkupAlign.justificado => TextAlign.justify,
      };

  static Alignment _alignmentOf(MarkupAlign a) => switch (a) {
        MarkupAlign.centro => Alignment.topCenter,
        MarkupAlign.derecha => Alignment.topRight,
        MarkupAlign.izquierda || MarkupAlign.justificado => Alignment.topLeft,
      };

  /// Texto de un párrafo o título. Con alineación propia ocupa todo el
  /// ancho disponible (si lo hay) y se coloca según el bloque `::: …`.
  Widget _text(List<InlineSpan> spans, MarkupAlign? align) {
    if (align == null) {
      return Text.rich(TextSpan(children: spans), textAlign: textAlign);
    }
    return Align(
      alignment: _alignmentOf(align),
      heightFactor: 1,
      child: Text.rich(TextSpan(children: spans), textAlign: _textAlignOf(align)),
    );
  }

  Widget _block(BuildContext context, MarkupBlock block, TextStyle base, MarkupAlign? align) {
    switch (block) {
      case ParagraphBlock(:final inlines):
        return _text(_spans(context, inlines, base), align);
      case HeadingBlock(:final level, :final inlines):
        final size = (base.fontSize ?? 14) * (level == 1 ? 1.4 : 1.18);
        final style = base.copyWith(
          fontSize: size,
          fontWeight: level == 1 ? FontWeight.w800 : FontWeight.w700,
          height: 1.25,
        );
        return Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: _text(_spans(context, inlines, style), align),
        );
      case RuleBlock():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Container(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
        );
      case CalloutBlock(:final kind, :final children):
        final scheme = Theme.of(context).colorScheme;
        final (accent, icon) = calloutStyle(kind, scheme);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: kind == CalloutKind.nota
                    ? scheme.surfaceContainerHighest.withValues(alpha: 0.6)
                    : accent.withValues(alpha: 0.12),
                border: Border(left: BorderSide(color: accent, width: 4)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Align(
                  alignment: Alignment.topLeft,
                  heightFactor: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Wrap(
                            spacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Icon(icon, size: 18, color: accent),
                              Text(kind.label, style: base.copyWith(fontWeight: FontWeight.w700, color: accent)),
                            ],
                          ),
                        ),
                      for (final b in children) _block(context, b, base, align ?? MarkupAlign.izquierda),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      case AlignBlock(align: final blockAlign, :final children):
        return Column(
          crossAxisAlignment:
              textAlign == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final b in children) _block(context, b, base, blockAlign),
          ],
        );
      case ListItemBlock(:final ordered, :final number, :final level, :final inlines):
        // Dentro de un bloque ::: la lista también se alinea. A la izquierda
        // o justificada ocupa todo el ancho (las viñetas quedan en columna);
        // centrada o a la derecha se coloca según el bloque.
        final fill = align == null
            ? textAlign != TextAlign.center
            : align == MarkupAlign.izquierda || align == MarkupAlign.justificado;
        final item = Padding(
          padding: EdgeInsetsDirectional.only(start: 8.0 + level * 18.0, top: 2, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
            children: [
              SizedBox(
                width: ordered ? 28 : 18,
                child: Text(ordered ? '$number.' : (level == 0 ? '•' : '◦'), style: base),
              ),
              Flexible(
                child: Text.rich(
                  TextSpan(children: _spans(context, inlines, base)),
                  textAlign: switch (align) {
                    MarkupAlign.justificado => TextAlign.justify,
                    MarkupAlign.derecha => TextAlign.right,
                    _ => TextAlign.start,
                  },
                ),
              ),
            ],
          ),
        );
        return align == null ? item : Align(alignment: _alignmentOf(align), heightFactor: 1, child: item);
      case TableBlock(:final rows, :final hasHeader):
        if (rows.isEmpty) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        final cols = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
        final table = Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(8)),
              children: [
                for (var i = 0; i < rows.length; i++)
                  TableRow(
                    decoration: hasHeader && i == 0
                        ? BoxDecoration(color: scheme.secondaryContainer.withValues(alpha: 0.6))
                        : null,
                    children: [
                      for (var c = 0; c < cols; c++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: Text.rich(TextSpan(
                              children: c < rows[i].length
                                  ? _spans(
                                      context,
                                      rows[i][c],
                                      hasHeader && i == 0
                                          ? base.copyWith(fontWeight: FontWeight.w700)
                                          : base,
                                    )
                                  : const [],
                            )),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
        return align == null ? table : Align(alignment: _alignmentOf(align), heightFactor: 1, child: table);
      case SpacerBlock():
        return const SizedBox(height: 10);
    }
  }

  List<InlineSpan> _spans(BuildContext context, List<InlineNode> nodes, TextStyle base) {
    final scheme = Theme.of(context).colorScheme;
    final out = <InlineSpan>[];
    for (final n in nodes) {
      switch (n) {
        case TextRun(:final text, style: final st):
          out.add(_textSpan(text, st, base, scheme));
        case MathNode(:final tex, :final display):
          out.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 2, vertical: display ? 6 : 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Math.tex(
                  tex,
                  mathStyle: display ? MathStyle.display : MathStyle.text,
                  textStyle: base,
                  onErrorFallback: (e) => Text(
                    tex,
                    style: base.copyWith(fontFamily: 'monospace', color: scheme.error),
                  ),
                ),
              ),
            ),
          ));
        case ImageNode(:final mediaId, :final alt, :final caption):
          out.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: MediaImage(mediaId: mediaId, alt: alt, caption: caption),
          ));
        case ClozeNode(:final number, :final children, :final hint):
          final c = cloze;
          final isActive = c != null && c.active == number;
          if (isActive && !c.revealed) {
            out.add(TextSpan(
              text: '[${hint ?? '…'}]',
              style: base.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
                backgroundColor: scheme.primaryContainer.withValues(alpha: 0.5),
              ),
              semanticsLabel: hint == null ? 'espacio en blanco' : 'espacio en blanco, pista: $hint',
            ));
          } else if (isActive) {
            out.addAll(_spans(
              context,
              children,
              base.copyWith(color: scheme.primary, fontWeight: FontWeight.w700),
            ));
          } else {
            out.addAll(_spans(context, children, base));
          }
      }
    }
    return out;
  }

  InlineSpan _textSpan(String text, InlineStyle st, TextStyle base, ColorScheme scheme) {
    var style = base;
    final color = st.color;
    if (st.bold) style = style.copyWith(fontWeight: FontWeight.w700);
    if (st.italic) style = style.copyWith(fontStyle: FontStyle.italic);
    if (st.underline) style = style.copyWith(decoration: TextDecoration.underline);
    if (st.highlight) {
      style = style.copyWith(backgroundColor: scheme.tertiaryContainer);
    }
    if (color != null) {
      final r = resolveMarkupColor(color, scheme);
      style = style.copyWith(color: r.color, backgroundColor: r.background ?? style.backgroundColor);
    }
    if (st.superscript || st.subscript) {
      final size = (style.fontSize ?? 16) * 0.72;
      return WidgetSpan(
        alignment: st.superscript ? PlaceholderAlignment.top : PlaceholderAlignment.bottom,
        child: Transform.translate(
          offset: Offset(0, st.superscript ? -size * 0.25 : size * 0.2),
          child: Text(text, style: style.copyWith(fontSize: size)),
        ),
      );
    }
    return TextSpan(text: text, style: style);
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

/// Tono de un color de la paleta para el tema actual: el que mejor se lee
/// sobre el fondo. Negro y blanco no cambian; si no se leen, llevan un fondo
/// de contraste.
({Color color, Color? background}) resolveMarkupColor(MarkupColor c, ColorScheme scheme) {
  final surface = scheme.surface;
  final light = Color(c.onLight);
  final dark = Color(c.onDark);
  if (c.isNeutral) {
    if (_contrast(light, surface) >= 3) return (color: light, background: null);
    return (
      color: light,
      background: c == MarkupColor.negro ? const Color(0xFFEDEDED) : const Color(0xFF2B2B2B),
    );
  }
  return (color: _contrast(light, surface) >= _contrast(dark, surface) ? light : dark, background: null);
}

/// Color de acento e icono de cada tipo de recuadro (la nota simple no
/// lleva icono).
(Color, IconData?) calloutStyle(CalloutKind kind, ColorScheme scheme) {
  final dark = scheme.surface.computeLuminance() < 0.35;
  return switch (kind) {
    CalloutKind.nota => (scheme.outline, null),
    CalloutKind.perla => (dark ? const Color(0xFFE6C45C) : const Color(0xFF9A7209), Icons.auto_awesome_rounded),
    CalloutKind.ojo => (dark ? const Color(0xFFEF9A9A) : const Color(0xFFC62828), Icons.warning_amber_rounded),
    CalloutKind.mnemo => (dark ? const Color(0xFFCE93D8) : const Color(0xFF7B1FA2), Icons.psychology_alt_outlined),
  };
}
