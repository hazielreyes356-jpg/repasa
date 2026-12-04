import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

List<InlineNode> inl(String s) => Markup.parseInline(s);

void main() {
  group('Marcado en línea', () {
    test('estilos básicos y anidados', () {
      final n = inl('a **negrita *y cursiva*** b');
      expect(n.whereType<TextRun>().map((t) => t.text).join(), 'a negrita y cursiva b');
      final bold = n.whereType<TextRun>().firstWhere((t) => t.text == 'negrita ');
      expect(bold.style.bold, isTrue);
      final both = n.whereType<TextRun>().firstWhere((t) => t.text == 'y cursiva');
      expect(both.style.bold && both.style.italic, isTrue);
    });

    test('superíndice y subíndice (fórmulas químicas y unidades)', () {
      final n = inl('H~2~O y 10^9^/L');
      final runs = n.whereType<TextRun>().toList();
      expect(runs.firstWhere((r) => r.text == '2').style.subscript, isTrue);
      expect(runs.firstWhere((r) => r.text == '9').style.superscript, isTrue);
    });

    test('no confunde asteriscos ni tildes sueltas', () {
      expect(Markup.toPlainText('2 * 3 = 6'), '2 * 3 = 6');
      expect(Markup.toPlainText('~5 mg y ~10 mg'), '~5 mg y ~10 mg');
      expect(Markup.toPlainText('p < 0,05 == significativo'), 'p < 0,05 == significativo');
    });

    test('escapes', () {
      expect(Markup.toPlainText(r'\*literal\*'), '*literal*');
      expect(Markup.toPlainText(Markup.escape('a*b^c')), 'a*b^c');
    });

    test('LaTeX en línea y en bloque', () {
      final n = inl(r'Dosis: $\frac{mg}{kg}$ y $$x^2$$');
      final math = n.whereType<MathNode>().toList();
      expect(math, hasLength(2));
      expect(math[0].tex, r'\frac{mg}{kg}');
      expect(math[0].display, isFalse);
      expect(math[1].display, isTrue);
    });

    test('imágenes solo con referencia media: (sin URLs remotas)', () {
      const id = '0190c1a2-0000-7000-8000-000000000abc';
      final n = inl('Ver ![Corte axial]( media:$id ) y ![x](https://evil/x.png)');
      final imgs = n.whereType<ImageNode>().toList();
      expect(imgs, hasLength(1));
      expect(imgs.single.mediaId, id);
      expect(Markup.mediaIds('![a](media:$id)'), {id});
    });

    test('pie de imagen: ![alt::pie](media:ID) sin romper el formato anterior', () {
      const id = '0190c1a2-0000-7000-8000-000000000abc';
      final img = inl('![ECG de prueba::Derivación II de prueba](media:$id)').whereType<ImageNode>().single;
      expect((img.mediaId, img.alt, img.caption), (id, 'ECG de prueba', 'Derivación II de prueba'));
      final old = inl('![Corte](media:$id)').whereType<ImageNode>().single;
      expect((old.alt, old.caption), ('Corte', ''));
      // La recolección de imágenes sin usar sigue encontrándola.
      expect(Markup.mediaIds('Texto\n![a::b](media:$id)'), {id});
      expect(Markup.toPlainText('![a::b](media:$id)'), 'a b');
      expect(Markup.isBlank('![::](media:$id)'), isFalse);
    });

    test('referencias de imagen: limpieza de corchetes, saltos y ::', () {
      const id = '0190c1a2-0000-7000-8000-000000000abc';
      expect(Markup.imageRef(id), '![](media:$id)');
      expect(Markup.imageRef(id, alt: 'a]b'), '![ab](media:$id)');
      expect(Markup.imageRef(id, alt: 'x::y', caption: 'línea 1\nlínea 2'),
          '![x:y::línea 1 línea 2](media:$id)');
      expect(Markup.imageRef(id, alt: 'x:', caption: 'c'), '![x::c](media:$id)');
    });

    test('editar las imágenes de un campo sin tocar el resto del texto', () {
      const a = '0190c1a2-0000-7000-8000-00000000000a';
      const b = '0190c1a2-0000-7000-8000-00000000000b';
      const c = '0190c1a2-0000-7000-8000-00000000000c';
      var t = 'Pregunta de prueba 1';
      t = Markup.appendImage(t, Markup.imageRef(a, alt: 'A'));
      t = Markup.appendImage(t, Markup.imageRef(b, alt: 'B'));
      expect(t, 'Pregunta de prueba 1\n![A](media:$a)\n![B](media:$b)');
      expect(Markup.images(t).map((m) => m.mediaId), [a, b]);

      t = Markup.swapImages(t, 0, 1);
      expect(t, 'Pregunta de prueba 1\n![B](media:$b)\n![A](media:$a)');

      t = Markup.replaceImageAt(t, 1, mediaId: c);
      expect(Markup.images(t).map((m) => m.mediaId), [b, c]);
      expect(Markup.images(t)[1].alt, 'A');

      t = Markup.replaceImageAt(t, 0, caption: 'Pie de prueba');
      expect(Markup.images(t)[0].caption, 'Pie de prueba');

      t = Markup.removeImageAt(t, 0);
      expect(t, 'Pregunta de prueba 1\n![A](media:$c)');
      t = Markup.removeImageAt(t, 0);
      expect(t, 'Pregunta de prueba 1');
      expect(Markup.appendImage('', '![](media:$a)'), '![](media:$a)');
      expect(Markup.swapImages(t, 0, 3), t);
    });
  });

  group('Cloze', () {
    test('números y validación', () {
      const t = 'La {{c1::apendicitis}} se diagnostica con {{c2::TC::imagen}} y {{c1::clínica}}';
      expect(Cloze.numbers(t), [1, 2]);
      expect(Cloze.validate(t), isEmpty);
      expect(Cloze.validate('{{c1::}}'), isNotEmpty);
      expect(Cloze.validate('{{c1::abierta'), isNotEmpty);
    });

    test('nodo cloze con pista y contenido con estilo', () {
      final n = inl('Agente: {{c1::*E. coli*::bacteria}}.');
      final cz = n.whereType<ClozeNode>().single;
      expect(cz.number, 1);
      expect(cz.hint, 'bacteria');
      expect((cz.children.single as TextRun).style.italic, isTrue);
    });

    test('wrapNext usa el siguiente número libre', () {
      expect(Cloze.wrapNext('{{c1::a}} {{c3::b}}', 'x'), '{{c4::x}}');
      expect(Cloze.wrapNext('sin omisiones', 'x'), '{{c1::x}}');
    });
  });

  group('Bloques', () {
    test('listas, tablas y párrafos', () {
      final b = Markup.parse('''Causas:
- Obstrucción
  - Fecalito
1. Primero

| Signo | Valor |
|---|---|
| McBurney | Dolor |''');
      expect(b[0], isA<ParagraphBlock>());
      expect((b[1] as ListItemBlock).ordered, isFalse);
      expect((b[2] as ListItemBlock).level, 1);
      expect((b[3] as ListItemBlock).ordered, isTrue);
      expect(b[4], isA<SpacerBlock>());
      final table = b[5] as TableBlock;
      expect(table.hasHeader, isTrue);
      expect(table.rows, hasLength(2));
      expect(table.rows[1][0].whereType<TextRun>().single.text, 'McBurney');
    });

    test('isBlank y búsqueda sin acentos', () {
      expect(Markup.isBlank('   \n '), isTrue);
      expect(Markup.isBlank('**a**'), isFalse);
      expect(Markup.normalizeForSearch('Pancreatítis  AGUDA niño'), 'pancreatitis aguda nino');
    });
  });

  group('HTML → marcado seguro', () {
    test('estilos, saltos, listas y entidades', () {
      final out = HtmlToMarkup.convert(
          '<b>Signo</b> de <i>Murphy</i><br>positivo &amp; 38&deg;C<ul><li>uno</li><li>dos</li></ul>');
      expect(out, contains('**Signo**'));
      expect(out, contains('*Murphy*'));
      expect(out, contains('positivo & 38°C'));
      expect(out, contains('- uno'));
    });

    test('elimina scripts, estilos y atributos', () {
      final out = HtmlToMarkup.convert(
          '<script>alert(1)</script><div onclick="x()">Hola</div><style>p{}</style>');
      expect(out, 'Hola');
    });

    test('conserva omisiones y fórmulas MathJax', () {
      final out = HtmlToMarkup.convert(r'<b>{{c1::K<sup>+</sup>}}</b> y \(x^2\)');
      expect(out, contains('{{c1::K^+^}}'));
      expect(out, contains(r'$x^2$'));
    });

    test('escapa caracteres de marcado del texto original', () {
      expect(Markup.toPlainText(HtmlToMarkup.convert('<b>a*b</b>')), 'a*b');
    });
  });
}
