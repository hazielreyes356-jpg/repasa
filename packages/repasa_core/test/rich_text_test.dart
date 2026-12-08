import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

List<InlineNode> inl(String s) => Markup.parseInline(s);

TextRun run(List<InlineNode> nodes, String text) =>
    nodes.whereType<TextRun>().firstWhere((r) => r.text == text);

void main() {
  group('Colores', () {
    test('{color: texto} con la paleta fija, con o sin acentos y espacios', () {
      final n = inl('Texto {rojo: palabra} fin');
      expect(n.whereType<TextRun>().map((r) => r.text).join(), 'Texto palabra fin');
      expect(run(n, 'palabra').style.color, MarkupColor.rojo);
      expect(run(n, 'Texto ').style.color, isNull);
      expect(run(inl('{ Carmesí :x}'), 'x').style.color, MarkupColor.carmesi);
      expect(run(inl('{carmesi:x}'), 'x').style.color, MarkupColor.carmesi);
      expect(run(inl('{NEGRO: x}'), 'x').style.color, MarkupColor.negro);
      expect(MarkupColor.values.map((c) => c.id),
          ['negro', 'blanco', 'rojo', 'carmesi', 'naranja', 'verde', 'azul', 'morado', 'gris']);
      expect(MarkupColor.azul.label, 'Azul índigo');
      expect(MarkupColor.verde.label, 'Verde militar');
    });

    test('un nombre que no es de la paleta, una llave escapada o sin cerrar es texto', () {
      expect(Markup.toPlainText('{amarillo: x}'), '{amarillo: x}');
      expect(inl('{amarillo: x}').whereType<TextRun>().every((r) => r.style.color == null), isTrue);
      expect(Markup.toPlainText(r'\{rojo: x\}'), '{rojo: x}');
      expect(Markup.toPlainText('{rojo: sin cerrar'), '{rojo: sin cerrar');
      expect(Markup.toPlainText('conjunto {a, b}'), 'conjunto {a, b}');
    });

    test('colores anidados, con negrita, dentro y fuera de una omisión', () {
      final nested = inl('{azul: a {rojo: b} c}');
      expect(run(nested, 'a ').style.color, MarkupColor.azul);
      expect(run(nested, 'b').style.color, MarkupColor.rojo);
      expect(run(nested, ' c').style.color, MarkupColor.azul);

      final bold = run(inl('{verde: **x**}'), 'x').style;
      expect((bold.bold, bold.color), (true, MarkupColor.verde));

      final inCloze = inl('{{c1::{rojo: x}::pista}}').whereType<ClozeNode>().single;
      expect(inCloze.hint, 'pista');
      expect((inCloze.children.single as TextRun).style.color, MarkupColor.rojo);

      final around = inl('{rojo: {{c1::x}}}').whereType<ClozeNode>().single;
      expect((around.children.single as TextRun).style.color, MarkupColor.rojo);

      expect(Cloze.numbers('{{c1::{rojo: x}}}'), [1]);
      expect(Cloze.validate('{{c1::{rojo: x}}}'), isEmpty);
      expect(Markup.toPlainText('{rojo: hola} {{c1::{azul: mundo}}}'), 'hola mundo');
    });

    test('las omisiones de siempre se leen igual', () {
      final n = inl('La {{c1::apendicitis}} y {{c2::TC::imagen}}');
      expect(n.whereType<ClozeNode>().map((c) => c.number), [1, 2]);
      expect(n.whereType<ClozeNode>().last.hint, 'imagen');
      expect(Cloze.validate('{{c1::abierta'), isNotEmpty);
    });
  });

  group('Bloques nuevos', () {
    test('títulos de dos niveles; #sin espacio y ### siguen siendo texto', () {
      final b = Markup.parse('# Título\n## Sub\n#nada\n### tres');
      expect((b[0] as HeadingBlock).level, 1);
      expect(((b[0] as HeadingBlock).inlines.single as TextRun).text, 'Título');
      expect((b[1] as HeadingBlock).level, 2);
      expect(b[2], isA<ParagraphBlock>());
      expect(b[3], isA<ParagraphBlock>());
      expect(Markup.toPlainText('#nada\n### tres'), '#nada\n### tres');
    });

    test('recuadros: tipo, varias líneas y anidados', () {
      final b = Markup.parse('> [!perla] Dato de prueba\n> segunda línea\n\nFuera');
      final c = b[0] as CalloutBlock;
      expect(c.kind, CalloutKind.perla);
      expect(c.children, hasLength(2));
      expect(b[1], isA<SpacerBlock>());
      expect(b[2], isA<ParagraphBlock>());

      expect((Markup.parse('> simple').single as CalloutBlock).kind, CalloutKind.nota);
      expect((Markup.parse('> [!OJO] x').single as CalloutBlock).kind, CalloutKind.ojo);
      expect((Markup.parse('> [!mnemotecnia] x').single as CalloutBlock).kind, CalloutKind.mnemo);
      final nota = Markup.parse('> [!nota] 3 cosas').single as CalloutBlock;
      expect((nota.kind, Markup.toPlainText('> [!nota] 3 cosas')), (CalloutKind.nota, '3 cosas'));

      final unknown = Markup.parse('> [!desconocido] x').single as CalloutBlock;
      expect(unknown.kind, CalloutKind.nota);
      expect(Markup.toPlainText('> [!desconocido] x'), '[!desconocido] x');

      final outer = Markup.parse('> > x').single as CalloutBlock;
      expect(outer.children.single, isA<CalloutBlock>());
    });

    test('«> 38 °C» y «>38» siguen siendo texto (no son recuadros)', () {
      final b = Markup.parse('> 38 °C\n>38');
      expect(b, everyElement(isA<ParagraphBlock>()));
      expect(Markup.toPlainText('> 38 °C\n>38'), '> 38 °C\n>38');
    });

    test('línea separadora: tres guiones o más, sola en su línea', () {
      final b = Markup.parse('a\n---\nb\n  -----  \n--');
      expect(b.map((x) => x.runtimeType.toString()),
          ['ParagraphBlock', 'RuleBlock', 'ParagraphBlock', 'RuleBlock', 'ParagraphBlock']);
      expect(Markup.toPlainText('--'), '--');
    });

    test('alineación: bloques ::: con cierre, sin cierre, anidados y desconocidos', () {
      final b = Markup.parse('::: centro\nA\n\nB\n:::\nC');
      final a = b[0] as AlignBlock;
      expect(a.align, MarkupAlign.centro);
      expect(a.children.map((x) => x.runtimeType.toString()),
          ['ParagraphBlock', 'SpacerBlock', 'ParagraphBlock']);
      expect(b[1], isA<ParagraphBlock>());

      expect((Markup.parse('::: derecha\nX').single as AlignBlock).align, MarkupAlign.derecha);
      expect((Markup.parse('::: Centrado\nX\n:::').single as AlignBlock).align, MarkupAlign.centro);
      expect((Markup.parse('::: JUSTIFICADO\nX\n:::').single as AlignBlock).align,
          MarkupAlign.justificado);
      expect((Markup.parse('::: izquierda\nX\n:::').single as AlignBlock).align, MarkupAlign.izquierda);

      final nested = Markup.parse('::: centro\n::: derecha\nX\n:::\nY\n:::').single as AlignBlock;
      expect((nested.children[0] as AlignBlock).align, MarkupAlign.derecha);
      expect(nested.children[1], isA<ParagraphBlock>());

      expect(Markup.parse('::: rojo\nX\n:::'), everyElement(isA<ParagraphBlock>()));
      expect(Markup.toPlainText('::: rojo\nX\n:::'), '::: rojo\nX\n:::');
    });

    test('texto plano de todo junto', () {
      const src = '# Título\nTexto {rojo: rojo}\n> [!ojo] Cuidado\n---\n::: centro\nCentro\n:::';
      expect(Markup.toPlainText(src), 'Título\nTexto rojo\nCuidado\n\nCentro');
      expect(Markup.isBlank('---'), isTrue);
      expect(Markup.isBlank('> [!perla]'), isTrue);
    });

    test('escape() deja como texto las marcas de bloque al inicio de línea', () {
      const raw = '# a\n> b\n---\n::: centro';
      final escaped = Markup.escape(raw);
      expect(Markup.parse(escaped), everyElement(isA<ParagraphBlock>()));
      expect(Markup.toPlainText(escaped), raw);
      expect(Markup.toPlainText(Markup.escape('{rojo: x}')), '{rojo: x}');
    });

    test('el texto de siempre se lee igual', () {
      const old = 'Causas:\n- Obstrucción\n1. Primero\n\n| a | b |\n|---|---|\n| 1 | 2 |\np < 0,05';
      expect(Markup.parse(old).map((x) => x.runtimeType.toString()),
          ['ParagraphBlock', 'ListItemBlock', 'ListItemBlock', 'SpacerBlock', 'TableBlock', 'ParagraphBlock']);
      expect(Markup.toPlainText('a: b :: c'), 'a: b :: c');
    });
  });

  group('Barra de formato (MarkupEdit)', () {
    test('color de una selección, sin selección y en varias líneas', () {
      final r = MarkupEdit.color('hola mundo', 5, 10, MarkupColor.rojo);
      expect((r.text, r.start, r.end), ('hola {rojo: mundo}', 12, 17));

      final empty = MarkupEdit.color('', 0, 0, MarkupColor.azul);
      expect((empty.text, empty.start, empty.end), ('{azul: texto}', 7, 12));

      final lines = MarkupEdit.color('- uno\n- dos', 0, 11, MarkupColor.verde);
      expect(lines.text, '- {verde: uno}\n- {verde: dos}');
      final parsed = Markup.parse(lines.text);
      expect(parsed, everyElement(isA<ListItemBlock>()));
      expect(((parsed[1] as ListItemBlock).inlines.single as TextRun).style.color, MarkupColor.verde);
    });

    test('títulos: poner, cambiar y quitar', () {
      expect(MarkupEdit.heading('Hola', 0, 0, 1).text, '# Hola');
      expect(MarkupEdit.heading('# Hola', 0, 0, 2).text, '## Hola');
      expect(MarkupEdit.heading('## Hola', 0, 0, 0).text, 'Hola');
      expect(MarkupEdit.heading('a\nb', 2, 3, 1).text, 'a\n# b');
      final empty = MarkupEdit.heading('', 0, 0, 1);
      expect((empty.text, empty.start), ('# ', 2));
    });

    test('recuadros: poner, cambiar de tipo y quitar', () {
      const boxed = '> [!perla] a\n> b';
      expect(MarkupEdit.callout('a\nb', 0, 3, CalloutKind.perla).text, boxed);
      expect(MarkupEdit.callout(boxed, 0, boxed.length, CalloutKind.ojo).text, '> [!ojo] a\n> b');
      expect(MarkupEdit.callout(boxed, 0, boxed.length, null).text, 'a\nb');
      final digit = MarkupEdit.callout('38 °C', 0, 0, CalloutKind.nota).text;
      expect(digit, '> [!nota] 38 °C');
      expect((Markup.parse(digit).single as CalloutBlock).kind, CalloutKind.nota);
      expect(MarkupEdit.callout('x', 0, 0, CalloutKind.nota).text, '> x');
    });

    test('línea separadora en su propia línea', () {
      final r = MarkupEdit.rule('ab', 1, 1);
      expect((r.text, r.start), ('a\n---\nb', 6));
      expect(MarkupEdit.rule('', 0, 0).text, '---\n');
    });

    test('alineación: envolver, cambiar y quitar', () {
      final wrapped = MarkupEdit.align('x\ny\nz', 2, 3, MarkupAlign.centro);
      expect((wrapped.text, wrapped.start, wrapped.end), ('x\n::: centro\ny\n:::\nz', 13, 14));

      final changed = MarkupEdit.align(wrapped.text, 13, 14, MarkupAlign.derecha);
      expect((changed.text, changed.start, changed.end), ('x\n::: derecha\ny\n:::\nz', 14, 15));

      final removed = MarkupEdit.align(changed.text, 14, 15, null);
      expect((removed.text, removed.start, removed.end), ('x\ny\nz', 2, 3));

      final empty = MarkupEdit.align('', 0, 0, MarkupAlign.centro);
      expect((empty.text, empty.start, empty.end), ('::: centro\n\n:::', 11, 11));

      const fenced = '::: centro\ny\n:::';
      expect(MarkupEdit.align(fenced, 0, fenced.length, MarkupAlign.justificado).text,
          '::: justificado\ny\n:::');
      expect(MarkupEdit.align('sin bloque', 0, 0, null).text, 'sin bloque');
    });
  });

  group('HTML → formato nuevo', () {
    test('colores al tono más parecido; negro y blanco quedan normales', () {
      final out = HtmlToMarkup.convert(
          '<span style="color: rgb(220, 20, 60)">uno</span> y <font color="#0000ff">dos</font> '
          'y <span style="color:#000">tres</span> y <span style="background-color: red">cuatro</span>');
      expect(out, '{carmesi: uno} y {azul: dos} y tres y cuatro');
    });

    test('un color que cruza un salto de línea se cierra y reabre', () {
      expect(HtmlToMarkup.convert('<span style="color:red">uno<br>dos</span>'),
          '{rojo: uno}\n{rojo: dos}');
    });

    test('títulos, alineación, línea y cita', () {
      final out = HtmlToMarkup.convert('<h1>Título</h1><p style="text-align: center">Centrado</p>'
          '<hr><blockquote>Cita de prueba</blockquote><div align="right">Derecha</div>');
      expect(out, contains('# Título'));
      expect(out, contains('::: centro\nCentrado\n:::'));
      expect(out, contains('\n---\n'));
      expect(out, contains('> Cita de prueba'));
      expect(out, contains('::: derecha\nDerecha\n:::'));
      expect(Markup.parse(out).whereType<AlignBlock>(), hasLength(2));
      expect(Markup.parse(out).whereType<CalloutBlock>(), hasLength(1));
    });

    test('el texto que parece una marca de bloque sigue siendo texto', () {
      final out = HtmlToMarkup.convert('<div># no es título</div><div>&gt; 38 °C</div><div>{rojo: no}</div>');
      expect(Markup.parse(out), everyElement(isA<ParagraphBlock>()));
      expect(Markup.toPlainText(out), '# no es título\n> 38 °C\n{rojo: no}');
    });
  });
}
