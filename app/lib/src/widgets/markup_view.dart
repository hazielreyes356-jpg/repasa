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
        for (final b in blocks) _block(context, b, base),
      ],
    );
  }

  Widget _block(BuildContext context, MarkupBlock block, TextStyle base) {
    switch (block) {
      case ParagraphBlock(:final inlines):
        return Text.rich(
          TextSpan(children: _spans(context, inlines, base)),
          textAlign: textAlign,
        );
      case ListItemBlock(:final ordered, :final number, :final level, :final inlines):
        return Padding(
          padding: EdgeInsetsDirectional.only(start: 8.0 + level * 18.0, top: 2, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: textAlign == TextAlign.center ? MainAxisSize.min : MainAxisSize.max,
            children: [
              SizedBox(
                width: ordered ? 28 : 18,
                child: Text(ordered ? '$number.' : (level == 0 ? '•' : '◦'), style: base),
              ),
              Flexible(
                child: Text.rich(TextSpan(children: _spans(context, inlines, base))),
              ),
            ],
          ),
        );
      case TableBlock(:final rows, :final hasHeader):
        if (rows.isEmpty) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        final cols = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
        return Padding(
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
    if (st.bold) style = style.copyWith(fontWeight: FontWeight.w700);
    if (st.italic) style = style.copyWith(fontStyle: FontStyle.italic);
    if (st.underline) style = style.copyWith(decoration: TextDecoration.underline);
    if (st.highlight) {
      style = style.copyWith(backgroundColor: scheme.tertiaryContainer);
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
