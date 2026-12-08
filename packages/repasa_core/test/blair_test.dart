import 'dart:convert';
import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

/// Blair Danforth V6 (id `jei`): el catálogo es literal (la V5 y las 69
/// incorporaciones aprobadas) y cada frase solo se dice cuando los datos de
/// la app la respaldan.
void main() {
  const docs = '../../docs/personajes/blair';
  String read(String name) => File('$docs/$name').readAsStringSync().replaceAll('\r\n', '\n');
  List<String> texts(Iterable<CharacterLine> ls) => [for (final l in ls) l.text];
  List<String> strings(Object? o) => [for (final x in o! as List<Object?>) x! as String];
  Map<String, Object?> obj(Object? o) => o! as Map<String, Object?>;
  List<Map<String, Object?>> objs(Object? o) => [for (final x in o! as List<Object?>) obj(x)];
  Map<String, Object?> v6Json() => obj(jsonDecode(read('02_DIALOGOS_V6_APROBADA.json')));
  String textOf(Map<String, Object?> j, String key, String event) =>
      objs(j[key]).firstWhere((e) => e['evento'] == event)['texto']! as String;

  const v = CharacterVoices.blair;
  AnswerFacts facts(ReviewRating r, {int lapses = 0, List<String> topics = const [], int? hour}) =>
      AnswerFacts(rating: r, lapsesBefore: lapses, stateBefore: CardState.review, topics: topics, hour: hour);
  CharacterLine byId(String id) => BlairV6.lines.firstWhere((l) => l.id == id);

  const topicSets = <List<String>>[
    [],
    ['Cardiología::Soplos'],
    ['Electrocardiograma'],
    ['Neurología'],
    ['Farmacología', 'Patología'],
    ['Obstetricia', 'Cirugía', 'Pediatría', 'Endocrinología', 'Infectología', 'Nefrología', 'Neumología'],
    ['Urgencias', 'Anatomía', 'Fisiología', 'Gastroenterología', 'Reumatología', 'Ginecología'],
    ['Psiquiatría', 'Oftalmología', 'Otorrinolaringología'],
  ];

  /// Todas las frases que la voz puede llegar a decir hoy.
  Set<String> reachableIds() => {
        for (final l in v.welcome) l.id,
        for (final r in ReviewRating.values)
          for (var lapses = 0; lapses < 5; lapses++)
            for (final hour in [null, 3, 9, 15, 21])
              for (final topics in topicSets)
                for (final l in v.studyPool(facts(r, lapses: lapses, topics: topics, hour: hour))) l.id,
        for (final r in ReviewRating.values)
          for (var lapses = 0; lapses < 5; lapses++)
            v.contextual(facts(r, lapses: lapses), MentorLines.mecanismo).id,
        v.contextual(facts(ReviewRating.good, lapses: 3), MentorLines.dificilResuelto).id,
        for (final g in GameGrade.values)
          for (final topics in topicSets)
            for (final l in v.arenaPool(g, topics: topics)) l.id,
        for (final d in SurvivalDifficulty.values) ...[
          for (final l in v.arenaStart(d)) l.id,
          for (final l in v.arenaStart(d, afterDefeat: true)) l.id,
          for (final victory in [true, false])
            for (final perfect in [true, false]) v.arenaEnd(victory: victory, difficulty: d, perfect: perfect).id,
        ],
        for (final victory in [true, false])
          if (v.arenaEndDetail(victory: victory) case final l?) l.id,
        for (var before = 0; before <= 14; before++)
          for (var after = 0; after <= 14; after++)
            for (var losses = 0; losses < 5; losses++)
              if (v.arenaEvent(before: before, after: after, max: 14, lossesBefore: losses) case final l?) l.id,
        for (final l in v.examBefore) l.id,
        for (var s = 0; s <= 100; s++) ...[
          v.examResult(s.toDouble()).id,
          for (var n = 0; n <= 120; n += 1)
            if (v.examDetail(s.toDouble(), n) case final l?) l.id,
        ],
        for (var seed = 0; seed < 20; seed++)
          if (v.examReview(3, seed) case final l?) l.id,
        if (v.achievement case final l?) l.id,
        for (var t = 0; t < 8; t++)
          if (v.rank(t) case final l?) l.id,
        for (var level = 1; level <= kMaxLevel; level++) ...[
          if (v.levelUp(level) case final l?) l.id,
          if (v.milestone(level) case final l?) l.id,
        ],
        for (var total = 0; total < 4; total++)
          for (var done = 0; done <= total; done++)
            if (v.missions(done: done, total: total) case final l?) l.id,
        for (var hour = 0; hour < 24; hour++)
          for (final finished in [true, false])
            for (final answered in [9, 10, 11])
              for (final hard in [false, true])
                if (v.sessionEnd(
                  SessionFacts(
                    answered: answered,
                    ratings: hard ? [answered - 2, 1, 1, 0] : [0, 0, answered - 5, 5],
                    elapsed: const Duration(minutes: 5),
                  ),
                  MentorLines.buenCamino.withDetail('Dato de prueba'),
                  finished: finished,
                  hour: hour,
                ) case final l?)
                  l.id,
      };

  group('Identidad', () {
    test('id estable `jei`, nombre, cargo, edad, pilar, arquetipo e insignia del perfil', () {
      final p = obj(jsonDecode(read('03_PERFIL.json')));
      expect(BlairV6.id, 'jei');
      expect(p['id'], BlairV6.id);
      expect(p['nombre'], BlairV6.name);
      expect(BlairV6.name, 'Blair Danforth');
      expect(p['cargo'], BlairV6.role);
      expect(p['edad'], BlairV6.age);
      expect(BlairV6.age, 23);
      expect(p['pilar'], BlairV6.pillar);
      expect(BlairV6.pillar, 'Disciplina');
      expect(p['arquetipo'], BlairV6.archetype);
      expect(BlairV6.archetype, 'La reina estratega');
      expect(p['frase_insignia'], BlairV6.fraseInsignia);
      expect(BlairV6.insignia.text, BlairV6.fraseInsignia);
      expect(BlairV6.iconicas.first.text, BlairV6.fraseInsignia);
      expect(obj(p['identidad']), BlairV6.identidad);
      expect(obj(p['atributos']), BlairV6.atributos);
      // Sin biografía independiente: la app conserva la suya.
      expect(p['biografia'] as String, startsWith('No consta una biografía independiente'));
    });

    test('el archivo privado no está en el repositorio', () {
      expect(Directory('$docs/archivo_privado').existsSync(), isFalse);
      expect(File('$docs/V5_ORIGINAL.txt').existsSync(), isFalse);
    });
  });

  group('Catálogo literal', () {
    test('433 entradas: 273 sueltas y 160 turnos de 42 escenas; ids únicos', () {
      expect(BlairV6.lines, hasLength(273));
      expect(BlairV6.escenas, hasLength(42));
      expect(BlairV6.escenas.fold<int>(0, (n, s) => n + s.turns.length), 160);
      expect(BlairV6.totalLines, 433);
      final manifest = obj(jsonDecode(read('manifest.json')));
      expect(manifest['entradas_totales'], BlairV6.totalLines);
      expect(manifest['escenas'], BlairV6.escenas.length);
      expect(manifest['flashcards_nuevas_aprobadas'], 69);
      expect([BlairV6.bien.length, BlairV6.medio.length, BlairV6.dificil.length, BlairV6.muyDificil.length],
          [20, 15, 15, 20]);
      final ids = [for (final l in BlairV6.lines) l.id, for (final s in BlairV6.escenas) s.id];
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.every((id) => id.startsWith('jei.v6.')), isTrue);
    });

    test('coincide con 02_DIALOGOS_V6_APROBADA.json categoría por categoría y en orden', () {
      final j = v6Json();
      expect(texts(BlairV6.bienvenida), strings(j['bienvenida']));
      final fc = obj(j['flashcards']);
      expect(texts(BlairV6.bien), strings(fc['Bien']));
      expect(texts(BlairV6.medio), strings(fc['Medio']));
      expect(texts(BlairV6.dificil), strings(fc['Difícil']));
      expect(texts(BlairV6.muyDificil), strings(fc['Muy difícil']));
      final dr = {for (final e in objs(j['dificultades_repetidas'])) e['evento']: e['texto']};
      expect(dr, {
        'Soplos cardíacos': BlairV6.soplosCardiacos.text,
        'Misma tarjeta por segunda vez': BlairV6.segundaVez.text,
        'Tercer intento': BlairV6.tercerIntento.text,
        'Dificultad persistente': BlairV6.dificultadPersistente.text,
        'Confusión entre conceptos': BlairV6.confusionConceptos.text,
        'Confusión entre medicamentos': BlairV6.confusionMedicamentos.text,
        'Concepto finalmente comprendido': BlairV6.conceptoComprendido.text,
        'Error corregido': BlairV6.errorCorregido.text,
      });
      final rachas = {for (final e in objs(j['rachas'])) e['evento']: e['texto']};
      expect(rachas, {
        for (final e in BlairV6.rachas.entries) '${e.key}': e.value.text,
        'Récord personal': BlairV6.rachaRecordPersonal.text,
        'Sesión perfecta': BlairV6.rachaSesionPerfecta.text,
      });
      final arena = obj(j['arena']);
      expect([for (final e in objs(arena['eventos'])) e['texto']], [
        for (final l in [
          BlairV6.arenaEntrada,
          BlairV6.arenaEntrenamiento,
          BlairV6.arenaModoArena,
          BlairV6.arenaVasallaje,
          BlairV6.arenaTodasLasVidas,
          BlairV6.arenaPrimeraPerdida,
          BlairV6.arenaSegundaPerdida,
          BlairV6.arenaMitad,
          BlairV6.arenaUltimaVida,
          BlairV6.arenaRecuperacion,
          BlairV6.arenaVictoria,
          BlairV6.arenaVictoriaPerfecta,
          BlairV6.arenaDerrota,
          BlairV6.arenaReintento,
        ])
          l.text,
      ]);
      expect(texts(BlairV6.arenaEspeciales), strings(arena['especiales']));
      final ex = obj(j['examen']);
      expect(texts(BlairV6.examenAntes), strings(ex['antes']));
      expect([for (final e in objs(ex['resultados'])) e['texto']], [
        for (final k in [100, 95, 90, 80, 70, 60, 0]) BlairV6.examenResultados[k]!.text,
        BlairV6.examenMejora.text,
        BlairV6.examenNuevoRecord.text,
      ]);
      expect(texts(BlairV6.examenRevision), strings(ex['revision']));
      expect(texts(BlairV6.rangos), [for (final e in objs(j['rangos'])) e['texto']]);
      expect([for (final e in objs(j['rangos'])) e['evento']], RankTable.defaultNames);
      expect([for (final e in objs(j['rangos'])) e['nivel']], RankTable.startLevels);
      expect(BlairV6.rangosNivel, RankTable.startLevels);
      expect([for (final e in objs(j['misiones_progreso'])) e['texto']], [
        for (final l in [
          BlairV6.misionDiaria,
          BlairV6.misionCompletada,
          BlairV6.todasLasMisiones,
          BlairV6.subidaDeNivel,
          BlairV6.nuevoLogro,
          BlairV6.temaDominado,
          BlairV6.mazoCompletado,
          BlairV6.cienTarjetas,
          BlairV6.regresoTrasPausa,
          BlairV6.objetivoSemanal,
          BlairV6.objetivoCompletado,
          BlairV6.finDeSesion,
        ])
          l.text,
      ]);
      expect(texts(BlairV6.especialidades), [for (final e in objs(j['especialidades'])) e['texto']]);
      expect(BlairV6.especialidadNombres, [for (final e in objs(j['especialidades'])) e['evento']]);
      expect(texts(BlairV6.espontaneos), strings(j['espontaneos']));
      expect(texts(BlairV6.apoyo), strings(j['apoyo']));
      expect([for (final e in objs(j['despedidas'])) e['texto']], [
        for (final l in [
          BlairV6.despedidaNormal,
          BlairV6.despedidaSesionCompletada,
          BlairV6.despedidaSesionExigente,
          BlairV6.despedidaHoraDeDormir,
          BlairV6.despedidaPausaVoluntaria,
          BlairV6.despedidaRegresoDiaSiguiente,
          BlairV6.despedidaDespuesDeVictoria,
          BlairV6.despedidaSesionDificil,
          BlairV6.despedidaEspecial,
        ])
          l.text,
      ]);
      expect(texts(BlairV6.iconicas), strings(j['iconicas']));
      expect([BlairV6.insignia.text], strings(j['insignia']));
      // Escenas: mismo orden, títulos, estado y turnos (nombre del personaje
      // en mayúsculas en el paquete).
      final scenes = objs(j['interacciones']);
      expect(BlairV6.escenas, hasLength(scenes.length));
      for (final (i, s) in scenes.indexed) {
        final c = BlairV6.escenas[i];
        expect(c.id, 'jei.v6.escena.${s['seccion']}.${s['escena']}');
        expect(c.title, s['titulo']);
        expect(c.context, s['estado']);
        expect([for (final t in c.turns) (t.speaker.toUpperCase(), t.text)],
            [for (final t in objs(s['turnos'])) (t['personaje'], t['texto'])]);
      }
    });

    test('la V6 solo cambia las flashcards: 1 literal de la V5 y 69 incorporaciones aprobadas', () {
      final v5 = obj(jsonDecode(read('02_DIALOGOS_V5.json')));
      final v6 = v6Json();
      for (final k in v5.keys) {
        if (k == 'flashcards') continue;
        expect(jsonEncode(v6[k]), jsonEncode(v5[k]), reason: k);
      }
      final v5fc = obj(v5['flashcards']);
      expect(strings(v5fc['Bien']), [BlairV6.bien.first.text]);
      for (final k in ['Medio', 'Difícil', 'Muy difícil']) {
        expect(strings(v5fc[k]), isEmpty, reason: k);
      }
      final added = obj(obj(jsonDecode(read('06_ADICIONES_V6.json')))['flashcards']);
      expect(strings(added['Bien']), texts(BlairV6.bien.skip(1)));
      expect(strings(added['Medio']), texts(BlairV6.medio));
      expect(strings(added['Difícil']), texts(BlairV6.dificil));
      expect(strings(added['Muy difícil']), texts(BlairV6.muyDificil));
      final md = read('06_FLASHCARDS_V6.md');
      for (final l in [...BlairV6.bien, ...BlairV6.medio, ...BlairV6.dificil, ...BlairV6.muyDificil]) {
        expect(md, contains('«${l.text}»'), reason: l.id);
      }
      // El resto (363 entradas, con los turnos de las escenas) aparece tal
      // cual en la documentación V5.
      final doc = read('01_V5_DOCUMENTACION.md');
      final flashcards = {...BlairV6.bien, ...BlairV6.medio, ...BlairV6.dificil, ...BlairV6.muyDificil};
      final literales = [
        for (final l in BlairV6.lines)
          if (!flashcards.contains(l)) l.text,
        for (final s in BlairV6.escenas)
          for (final t in s.turns) t.text,
      ];
      expect(literales, hasLength(363));
      for (final t in literales) {
        expect(doc, contains(t));
      }
    });

    test('solo menciona a personajes que existen; las escenas pendientes esperan a los suyos', () {
      for (final l in BlairV6.lines) {
        expect(BlairVoice.availableCast.containsAll(l.mentions), isTrue, reason: l.id);
      }
      for (final s in BlairV6.escenas) {
        final members = {s.member, ...s.others};
        final pending = members.any((m) => !BlairVoice.availableCast.contains(m));
        expect(s.context.startsWith('diferida'), pending, reason: s.id);
        if (!pending) expect(s.context, 'narrativa aprobada; activar solo si existe contexto compatible');
      }
      expect(BlairV6.escenas.where((s) => s.member == CastMember.evelyn), hasLength(4));
      expect(BlairV6.escenas.where((s) => s.member == CastMember.benjamin), hasLength(4));
      expect(BlairV6.escenas.where((s) => s.member == CastMember.tyler), hasLength(4));
    });
  });

  group('Calificaciones = dificultad percibida (FSRS sin cambios)', () {
    test('las cuatro calificaciones siguen enviando lo mismo a FSRS', () {
      expect([for (final g in GameGrade.values) g.rating],
          [ReviewRating.again, ReviewRating.hard, ReviewRating.good, ReviewRating.easy]);
      expect([for (final r in ReviewRating.values) r.value], [1, 2, 3, 4]);
    });

    test('cada calificación usa su grupo literal sin lo que la app no sabe', () {
      List<String> pool(ReviewRating r, {int lapses = 0, int? hour}) =>
          [for (final l in v.studyPool(facts(r, lapses: lapses, hour: hour))) l.text];
      List<String> without(List<CharacterLine> ls, Set<int> skip) => [
            for (final (i, l) in ls.indexed)
              if (!skip.contains(i + 1)) l.text,
          ];
      // «Bien»: sin la que afirma acierto (3), las de rapidez (7, 8) y, de
      // mañana o sin hora, la de la tarde (13).
      expect(pool(ReviewRating.easy), without(BlairV6.bien, {3, 7, 8, 13}));
      expect(pool(ReviewRating.easy, hour: 15), without(BlairV6.bien, {3, 7, 8}));
      expect(pool(ReviewRating.easy, hour: 21), without(BlairV6.bien, {3, 7, 8, 13}));
      // «Medio»: sin la de tardanza (1) ni la de la duda (7).
      expect(pool(ReviewRating.good), without(BlairV6.medio, {1, 7}));
      // «Difícil»: sin mecanismo (1), método anterior (8, 9) ni contraste
      // (13); la 3 solo si la tarjeta vuelve y la 12 solo por la tarde.
      expect(pool(ReviewRating.hard), without(BlairV6.dificil, {1, 3, 8, 9, 12, 13}));
      expect(pool(ReviewRating.hard, lapses: 1, hour: 13), without(BlairV6.dificil, {1, 8, 9, 13}));
      // «Muy difícil»: sin la que lo da por perdido (5), la de cómo se siente
      // (19) ni la de marcar la tarjeta (20); la 17, por la tarde.
      expect(pool(ReviewRating.again), without(BlairV6.muyDificil, {5, 17, 19, 20}));
      expect(pool(ReviewRating.again, hour: 12), without(BlairV6.muyDificil, {5, 19, 20}));
    });

    test('tras calificar nunca afirma acierto ni error', () {
      for (final r in ReviewRating.values) {
        for (var lapses = 0; lapses < 5; lapses++) {
          for (final hour in [null, 9, 15, 22]) {
            for (final topics in topicSets) {
              for (final l in v.studyPool(facts(r, lapses: lapses, topics: topics, hour: hour))) {
                expect(byId(l.id).claims, isEmpty, reason: l.id);
              }
            }
          }
        }
      }
      for (final g in GameGrade.values) {
        for (final l in v.arenaPool(g)) {
          final line = BlairV6.lines.firstWhere((x) => x.id == l.id);
          expect(line.claims, isEmpty, reason: l.id);
        }
      }
    });

    test('dificultades repetidas con los olvidos reales de FSRS; el dato se conserva', () {
      expect(v.studyPool(facts(ReviewRating.again, lapses: 1)).single.id, BlairV6.segundaVez.id);
      expect(v.studyPool(facts(ReviewRating.hard, lapses: 1)).length, greaterThan(1), reason: 'solo con «Muy difícil»');
      // Soplos: con la etiqueta y si la tarjeta vuelve.
      expect(v.studyPool(facts(ReviewRating.hard, lapses: 1, topics: ['Cardiología::Soplos'])).single.id,
          BlairV6.soplosCardiacos.id);
      expect(v.studyPool(facts(ReviewRating.again, lapses: 3, topics: ['soplos'])).single.id,
          BlairV6.soplosCardiacos.id);
      expect(v.studyPool(facts(ReviewRating.hard, topics: ['Cardiología::Soplos'])).map((l) => l.id),
          isNot(contains(BlairV6.soplosCardiacos.id)), reason: 'la primera vez no es «otra vez»');
      expect(v.studyPool(facts(ReviewRating.easy, lapses: 2, topics: ['soplos'])).map((l) => l.id),
          isNot(contains(BlairV6.soplosCardiacos.id)));
      final mech = MentorLines.mecanismo.withDetail('Dato de prueba');
      expect(v.contextual(facts(ReviewRating.again, lapses: 2), mech).id, BlairV6.tercerIntento.id);
      expect(v.contextual(facts(ReviewRating.again, lapses: 5), mech).id, BlairV6.dificultadPersistente.id);
      expect(v.contextual(facts(ReviewRating.again, lapses: 5), mech).detail, 'Dato de prueba');
      expect(v.contextual(facts(ReviewRating.good, lapses: 3), MentorLines.dificilResuelto).id,
          BlairV6.conceptoComprendido.id);
      expect(v.contextual(facts(ReviewRating.good), MentorLines.porque), MentorLines.porque);
    });

    test('especialidades: solo con la etiqueta de la tarjeta', () {
      Set<String> ids(ReviewRating r, List<String> topics) =>
          {for (final l in v.studyPool(facts(r, topics: topics))) l.id};
      final neuro = BlairV6.especialidades[1].id;
      final cardio = BlairV6.especialidades[0].id;
      expect(ids(ReviewRating.easy, ['Neurología']), contains(neuro));
      expect(ids(ReviewRating.hard, ['neurologia::Epilepsia']), contains(neuro));
      expect(ids(ReviewRating.again, ['Neurología']), isNot(contains(neuro)), reason: 'no tras «Muy difícil»');
      expect(ids(ReviewRating.easy, []), isNot(contains(neuro)));
      // La de Cardiología habla de un electrocardiograma.
      expect(ids(ReviewRating.easy, ['Cardiología']), isNot(contains(cardio)));
      expect(ids(ReviewRating.easy, ['Cardiología', 'Electrocardiograma']), contains(cardio));
      for (final (i, name) in BlairV6.especialidadNombres.indexed) {
        if (i == 0) continue;
        expect(ids(ReviewRating.good, [name]), contains(BlairV6.especialidades[i].id), reason: name);
      }
    });

    test('el mentor habla igual de seguido: las frases del §17 conservan su pausa', () {
      const always = MentorSettings(frequency: MentorFrequency.always);
      final m = MentorMemory();
      final first = Mentor.onAnswer(facts(ReviewRating.again, lapses: 2), always, m,
          routine: v.studyPool, contextual: v.contextual);
      expect(first!.id, BlairV6.tercerIntento.id);
      expect(first.detail, isNotNull);
      final second = Mentor.onAnswer(facts(ReviewRating.again, lapses: 2), always, m,
          routine: v.studyPool, contextual: v.contextual);
      expect(texts(BlairV6.muyDificil), contains(second!.text), reason: 'en pausa: frase de rutina');
      // En «momentos clave», 1 de cada 5 como siempre.
      const moments = MentorSettings();
      final mm = MentorMemory();
      final said = [
        for (var i = 0; i < 10; i++)
          Mentor.onAnswer(facts(ReviewRating.good), moments, mm, routine: v.studyPool, contextual: v.contextual),
      ];
      expect(said.where((l) => l != null), hasLength(2));
    });

    test('rota sin repetir la frase anterior cuando hay alternativas', () {
      for (final r in ReviewRating.values) {
        for (final f in [facts(r), facts(r, lapses: 1, hour: 15, topics: ['Neurología'])]) {
          final pool = v.studyPool(f);
          if (pool.length < 2) continue;
          final m = MentorMemory();
          final seen = [for (var i = 0; i < pool.length * 3; i++) m.say(m.pick(pool)).id];
          for (var i = 1; i < seen.length; i++) {
            expect(seen[i], isNot(seen[i - 1]), reason: '$r #$i');
          }
          expect(seen.toSet(), hasLength(pool.length));
        }
      }
    });
  });

  group('Arena', () {
    test('sucesos según los medios corazones reales (Arena: 10)', () {
      CharacterLine? ev(int before, int after, {int losses = 0}) =>
          v.arenaEvent(before: before, after: after, max: 10, lossesBefore: losses);
      expect(ev(10, 9), BlairV6.arenaPrimeraPerdida);
      expect(ev(9, 8, losses: 1), BlairV6.arenaSegundaPerdida);
      expect(ev(8, 7, losses: 2), BlairV6.arenaEspeciales[14], reason: 'otro plan');
      expect(ev(6, 5, losses: 2), BlairV6.arenaMitad);
      expect(ev(5, 4, losses: 3), BlairV6.arenaEspeciales[11], reason: 'la parte interesante');
      expect(ev(4, 2, losses: 3), BlairV6.arenaUltimaVida);
      expect(ev(2, 1, losses: 4), BlairV6.arenaEspeciales[12], reason: 'bajo presión');
      expect(ev(2, 0, losses: 4), isNull, reason: 'la derrota tiene su propia frase');
      expect(ev(6, 8, losses: 2), BlairV6.arenaRecuperacion);
      expect(ev(10, 10), isNull);
    });

    test('inicio por modo, Vasallaje y reintento tras una derrota', () {
      expect(v.arenaStart(SurvivalDifficulty.training), contains(BlairV6.arenaEntrenamiento));
      expect(v.arenaStart(SurvivalDifficulty.arena), contains(BlairV6.arenaModoArena));
      expect(v.arenaStart(SurvivalDifficulty.quell), containsAll([BlairV6.arenaVasallaje, BlairV6.arenaEspeciales[0]]));
      expect(v.arenaStart(SurvivalDifficulty.arena), isNot(contains(BlairV6.arenaVasallaje)));
      expect(v.arenaStart(SurvivalDifficulty.arena), contains(BlairV6.arenaTodasLasVidas));
      expect(v.arenaStart(SurvivalDifficulty.arena, afterDefeat: true), [BlairV6.arenaReintento]);
      expect(v.arenaRetreat, isNull);
    });

    test('fin: derrota, victoria y victoria perfecta (sin perder vida); apoyo tras perder', () {
      for (final d in SurvivalDifficulty.values) {
        expect(v.arenaEnd(victory: false, difficulty: d, perfect: true), BlairV6.arenaDerrota);
        expect(v.arenaEnd(victory: true, difficulty: d, perfect: true), BlairV6.arenaVictoriaPerfecta);
        expect(v.arenaEnd(victory: true, difficulty: d, perfect: false), BlairV6.arenaVictoria);
      }
      expect(v.arenaEndDetail(victory: true), BlairV6.despedidaDespuesDeVictoria);
      expect(v.arenaEndDetail(victory: false), BlairV6.apoyo[5]);
      expect(v.arenaPool(GameGrade.good).map((l) => l.id), containsAll([BlairV6.arenaEspeciales[4].id, BlairV6.arenaEspeciales[7].id]));
      expect(v.arenaPool(GameGrade.veryHard).map((l) => l.id), contains(BlairV6.arenaEspeciales[2].id));
    });

    test('las reglas de corazones no cambian (Entrenamiento 7, Arena 5, Vasallaje 3)', () {
      expect([for (final d in SurvivalDifficulty.values) SurvivalRules.forDifficulty(d).maxHalfHearts], [14, 10, 6]);
      // «¿Tres corazones?» solo en Vasallaje.
      expect(BlairV6.arenaVasallaje.text, startsWith('¿Tres corazones?'));
      expect(SurvivalRules.forDifficulty(SurvivalDifficulty.quell).maxHalfHearts ~/ 2, 3);
    });
  });

  group('Exámenes, rangos, misiones y despedidas', () {
    test('frase según el tramo del resultado', () {
      final j = obj(v6Json()['examen']);
      expect(v.examResult(100).text, textOf(j, 'resultados', '100%'));
      expect(v.examResult(99.9).text, textOf(j, 'resultados', '95–99%'));
      expect(v.examResult(95).text, textOf(j, 'resultados', '95–99%'));
      expect(v.examResult(94).text, textOf(j, 'resultados', '90–94%'));
      expect(v.examResult(90).text, textOf(j, 'resultados', '90–94%'));
      expect(v.examResult(89.9).text, textOf(j, 'resultados', '80–89%'));
      expect(v.examResult(79.5).text, textOf(j, 'resultados', '70–79%'));
      expect(v.examResult(60).text, textOf(j, 'resultados', '60–69%'));
      expect(v.examResult(59.9).text, textOf(j, 'resultados', 'Menos de 60%'));
      expect(v.examResult(0).text, textOf(j, 'resultados', 'Menos de 60%'));
    });

    test('detalle: sesión perfecta al 100 %, racha verificada y apoyo con menos de 60', () {
      expect(v.examDetail(100, 20), BlairV6.rachaSesionPerfecta);
      expect(v.examDetail(85, 2), isNull);
      expect(v.examDetail(85, 3), BlairV6.rachas[3]);
      expect(v.examDetail(85, 12), BlairV6.rachas[10]);
      expect(v.examDetail(85, 22), BlairV6.rachas[20], reason: 'menciona a Alessandro, que ya está');
      expect(v.examDetail(85, 100), BlairV6.rachas[100]);
      expect(v.examDetail(50, 20), BlairV6.apoyo[6]);
    });

    test('revisión: solo con errores verificados; nunca las que presuponen un detalle', () {
      expect(v.examReview(0, 3), isNull);
      final seen = {for (var seed = 0; seed < 20; seed++) v.examReview(2, seed)!.id};
      expect(seen, {for (final i in [0, 3, 5]) BlairV6.examenRevision[i].id});
      expect(v.examReview(2, 7), v.examReview(2, 7));
    });

    test('rangos por nivel, subida de nivel, logro e hito del nivel máximo', () {
      for (var t = 0; t < 8; t++) {
        expect(v.rank(t), BlairV6.rangos[t]);
      }
      expect(v.rank(8), isNull);
      const custom = RankTable(['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']);
      expect(v.rank(custom.tierFor(55)), BlairV6.rangos[5]);
      expect(v.levelUp(7), BlairV6.subidaDeNivel);
      expect(v.achievement, BlairV6.nuevoLogro);
      expect(v.milestone(kMaxLevel - 1), isNull);
      expect(v.milestone(kMaxLevel), BlairV6.insignia);
    });

    test('misiones: según cuántas están hechas', () {
      expect(v.missions(done: 0, total: 0), isNull);
      expect(v.missions(done: 0, total: 3), BlairV6.misionDiaria);
      expect(v.missions(done: 1, total: 3), BlairV6.misionCompletada);
      expect(v.missions(done: 3, total: 3), BlairV6.todasLasMisiones);
    });

    test('despedida al terminar el estudio, por la hora local (los datos del comentario se conservan)', () {
      final base = MentorLines.excelente.withDetail('92 % de aciertos.');
      MentorLine? end(List<int> ratings, {bool finished = true, int hour = 15}) => v.sessionEnd(
            SessionFacts(answered: ratings.fold(0, (a, x) => a + x), ratings: ratings, elapsed: const Duration(minutes: 9)),
            base,
            finished: finished,
            hour: hour,
          );
      expect(end([0, 1, 4, 5])!.id, BlairV6.despedidaSesionCompletada.id, reason: 'por la tarde');
      expect(end([0, 1, 4, 5])!.detail, '92 % de aciertos.');
      expect(end([0, 1, 4, 5], hour: 21)!.id, BlairV6.despedidaEspecial.id, reason: 'buenas noches');
      expect(end([0, 1, 4, 5], hour: 9)!.id, BlairV6.finDeSesion.id);
      expect(end([0, 1, 4, 4], hour: 9)!.id, BlairV6.despedidaNormal.id);
      expect(end([0, 1, 4, 5], finished: false)!.id, BlairV6.despedidaPausaVoluntaria.id);
      expect(end([4, 3, 2, 1])!.id, BlairV6.despedidaSesionDificil.id);
      for (final hour in [23, 0, 4]) {
        expect([BlairV6.despedidaHoraDeDormir.id, BlairV6.apoyo[0].id, BlairV6.apoyo[8].id],
            contains(end([0, 1, 4, 5], hour: hour)!.id));
      }
      // Nunca la de «nuestra tarde» fuera de la tarde.
      for (var hour = 0; hour < 24; hour++) {
        final id = end([0, 1, 4, 5], hour: hour)!.id;
        if (!BlairVoice.isAfternoon(hour)) expect(id, isNot(BlairV6.despedidaSesionCompletada.id), reason: '$hour');
      }
      expect(
          v.sessionEnd(const SessionFacts(answered: 3, ratings: [0, 0, 1, 2], elapsed: Duration.zero), null,
              finished: true, hour: 12),
          isNull,
          reason: 'sin comentario (mentor apagado), sin despedida');
    });
  });

  group('Lo que queda guardado sin activar', () {
    test('lo que presupone datos que la app no tiene nunca se elige', () {
      final reachable = reachableIds();
      for (final l in [
        for (final i in [8, 9, 16, 18]) BlairV6.bienvenida[i - 1],
        for (final i in [3, 7, 8]) BlairV6.bien[i - 1],
        for (final i in [1, 7]) BlairV6.medio[i - 1],
        for (final i in [1, 8, 9, 13]) BlairV6.dificil[i - 1],
        for (final i in [5, 19, 20]) BlairV6.muyDificil[i - 1],
        BlairV6.confusionConceptos,
        BlairV6.confusionMedicamentos,
        BlairV6.errorCorregido,
        BlairV6.rachaRecordPersonal,
        BlairV6.examenMejora,
        BlairV6.examenNuevoRecord,
        for (final i in [2, 3, 5]) BlairV6.examenRevision[i - 1],
        BlairV6.arenaEspeciales[5],
        BlairV6.arenaEspeciales[6],
        BlairV6.temaDominado,
        BlairV6.mazoCompletado,
        BlairV6.cienTarjetas,
        BlairV6.regresoTrasPausa,
        BlairV6.objetivoSemanal,
        BlairV6.objetivoCompletado,
        BlairV6.despedidaSesionExigente,
        BlairV6.despedidaRegresoDiaSiguiente,
        ...BlairV6.espontaneos,
        ...BlairV6.iconicas,
      ]) {
        expect(reachable, isNot(contains(l.id)), reason: '${l.id}: ${l.text}');
      }
      final support = {for (final i in [0, 5, 6, 8]) BlairV6.apoyo[i].id};
      for (final l in BlairV6.apoyo) {
        expect(reachable.contains(l.id), support.contains(l.id), reason: l.id);
      }
      // Las escenas no se muestran (la app no tiene un momento para ellas).
      final sceneTexts = {for (final s in BlairV6.escenas) for (final t in s.turns) t.text};
      expect(BlairV6.lines.where((l) => reachable.contains(l.id) && sceneTexts.contains(l.text)), isEmpty);
    });

    test('cuenta de lo activado (y de las 69 incorporaciones)', () {
      final reachable = reachableIds();
      final active = BlairV6.lines.where((l) => reachable.contains(l.id)).length;
      // 273 sueltas: 88 sin momento verificable hoy (ver INTEGRACION.md).
      expect(active, 185);
      final added = [...BlairV6.bien.skip(1), ...BlairV6.medio, ...BlairV6.dificil, ...BlairV6.muyDificil];
      expect(added, hasLength(69));
      expect(added.where((l) => reachable.contains(l.id)), hasLength(57));
      expect(reachable, contains(BlairV6.bien.first.id), reason: 'la literal de la V5');
    });
  });

  group('Voces de los personajes', () {
    test('cada acompañante con su voz', () {
      expect(CharacterVoices.of('jei'), same(CharacterVoices.blair));
      expect(CharacterVoices.of('h'), same(CharacterVoices.hunter));
      expect(CharacterVoices.of('adam'), same(CharacterVoices.alessandro));
      expect(CharacterVoices.of('lia'), isNull);
      expect(CharacterVoices.all.map((x) => x.id), ['adam', 'h', 'jei']);
    });

    test('Hunter y Alessandro no cambian por la llegada de Blair', () {
      expect(CharacterVoices.hunter.welcome, HunterVoice.welcome);
      expect(CharacterVoices.alessandro.welcome, AlessandroVoice.welcome);
      expect(HunterVoice.availableCast, {CastMember.alessandro, CastMember.blair});
      expect(CharacterVoices.hunter.studyPool(facts(ReviewRating.easy, hour: 15)).map((l) => l.id),
          [for (final l in HunterV61.bien) l.id]);
      expect(CharacterVoices.alessandro.studyPool(facts(ReviewRating.easy, hour: 15)).map((l) => l.id),
          AlessandroVoice.studyPool(ReviewRating.easy).map((l) => l.id));
    });
  });
}
