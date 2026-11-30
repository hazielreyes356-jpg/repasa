import 'dart:convert';
import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Simulador clínico: formato y validación de casos, recorrido, revisión,
/// resultados y su efecto en el atributo de decisiones.
void main() {
  late TestDevice d;

  setUp(() async {
    d = await TestDevice.open();
  });

  Map<String, Object?> option(String id, {bool correct = false}) =>
      {'id': id, 'text': 'Opción $id', 'correct': correct, 'feedback': 'Porque sí'};

  Map<String, Object?> question(String id, {String skill = 'decisiones', int? seconds, List<int> refs = const [1]}) => {
        'id': id,
        'text': 'Texto $id',
        'question': '¿Qué haces?',
        'skill': skill,
        'seconds': ?seconds,
        'options': [option('a', correct: true), option('b'), option('c')],
        'explanation': 'Explicación',
        'refs': refs,
      };

  Map<String, Object?> caseJson(String id, {String mode = 'guardia', int version = 1, List<Object?>? steps}) => {
        'id': id,
        'version': version,
        'mode': mode,
        'title': 'Caso $id',
        'specialty': 'Urgencias',
        'summary': 'Resumen',
        'updated': '2026-11-30',
        'references': [
          {'vancouver': 'Autor A. Guía. Revista. 2026.', 'url': 'https://doi.org/10.0/x'},
        ],
        'steps': steps ?? [question('p1', seconds: 60), question('p2', skill: 'razonamiento')],
      };

  ClinicalPack pack(List<Object?> cases) => ClinicalPack.parse(jsonEncode({'pack': 't', 'title': 'T', 'cases': cases}));

  group('Paquete de casos', () {
    test('el paquete incluido es válido: todo caso tiene fuentes y una sola respuesta correcta', () {
      final file = File('../../app/assets/clinical/casos_base.json');
      final p = ClinicalPack.parse(file.readAsStringSync());
      expect(p.problems, isEmpty);
      expect(p.cases, hasLength(5));
      expect(p.cases.where((c) => c.mode == ClinicalMode.guardia), hasLength(3));
      expect(p.cases.where((c) => c.mode == ClinicalMode.investigacion), hasLength(2));
      for (final c in p.cases) {
        expect(c.references, isNotEmpty, reason: c.id);
        expect(c.references.every((r) => r.url.startsWith('https://')), isTrue, reason: c.id);
        for (final s in c.questions) {
          expect(s.options.where((o) => o.correct), hasLength(1), reason: '${c.id}/${s.id}');
          expect(s.refs, isNotEmpty, reason: '${c.id}/${s.id}');
        }
      }
    });

    test('descarta casos incompletos y explica por qué', () {
      final noRefs = caseJson('sin-fuentes')..['references'] = [];
      final twoCorrect = caseJson('dos-correctas', steps: [
        {
          ...question('p1'),
          'options': [option('a', correct: true), option('b', correct: true)],
        },
      ]);
      final badRef = caseJson('ref-inexistente', steps: [question('p1', refs: [3])]);
      final ordersInGuardia = caseJson('estudios-en-guardia', steps: [
        {
          'id': 'e',
          'type': 'orders',
          'text': 'Pide',
          'studies': [
            {'id': 'x', 'name': 'X', 'result': 'R', 'useful': true},
            {'id': 'y', 'name': 'Y', 'result': 'R', 'useful': false},
          ],
          'explanation': 'E',
          'refs': [1],
        },
        question('p1'),
      ]);
      final p = pack([caseJson('bueno'), noRefs, twoCorrect, badRef, ordersInGuardia, caseJson('bueno')]);
      expect([for (final c in p.cases) c.id], ['bueno']);
      expect(p.problems.join('\n'), allOf(
        contains('al menos una referencia'),
        contains('exactamente una opción correcta'),
        contains('referencia 3'),
        contains('solo Investigación'),
        contains('id repetido'),
      ));
      expect(ClinicalPack.parse('{roto').problems.single, startsWith('JSON inválido'));
    });
  });

  group('Recorrido', () {
    ClinicalCase investigation() => pack([
          caseJson('inv', mode: 'investigacion', steps: [
            {
              'id': 'e',
              'type': 'orders',
              'text': 'Pide estudios',
              'studies': [
                {'id': 'u1', 'name': 'Útil 1', 'result': 'R1', 'useful': true},
                {'id': 'u2', 'name': 'Útil 2', 'result': 'R2', 'useful': true},
                {'id': 'n1', 'name': 'Innecesario', 'result': 'R3', 'useful': false},
              ],
              'explanation': 'E',
              'refs': [1],
            },
            question('p1', skill: 'interpretacion'),
          ]),
        ]).cases.single;

    test('respuestas, tiempo agotado y avance entre casos', () {
      final p = pack([caseJson('a'), caseJson('b')]);
      final run = ClinicalRun(mode: ClinicalMode.guardia, cases: p.cases);
      expect(run.answer('a', ms: 1200).correct, isTrue);
      expect(() => run.answer('b', ms: 10), throwsStateError);
      expect(run.next(), isTrue);
      final timeout = run.answer(null, ms: 60000);
      expect(timeout.timedOut, isTrue);
      expect(timeout.correct, isFalse);
      expect(run.next(), isTrue);
      expect(run.currentCase.id, 'b');
      expect(() => run.answer('zz', ms: 1), throwsArgumentError);
      run.answer('b', ms: 500);
      run.next();
      run.answer('a', ms: 500);
      expect(run.next(), isFalse);
      expect(run.finished, isTrue);
      expect(run.correct, 2);
      expect(run.answers, hasLength(4));
    });

    test('Investigación: cuenta estudios necesarios, innecesarios y faltantes', () {
      final run = ClinicalRun(mode: ClinicalMode.investigacion, cases: [investigation()]);
      expect(() => run.answer('a', ms: 1), throwsStateError);
      final o = run.order({'u1', 'n1'});
      expect((o.useful, o.extra, o.missed), (1, 1, 1));
      // Volver a pedir reemplaza el registro del paso.
      run.order({'u1', 'u2'});
      expect(run.orders.single.missed, 0);
      run.next();
      expect(run.answer('a', ms: 1).skill, ClinicalSkill.interpretacion);
    });
  });

  group('Revisión y resultados', () {
    test('solo los casos aprobados en su versión actual se pueden usar', () async {
      final v1 = pack([caseJson('a'), caseJson('b'), caseJson('c', mode: 'investigacion')]);
      final rv = d.db.clinical;
      expect(ClinicalRepository.statusOf(v1.cases.first, await rv.reviews()), ReviewStatus.pending);
      expect(await rv.approved(v1, ClinicalMode.guardia), isEmpty);
      await rv.review(v1.byId('a')!, approved: true);
      await rv.review(v1.byId('b')!, approved: false, note: 'La dosis no coincide con la fuente');
      expect([for (final c in await rv.approved(v1, ClinicalMode.guardia)) c.id], ['a']);
      final reviews = await rv.reviews();
      expect(ClinicalRepository.statusOf(v1.byId('b')!, reviews), ReviewStatus.flagged);
      expect(reviews['b']!.note, 'La dosis no coincide con la fuente');
      // Si el caso cambia de versión, la aprobación ya no vale.
      final v2 = pack([caseJson('a', version: 2)]);
      expect(ClinicalRepository.statusOf(v2.cases.single, await rv.reviews()), ReviewStatus.outdated);
      expect(await rv.approved(v2, ClinicalMode.guardia), isEmpty);
    });

    test('resultados guardados, decisiones y atributo de toma de decisiones', () async {
      final p = pack([caseJson('a'), caseJson('b')]);
      Future<void> play(List<String?> picks) async {
        final run = ClinicalRun(mode: ClinicalMode.guardia, cases: p.cases);
        for (final pick in picks) {
          run.answer(pick, ms: 1000);
          run.next();
        }
        await d.db.clinical.save(run);
      }

      const prefs = StudyPreferences();
      var attr = (await d.db.attributes.compute(prefs: prefs)).firstWhere((a) => a.spec.id == 'decisions');
      expect(attr.status, AttributeStatus.insufficient);

      // 3 guardias × 4 decisiones = 12; 9 correctas (75 %).
      await play(['a', 'a', 'a', 'b']);
      await play(['a', 'b', 'a', 'a']);
      await play(['a', 'a', null, 'a']);
      final history = await d.db.clinical.history();
      expect(history, hasLength(3));
      expect(history.first.answers, hasLength(4));
      final dec = await d.db.clinical.decisions(sinceMs: 0, recentMs: 0);
      expect((dec.total, dec.correct), (12, 9));
      expect(await d.db.clinical.casesCompleted(), 2);

      attr = (await d.db.attributes.compute(prefs: prefs)).firstWhere((a) => a.spec.id == 'decisions');
      expect(attr.status, AttributeStatus.consolidating);
      expect(attr.reviews, 12);
      expect(attr.evidence, contains('acertaste 75 %'));
      expect((await d.db.campaign.facts(prefs: prefs)).clinicalCases, 2);
    });
  });
}
