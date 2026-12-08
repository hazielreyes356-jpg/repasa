import 'dart:convert';
import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

/// Hunter Cross V6.1 (id `h`): el catálogo es literal (131 frases de la V5 y
/// 67 incorporaciones aprobadas) y cada frase solo se dice cuando los datos
/// de la app la respaldan.
void main() {
  const docs = '../../docs/personajes/hunter';
  String read(String name) => File('$docs/$name').readAsStringSync().replaceAll('\r\n', '\n');
  List<String> texts(Iterable<CharacterLine> ls) => [for (final l in ls) l.text];
  List<String> strings(Object? o) => [for (final x in o! as List<Object?>) x! as String];
  Map<String, Object?> obj(Object? o) => o! as Map<String, Object?>;
  Iterable<String> allStrings(Object? o) sync* {
    if (o is String) {
      yield o;
    } else if (o is Map<Object?, Object?>) {
      for (final v in o.values) {
        yield* allStrings(v);
      }
    } else if (o is List<Object?>) {
      for (final v in o) {
        yield* allStrings(v);
      }
    }
  }

  const v = CharacterVoices.hunter;
  AnswerFacts facts(ReviewRating r, {int lapses = 0}) =>
      AnswerFacts(rating: r, lapsesBefore: lapses, stateBefore: CardState.review);

  /// Todas las frases que la voz puede llegar a decir hoy.
  Set<String> reachableIds() => {
        for (final l in v.welcome) l.id,
        for (final r in ReviewRating.values)
          for (var lapses = 0; lapses < 5; lapses++)
            for (final l in v.studyPool(facts(r, lapses: lapses))) l.id,
        for (final r in ReviewRating.values)
          for (var lapses = 0; lapses < 5; lapses++)
            v.contextual(facts(r, lapses: lapses), MentorLines.mecanismo).id,
        v.contextual(facts(ReviewRating.good, lapses: 3), MentorLines.dificilResuelto).id,
        for (final g in GameGrade.values)
          for (final l in v.arenaPool(g)) l.id,
        for (final d in SurvivalDifficulty.values) ...[
          for (final l in v.arenaStart(d)) l.id,
          for (final l in v.arenaStart(d, afterDefeat: true)) l.id,
          for (final victory in [true, false])
            for (final perfect in [true, false]) v.arenaEnd(victory: victory, difficulty: d, perfect: perfect).id,
        ],
        if (v.arenaEndDetail(victory: true) case final l?) l.id,
        for (var before = 0; before <= 14; before++)
          for (var after = 0; after <= 14; after++)
            for (var losses = 0; losses < 4; losses++)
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
        for (final hour in [0, 3, 9, 15, 22, 23])
          for (final finished in [true, false])
            for (final ratings in [
              [0, 0, 5, 5],
              [6, 2, 1, 1],
            ])
              if (v.sessionEnd(
                SessionFacts(answered: 10, ratings: ratings, elapsed: const Duration(minutes: 5)),
                MentorLines.buenCamino.withDetail('Dato de prueba'),
                finished: finished,
                hour: hour,
              ) case final l?)
                l.id,
      };

  group('Identidad', () {
    test('id estable `h`, nombre, cargo, edad, pilar, lema y frase insignia del perfil', () {
      final p = obj(jsonDecode(read('03_PERFIL.json')));
      expect(HunterV61.id, 'h');
      expect(p['id'], HunterV61.id);
      expect(p['nombre'], HunterV61.name);
      expect(p['cargo'], HunterV61.role);
      expect(p['edad'], HunterV61.age);
      expect(p['pilar'], HunterV61.pillar);
      expect(p['arquetipo'], HunterV61.archetype);
      expect(p['lema'], HunterV61.lema);
      expect(p['frase_emblematica_extensa'], HunterV61.fraseEmblematica);
      expect(p['frase_insignia'], HunterV61.fraseEmblematica);
      expect(HunterV61.legendarias[5].text, HunterV61.fraseEmblematica);
      expect(strings(p['codigo_personal']), HunterV61.codigoPersonal);
      // Biografía V6, aprobada.
      expect(p['biografia_propuesta_v6'], HunterV61.biografia);
      expect(obj(p['intensidades_narrativas']), HunterV61.intensidades);
    });
  });

  group('Catálogo literal', () {
    test('198 entradas: 182 sueltas y 16 turnos; 11 por calificación; ids únicos', () {
      expect(HunterV61.lines, hasLength(182));
      expect(HunterV61.escenas.fold<int>(0, (n, s) => n + s.turns.length), 16);
      expect(HunterV61.totalLines, 198);
      final manifest = obj(jsonDecode(read('manifest.json')));
      expect(manifest['total_entradas'], HunterV61.totalLines);
      expect(manifest['entradas_v5_preservadas'], 131);
      expect(manifest['total_adiciones'], 67);
      for (final list in [HunterV61.bien, HunterV61.medio, HunterV61.dificil, HunterV61.muyDificil]) {
        expect(list, hasLength(11));
      }
      final ids = HunterV61.lines.map((l) => l.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.every((id) => id.startsWith('h.v61.')), isTrue);
    });

    test('131 frases tal cual en el texto V5 y 67 en las adiciones aprobadas, sin mezclar', () {
      final v5 = read('01_V5_ORIGINAL.txt');
      final additions = allStrings(jsonDecode(read('07_ADICIONES_V6.1.json'))).toSet();
      final all = [
        ...texts(HunterV61.lines),
        for (final s in HunterV61.escenas)
          for (final t in s.turns) t.text,
      ];
      expect(all.toSet(), hasLength(198), reason: 'sin duplicados');
      final fromV5 = [for (final t in all) if (v5.contains('«$t»')) t];
      final added = [for (final t in all) if (additions.contains(t)) t];
      expect(fromV5, hasLength(131));
      expect(added, hasLength(67));
      expect(fromV5.toSet().intersection(added.toSet()), isEmpty);
      // Las 11 de «Muy difícil» son las de la V5, intactas.
      for (final l in HunterV61.muyDificil) {
        expect(v5, contains('«${l.text}»'), reason: l.id);
      }
      for (final s in HunterV61.escenas) {
        for (final t in s.turns) {
          expect(v5, contains('${t.speaker}\n\n«${t.text}»'), reason: s.id);
        }
      }
    });

    test('coincide con 02_DIALOGOS_V6.1.json categoría por categoría y en orden', () {
      final j = obj(jsonDecode(read('02_DIALOGOS_V6.1.json')));
      expect(j['id'], 'h');
      expect(j['lema'], HunterV61.lema);
      expect(j['frase_emblematica_extensa'], HunterV61.fraseEmblematica);
      expect(texts(HunterV61.bienvenida), strings(j['bienvenida']));
      final cards = obj(j['flashcards']);
      expect(texts(HunterV61.bien), strings(cards['Bien']));
      expect(texts(HunterV61.medio), strings(cards['Medio']));
      expect(texts(HunterV61.dificil), strings(cards['Difícil']));
      expect(texts(HunterV61.muyDificil), strings(cards['Muy difícil']));
      expect({
        for (final e in HunterV61.rachas.entries) '${e.key}': e.value.text,
        'Sesión perfecta': HunterV61.rachaSesionPerfecta.text,
        'Récord personal': HunterV61.rachaRecordPersonal.text,
      }, obj(j['rachas']));
      final arena = obj(j['arena']);
      expect(obj(arena['eventos']), {
        'Entrada a la Arena': HunterV61.arenaEntrada.text,
        'Entrenamiento': HunterV61.arenaEntrenamiento.text,
        'Arena': HunterV61.arenaModoArena.text,
        'Vasallaje': HunterV61.arenaVasallaje.text,
        'Todas las vidas disponibles': HunterV61.arenaTodasLasVidas.text,
        'Primera pérdida de vida': HunterV61.arenaPrimeraPerdida.text,
        'Mitad de las vidas': HunterV61.arenaMitad.text,
        'Última vida': HunterV61.arenaUltimaVida.text,
        'Recuperación de vida': HunterV61.arenaRecuperacion.text,
        'Victoria': HunterV61.arenaVictoria.text,
        'Derrota': HunterV61.arenaDerrota.text,
        'Segunda pérdida de vida': HunterV61.arenaSegundaPerdida.text,
        'Victoria perfecta': HunterV61.arenaVictoriaPerfecta.text,
        'Reintento': HunterV61.arenaReintento.text,
      });
      expect(texts(HunterV61.arenaEspeciales), strings(arena['especiales']));
      final exam = obj(j['examen']);
      expect(texts(HunterV61.examenAntes), strings(exam['antes']));
      expect(obj(exam['resultados']).values.toList(),
          [for (final k in [100, 95, 90, 80, 70, 60, 0]) HunterV61.examenResultados[k]!.text]);
      expect(texts(HunterV61.examenRevision), strings(exam['revision']));
      final ranks = obj(j['rangos']);
      // Mismo orden que los rangos de la app: se asocian por nivel (tier).
      expect(ranks.keys.toList(), RankTable.defaultNames);
      expect(ranks.values.toList(), texts(HunterV61.rangos));
      expect(texts(HunterV61.mentalidad), strings(j['mentalidad_excelencia']));
      expect(texts(HunterV61.arrogancia), strings(j['arrogancia_sarcasmo']));
      expect(texts(HunterV61.frustracion), strings(j['frustracion']));
      expect(texts(HunterV61.legendarias), strings(j['frases_legendarias']));
      expect(obj(j['dificultades_repetidas']), {
        'Segunda aparición': HunterV61.segundaAparicion.text,
        'Tercera aparición': HunterV61.terceraAparicion.text,
        'Dificultad persistente': HunterV61.dificultadPersistente.text,
        'Confusión entre conceptos': HunterV61.confusionConceptos.text,
        'Concepto dominado': HunterV61.conceptoDominado.text,
      });
      expect(obj(j['progreso']), {
        'Misión diaria': HunterV61.misionDiaria.text,
        'Misión completada': HunterV61.misionCompletada.text,
        'Todas las misiones': HunterV61.todasLasMisiones.text,
        'Subida de nivel': HunterV61.subidaDeNivel.text,
        'Nuevo logro': HunterV61.nuevoLogro.text,
        'Mazo completado': HunterV61.mazoCompletado.text,
        'Objetivo semanal completado': HunterV61.objetivoSemanal.text,
        'Regreso después de una pausa': HunterV61.regresoTrasPausa.text,
      });
      expect(obj(j['despedidas']), {
        'Despedida normal': HunterV61.despedidaNormal.text,
        'Sesión completada': HunterV61.sesionCompletada.text,
        'Sesión exigente': HunterV61.sesionExigente.text,
        'Hora de dormir': HunterV61.horaDeDormir.text,
        'Después de una victoria': HunterV61.despuesDeVictoria.text,
        'Después de una sesión difícil': HunterV61.despuesDeSesionDificil.text,
      });
      final scenes = [for (final s in j['interacciones']! as List<Object?>) obj(s)];
      expect([for (final s in scenes) s['titulo']], [for (final s in HunterV61.escenas) s.title]);
      for (var i = 0; i < scenes.length; i++) {
        expect([
          for (final t in scenes[i]['turnos']! as List<Object?>) (obj(t)['hablante'], obj(t)['texto']),
        ], [
          for (final t in HunterV61.escenas[i].turns) (t.speaker, t.text),
        ]);
      }
    });
  });

  group('Calificaciones = dificultad percibida (FSRS sin cambios)', () {
    test('las cuatro calificaciones siguen enviando lo mismo a FSRS', () {
      expect([for (final g in GameGrade.values) g.rating],
          [ReviewRating.again, ReviewRating.hard, ReviewRating.good, ReviewRating.easy]);
      expect([for (final r in ReviewRating.values) r.value], [1, 2, 3, 4]);
    });

    test('cada calificación usa su grupo literal; nunca afirma error ni presupone datos', () {
      List<String> pool(ReviewRating r) => [for (final l in v.studyPool(facts(r))) l.text];
      expect(pool(ReviewRating.easy), texts(HunterV61.bien));
      expect(pool(ReviewRating.hard), texts(HunterV61.dificil));
      // «Medio»: sin las dos que presuponen una duda.
      expect(pool(ReviewRating.good), [
        for (final (i, l) in HunterV61.medio.indexed)
          if (i != 6 && i != 9) l.text,
      ]);
      // «Muy difícil»: solo las que no afirman derrota, fallo o
      // desconocimiento (1, 5, 9 y 11).
      expect(pool(ReviewRating.again), [
        for (final i in [0, 4, 8, 10]) HunterV61.muyDificil[i].text,
      ]);
      expect(pool(ReviewRating.again), contains('Excelente. Ahora tenemos una razón para volver mejor preparados.'));
      expect(pool(ReviewRating.again), isNot(contains('No te castigues por desconocer algo. Ocúpate de aprenderlo.')));
    });

    test('dificultades repetidas con los olvidos reales de FSRS; el dato se conserva', () {
      expect(v.studyPool(facts(ReviewRating.again, lapses: 1)).single.id, HunterV61.segundaAparicion.id);
      expect(v.studyPool(facts(ReviewRating.hard, lapses: 1)).length, 11, reason: 'solo con «Muy difícil»');
      final mech = MentorLines.mecanismo.withDetail('Dato de prueba');
      expect(v.contextual(facts(ReviewRating.again, lapses: 2), mech).id, HunterV61.terceraAparicion.id);
      expect(v.contextual(facts(ReviewRating.again, lapses: 5), mech).id, HunterV61.dificultadPersistente.id);
      expect(v.contextual(facts(ReviewRating.again, lapses: 5), mech).detail, 'Dato de prueba');
      expect(v.contextual(facts(ReviewRating.good, lapses: 3), MentorLines.dificilResuelto).id,
          HunterV61.conceptoDominado.id);
      expect(v.contextual(facts(ReviewRating.good), MentorLines.porque), MentorLines.porque);
    });

    test('el mentor habla igual de seguido: las frases del §17 conservan su pausa', () {
      const always = MentorSettings(frequency: MentorFrequency.always);
      final m = MentorMemory();
      final first = Mentor.onAnswer(facts(ReviewRating.again, lapses: 2), always, m,
          routine: v.studyPool, contextual: v.contextual);
      expect(first!.id, HunterV61.terceraAparicion.id);
      expect(first.detail, isNotNull);
      final second = Mentor.onAnswer(facts(ReviewRating.again, lapses: 2), always, m,
          routine: v.studyPool, contextual: v.contextual);
      expect(texts(HunterV61.muyDificil), contains(second!.text), reason: 'en pausa: frase de rutina');
      // Sin personaje, lo de siempre.
      expect(Mentor.onAnswer(facts(ReviewRating.again, lapses: 2), always, MentorMemory())!.id,
          MentorLines.mecanismo.id);
    });

    test('rota sin repetir la frase anterior cuando hay alternativas', () {
      for (final r in ReviewRating.values) {
        final pool = v.studyPool(facts(r));
        final m = MentorMemory();
        final seen = [for (var i = 0; i < pool.length * 3; i++) m.say(m.pick(pool)).id];
        for (var i = 1; i < seen.length; i++) {
          expect(seen[i], isNot(seen[i - 1]), reason: '$r #$i');
        }
        expect(seen.toSet(), hasLength(pool.length));
      }
    });
  });

  group('Arena', () {
    test('sucesos según los medios corazones reales (Arena: 10)', () {
      CharacterLine? ev(int before, int after, {int losses = 0}) =>
          v.arenaEvent(before: before, after: after, max: 10, lossesBefore: losses);
      expect(ev(10, 9), HunterV61.arenaPrimeraPerdida);
      expect(ev(9, 8, losses: 1), HunterV61.arenaSegundaPerdida);
      expect(ev(8, 7, losses: 2), isNull);
      expect(ev(6, 5, losses: 2), HunterV61.arenaMitad);
      expect(ev(5, 4, losses: 3), HunterV61.arenaEspeciales[3], reason: 'en desventaja');
      expect(ev(4, 2, losses: 3), HunterV61.arenaUltimaVida);
      expect(ev(2, 1, losses: 4), HunterV61.arenaEspeciales[4], reason: 'bajo presión');
      expect(ev(2, 0, losses: 4), isNull, reason: 'la derrota tiene su propia frase');
      expect(ev(6, 8, losses: 2), HunterV61.arenaRecuperacion);
      expect(ev(10, 10), isNull);
    });

    test('inicio por modo, Vasallaje y reintento tras una derrota', () {
      expect(v.arenaStart(SurvivalDifficulty.training), contains(HunterV61.arenaEntrenamiento));
      expect(v.arenaStart(SurvivalDifficulty.arena), contains(HunterV61.arenaModoArena));
      expect(v.arenaStart(SurvivalDifficulty.quell), containsAll([HunterV61.arenaVasallaje, HunterV61.arenaEspeciales[0]]));
      expect(v.arenaStart(SurvivalDifficulty.arena), isNot(contains(HunterV61.arenaVasallaje)));
      expect(v.arenaStart(SurvivalDifficulty.arena, afterDefeat: true), [HunterV61.arenaReintento]);
      expect(v.arenaRetreat, isNull);
    });

    test('fin: derrota, victoria, victoria perfecta en Vasallaje y la de Entrenamiento', () {
      expect(v.arenaEnd(victory: false, difficulty: SurvivalDifficulty.quell, perfect: true), HunterV61.arenaDerrota);
      expect(v.arenaEnd(victory: true, difficulty: SurvivalDifficulty.quell, perfect: true),
          HunterV61.arenaVictoriaPerfecta);
      expect(v.arenaEnd(victory: true, difficulty: SurvivalDifficulty.quell, perfect: false), HunterV61.arenaVictoria);
      expect(v.arenaEnd(victory: true, difficulty: SurvivalDifficulty.arena, perfect: true), HunterV61.arenaVictoria);
      expect(v.arenaEnd(victory: true, difficulty: SurvivalDifficulty.training, perfect: false),
          HunterV61.arenaEspeciales[7]);
      expect(v.arenaEndDetail(victory: true), HunterV61.despuesDeVictoria);
      expect(v.arenaEndDetail(victory: false), isNull);
      expect(v.arenaPool(GameGrade.good).map((l) => l.id), contains(HunterV61.arenaEspeciales[5].id));
      expect(v.arenaPool(GameGrade.veryHard).map((l) => l.id), contains(HunterV61.arenaEspeciales[2].id));
    });

    test('las reglas de corazones no cambian (Entrenamiento 7, Arena 5, Vasallaje 3)', () {
      expect([for (final d in SurvivalDifficulty.values) SurvivalRules.forDifficulty(d).maxHalfHearts], [14, 10, 6]);
    });
  });

  group('Exámenes, rangos, misiones y despedidas', () {
    test('frase según el tramo del resultado', () {
      expect(v.examResult(100), HunterV61.examenResultados[100]);
      expect(v.examResult(99.9), HunterV61.examenResultados[95]);
      expect(v.examResult(95), HunterV61.examenResultados[95]);
      expect(v.examResult(94), HunterV61.examenResultados[90]);
      expect(v.examResult(80), HunterV61.examenResultados[80]);
      expect(v.examResult(79.5), HunterV61.examenResultados[70]);
      expect(v.examResult(60), HunterV61.examenResultados[60]);
      expect(v.examResult(59.9), HunterV61.examenResultados[0]);
    });

    test('detalle: sesión perfecta al 100 %, racha verificada, nada con menos de 60', () {
      expect(v.examDetail(100, 20), HunterV61.rachaSesionPerfecta);
      expect(v.examDetail(85, 2), isNull);
      expect(v.examDetail(85, 12), HunterV61.rachas[10]);
      expect(v.examDetail(85, 30), HunterV61.rachas[30]);
      expect(v.examDetail(85, 60), HunterV61.rachas[50], reason: 'menciona a Alessandro, que ya está');
      expect(v.examDetail(85, 80), HunterV61.rachas[75]);
      expect(v.examDetail(50, 20), isNull);
    });

    test('revisión: solo con errores; nunca la que presupone un mecanismo', () {
      expect(v.examReview(0, 3), isNull);
      final seen = {for (var seed = 0; seed < 20; seed++) v.examReview(2, seed)!.id};
      expect(seen, {for (final l in HunterV61.examenRevision.take(3)) l.id});
    });

    test('rangos por nivel, subida de nivel e hito del nivel máximo', () {
      for (var t = 0; t < 8; t++) {
        expect(v.rank(t), HunterV61.rangos[t]);
      }
      expect(v.rank(8), isNull);
      const custom = RankTable(['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']);
      expect(v.rank(custom.tierFor(55)), HunterV61.rangos[5]);
      expect(v.levelUp(7), HunterV61.subidaDeNivel);
      expect(v.milestone(kMaxLevel - 1), isNull);
      expect(v.milestone(kMaxLevel), HunterV61.legendarias[5]);
    });

    test('misiones: según cuántas están hechas', () {
      expect(v.missions(done: 0, total: 0), isNull);
      expect(v.missions(done: 0, total: 3), HunterV61.misionDiaria);
      expect(v.missions(done: 1, total: 3), HunterV61.misionCompletada);
      expect(v.missions(done: 3, total: 3), HunterV61.todasLasMisiones);
    });

    test('despedida al terminar el estudio (los datos del comentario se conservan)', () {
      final base = MentorLines.excelente.withDetail('92 % de aciertos.');
      MentorLine? end(List<int> ratings, {bool finished = true, int hour = 18, MentorLine? b}) => v.sessionEnd(
            SessionFacts(answered: ratings.fold(0, (a, x) => a + x), ratings: ratings, elapsed: const Duration(minutes: 9)),
            b ?? base,
            finished: finished,
            hour: hour,
          );
      expect(end([0, 1, 4, 5])!.id, HunterV61.sesionCompletada.id);
      expect(end([0, 1, 4, 5])!.detail, '92 % de aciertos.');
      expect(end([0, 1, 4, 5], finished: false)!.id, HunterV61.despedidaNormal.id);
      expect(end([4, 3, 2, 1])!.id, HunterV61.despuesDeSesionDificil.id);
      expect(end([0, 1, 4, 5], hour: 23)!.id, HunterV61.horaDeDormir.id);
      expect(end([0, 1, 4, 5], hour: 2)!.id, HunterV61.horaDeDormir.id);
      expect(
          v.sessionEnd(const SessionFacts(answered: 3, ratings: [0, 0, 1, 2], elapsed: Duration.zero), null,
              finished: true, hour: 12),
          isNull,
          reason: 'sin comentario (mentor apagado), sin despedida');
    });
  });

  group('Lo que queda guardado sin activar', () {
    test('frustración, mentalidad, arrogancia, escenas y las legendarias (salvo el hito) nunca se eligen', () {
      final reachable = reachableIds();
      for (final l in [
        ...HunterV61.frustracion,
        ...HunterV61.mentalidad,
        ...HunterV61.arrogancia,
        for (final (i, l) in HunterV61.legendarias.indexed)
          if (i != 5) l,
        HunterV61.rachaRecordPersonal,
        HunterV61.confusionConceptos,
        HunterV61.mazoCompletado,
        HunterV61.objetivoSemanal,
        HunterV61.regresoTrasPausa,
        HunterV61.sesionExigente,
        HunterV61.arenaEspeciales[6],
        HunterV61.examenRevision[3],
        HunterV61.medio[6],
        HunterV61.medio[9],
        for (final i in [1, 2, 3, 5, 6, 7, 9]) HunterV61.muyDificil[i],
      ]) {
        expect(reachable, isNot(contains(l.id)), reason: '${l.id}: ${l.text}');
      }
      expect(HunterV61.escenas.every((s) => s.member == CastMember.alessandro), isTrue);
    });

    test('cuenta de lo activado', () {
      final reachable = reachableIds();
      final active = HunterV61.lines.where((l) => reachable.contains(l.id)).length;
      // 182 sueltas: 62 sin momento verificable hoy (ver INTEGRACION.md).
      expect(active, 120);
    });
  });

  group('Voces de los personajes', () {
    test('cada acompañante con su voz; los demás, lo de siempre', () {
      expect(CharacterVoices.of('h'), same(CharacterVoices.hunter));
      expect(CharacterVoices.of('adam'), same(CharacterVoices.alessandro));
      // Blair (id `jei`) tiene la suya desde la versión 0.18.5 (blair_test.dart).
      expect(CharacterVoices.of('jei'), same(CharacterVoices.blair));
      expect(CharacterVoices.of('lia'), isNull);
    });

    test('Alessandro conserva sus reglas (con sus menciones de Hunter ya activas)', () {
      const a = CharacterVoices.alessandro;
      expect(a.welcome, AlessandroVoice.welcome);
      expect(a.arenaStart(SurvivalDifficulty.quell, afterDefeat: true), AlessandroVoice.arenaStart(SurvivalDifficulty.quell));
      expect(a.arenaEvent(before: 10, after: 9, max: 10, lossesBefore: 0), AlessandroV3.arenaPrimeraPerdida);
      expect(a.arenaEvent(before: 9, after: 8, max: 10, lossesBefore: 1), isNull);
      expect(a.arenaRetreat, AlessandroVoice.arenaRetreat);
      expect(a.arenaEnd(victory: true, difficulty: SurvivalDifficulty.quell, perfect: true), AlessandroV3.arenaVictoria);
      expect(a.arenaEnd(victory: false, difficulty: SurvivalDifficulty.arena, perfect: false), AlessandroV3.arenaDerrota);
      expect(a.examResult(100), AlessandroV3.examenResultados[100]);
      expect(a.examDetail(100, 20), AlessandroV3.rachaPerfecta);
      expect(a.examDetail(85, 7), AlessandroV3.rachas[5]);
      expect(a.examDetail(50, 7), isNull);
      for (final x in [a.examReview(3, 1), a.achievement, a.levelUp(5), a.milestone(100), a.missions(done: 1, total: 2)]) {
        expect(x, isNull);
      }
      final base = MentorLines.excelente.withDetail('Dato de prueba');
      expect(a.sessionEnd(const SessionFacts(answered: 5, ratings: [0, 0, 2, 3], elapsed: Duration.zero), base,
              finished: true, hour: 23),
          same(base));
      expect(a.contextual(facts(ReviewRating.again, lapses: 3), MentorLines.mecanismo), MentorLines.mecanismo);
      expect(
        [for (final l in a.studyPool(const AnswerFacts(rating: ReviewRating.hard, lapsesBefore: 0, stateBefore: CardState.review, topics: ['Fisiopatología']))) l.id],
        [for (final l in AlessandroVoice.studyPool(ReviewRating.hard, topics: const ['Fisiopatología'])) l.id],
      );
    });
  });
}
