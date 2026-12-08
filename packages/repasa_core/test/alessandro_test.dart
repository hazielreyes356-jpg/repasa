import 'dart:convert';
import 'dart:io';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

/// Alessandro Salvatore V3 (id `adam`): el catálogo es literal y cada frase
/// solo se dice cuando los datos de la app la respaldan.
void main() {
  // Fuente literal del paquete V3 (las pruebas corren en packages/repasa_core).
  const docs = '../../docs/personajes/alessandro';
  String read(String name) => File('$docs/$name').readAsStringSync().replaceAll('\r\n', '\n');
  List<String> texts(Iterable<CharacterLine> ls) => [for (final l in ls) l.text];
  List<String> strings(Object? o) => [for (final x in o! as List<Object?>) x! as String];
  Map<String, Object?> obj(Object? o) => o! as Map<String, Object?>;

  /// Todas las frases que la voz puede llegar a decir hoy.
  List<String> reachableIds() => [
        for (final l in AlessandroVoice.welcome) l.id,
        for (final r in ReviewRating.values)
          for (final l in AlessandroVoice.studyPool(r, topics: const ['Fisiopatología'])) l.id,
        for (final g in GameGrade.values)
          for (final l in AlessandroVoice.arenaPool(g, topics: const ['Fisiopatología'])) l.id,
        for (final d in SurvivalDifficulty.values)
          for (final l in AlessandroVoice.arenaStart(d)) l.id,
        AlessandroVoice.arenaRetreat.id,
        for (final l in AlessandroVoice.examBefore) l.id,
        for (var s = 0; s <= 100; s++) AlessandroVoice.examResult(s.toDouble()).id,
        for (var n = 0; n <= 120; n++)
          if (AlessandroVoice.streak(n) case final l?) l.id,
        for (var t = 0; t < 8; t++)
          if (AlessandroVoice.rank(t) case final l?) l.id,
        AlessandroV3.arenaTodasLasVidas.id,
        AlessandroV3.arenaPrimeraPerdida.id,
        AlessandroV3.arenaMitad.id,
        AlessandroV3.arenaUltimaVida.id,
        AlessandroV3.arenaRecuperacion.id,
        AlessandroV3.arenaVictoria.id,
        AlessandroV3.arenaDerrota.id,
      ];

  group('Identidad', () {
    test('id estable `adam`, nombre, cargo, edad y pilar del V3', () {
      expect(AlessandroV3.id, 'adam');
      expect(AlessandroV3.name, 'Alessandro Salvatore');
      expect(AlessandroV3.role, 'Subcomandante de la Academia');
      expect(AlessandroV3.age, 23);
      expect(AlessandroV3.pillar, 'Resiliencia');
      final perfil = obj(jsonDecode(read('03_PERFIL.json')));
      expect(perfil['id'], AlessandroV3.id);
      expect(perfil['nombre'], AlessandroV3.name);
      expect(perfil['cargo'], AlessandroV3.role);
      expect(perfil['edad'], AlessandroV3.age);
      expect(perfil['pilar'], AlessandroV3.pillar);
      expect(perfil['arquetipo'], AlessandroV3.archetype);
      expect(perfil['frase_insignia'], AlessandroV3.insignia.first.text);
      expect(perfil['frase_legendaria'], AlessandroV3.insignia.last.text);
    });
  });

  group('Catálogo literal', () {
    test('113 frases: 94 sueltas y 19 turnos de escenas; ids únicos', () {
      expect(AlessandroV3.lines, hasLength(94));
      expect(AlessandroV3.escenas.fold<int>(0, (n, s) => n + s.turns.length), 19);
      expect(AlessandroV3.totalLines, 113);
      final manifest = obj(jsonDecode(read('manifest.json')));
      expect(obj(manifest['counts'])['total_lineas'], AlessandroV3.totalLines);
      final ids = AlessandroV3.lines.map((l) => l.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.every((id) => id.startsWith('adam.v3.')), isTrue);
    });

    test('cada frase está tal cual (puntuación y acentos) en el texto original V3', () {
      final original = read('01_V3_ORIGINAL.txt');
      for (final l in AlessandroV3.lines) {
        expect(original, contains('«${l.text}»'), reason: l.id);
      }
      for (final s in AlessandroV3.escenas) {
        expect(original, contains('**Alessandro y ${s.title}**'), reason: s.id);
        expect(original, contains(s.context), reason: s.id);
        for (final t in s.turns) {
          expect(original, contains('**${t.speaker}:** «${t.text}»'), reason: s.id);
        }
      }
    });

    test('coincide con 02_DIALOGOS_V3.json categoría por categoría y en orden', () {
      final j = obj(jsonDecode(read('02_DIALOGOS_V3.json')));
      expect(j['id'], 'adam');
      expect(texts(AlessandroV3.bienvenida), strings(j['bienvenida']));
      final cards = obj(j['flashcards']);
      expect(texts(AlessandroV3.bien), strings(cards['Bien']));
      expect(texts(AlessandroV3.medio), strings(cards['Medio']));
      expect(texts(AlessandroV3.dificil), strings(cards['Difícil']));
      expect(texts(AlessandroV3.muyDificil), strings(cards['Muy difícil']));
      expect({
        for (final e in AlessandroV3.rachas.entries) '${e.key}': e.value.text,
        'Racha perfecta': AlessandroV3.rachaPerfecta.text,
      }, obj(j['rachas']));
      final arena = obj(j['arena']);
      expect(obj(arena['eventos']).values.toList(), [
        AlessandroV3.arenaTodasLasVidas.text,
        AlessandroV3.arenaPrimeraPerdida.text,
        AlessandroV3.arenaMitad.text,
        AlessandroV3.arenaUltimaVida.text,
        AlessandroV3.arenaRecuperacion.text,
        AlessandroV3.arenaVictoria.text,
        AlessandroV3.arenaDerrota.text,
      ]);
      expect(texts(AlessandroV3.arenaAdicionales), strings(arena['adicionales']));
      final exam = obj(j['examen']);
      expect(texts(AlessandroV3.examenAntes), strings(exam['antes']));
      expect(obj(exam['resultados']).values.toList(),
          [for (final k in [100, 90, 80, 70, 60, 0]) AlessandroV3.examenResultados[k]!.text]);
      final ranks = obj(j['rangos']);
      // Mismo orden que los rangos de la app: se asocian por nivel (tier).
      expect(ranks.keys.toList(), RankTable.defaultNames);
      expect(ranks.values.toList(), texts(AlessandroV3.rangos));
      final scenes = obj(j['interacciones']);
      expect(scenes.keys.toList(), [for (final s in AlessandroV3.escenas) s.title]);
      for (final s in AlessandroV3.escenas) {
        final data = obj(scenes[s.title]);
        expect(data['contexto'], s.context);
        expect([
          for (final l in data['lineas']! as List<Object?>) (obj(l)['personaje'], obj(l)['texto']),
        ], [
          for (final t in s.turns) (t.speaker, t.text),
        ]);
      }
      expect(texts(AlessandroV3.frustracion), strings(j['frustracion']));
      expect(texts(AlessandroV3.insignia), strings(j['frases_insignia']));
      expect(obj(j['intensidades_narrativas']), AlessandroV3.intensidades);
    });
  });

  group('Calificaciones = dificultad percibida (FSRS sin cambios)', () {
    test('las cuatro calificaciones siguen enviando lo mismo a FSRS', () {
      expect(GameGrade.veryHard.rating, ReviewRating.again);
      expect(GameGrade.hard.rating, ReviewRating.hard);
      expect(GameGrade.medium.rating, ReviewRating.good);
      expect(GameGrade.good.rating, ReviewRating.easy);
      expect([for (final r in ReviewRating.values) r.value], [1, 2, 3, 4]);
    });

    test('cada calificación usa su grupo literal del V3', () {
      List<String> pool(ReviewRating r) => [for (final l in AlessandroVoice.studyPool(r)) l.text];
      expect(pool(ReviewRating.easy).every(texts(AlessandroV3.bien).contains), isTrue);
      expect(pool(ReviewRating.good).every(texts(AlessandroV3.medio).contains), isTrue);
      expect(pool(ReviewRating.hard).every(texts(AlessandroV3.dificil).contains), isTrue);
      expect(pool(ReviewRating.again).every(texts(AlessandroV3.muyDificil).contains), isTrue);
      for (final r in ReviewRating.values) {
        expect(AlessandroVoice.studyPool(r), isNotEmpty, reason: '$r');
      }
    });

    test('nunca dice «correcto» ni «incorrecto» tras calificar', () {
      final claimIds = {
        for (final l in AlessandroV3.lines)
          if (l.claims.isNotEmpty) l.id,
      };
      expect(claimIds, hasLength(20)); // 2 Bien, 1 Medio, 9 rachas, 7 Muy difícil, 1 Arena
      for (final r in ReviewRating.values) {
        for (final l in AlessandroVoice.studyPool(r, topics: const ['Fisiopatología'])) {
          expect(claimIds, isNot(contains(l.id)), reason: l.id);
          expect(l.text.toLowerCase(), isNot(startsWith('correcto')), reason: l.id);
        }
      }
      for (final g in GameGrade.values) {
        for (final l in AlessandroVoice.arenaPool(g, topics: const ['Fisiopatología'])) {
          expect(claimIds, isNot(contains(l.id)), reason: l.id);
        }
      }
      // Quedan en el catálogo, sin reescribir.
      expect(AlessandroV3.bien[1].text, startsWith('Correcto.'));
      expect(AlessandroV3.muyDificil.first.text, contains('Incorrecta'));
    });

    test('la frase de fisiopatología solo sale si la tarjeta trae esa etiqueta', () {
      final line = AlessandroV3.dificil[1];
      List<String> ids(List<String> tags) =>
          [for (final l in AlessandroVoice.studyPool(ReviewRating.hard, topics: tags)) l.id];
      expect(ids(const []), isNot(contains(line.id)));
      expect(ids(const ['cardiología']), isNot(contains(line.id)));
      expect(ids(const ['Fisiopatología']), contains(line.id));
      expect(ids(const ['fisiopatologia-renal']), contains(line.id));
      expect(ids(const []), hasLength(6));
    });

    test('rota sin repetir la frase anterior (ni las 3 recientes)', () {
      for (final r in ReviewRating.values) {
        final pool = AlessandroVoice.studyPool(r);
        final m = MentorMemory();
        final seen = <String>[];
        for (var i = 0; i < pool.length * 3; i++) {
          seen.add(m.say(m.pick(pool)).id);
        }
        for (var i = 1; i < seen.length; i++) {
          expect(seen[i], isNot(seen[i - 1]), reason: '$r #$i');
        }
        expect(seen.toSet(), hasLength(pool.length), reason: 'usa todo el grupo');
      }
    });
  });

  group('Mentor de estudio', () {
    const always = MentorSettings(frequency: MentorFrequency.always);
    AnswerFacts facts(ReviewRating r, {int lapses = 0}) =>
        AnswerFacts(rating: r, lapsesBefore: lapses, stateBefore: CardState.review);

    test('sin personaje propio: las frases de siempre', () {
      final line = Mentor.onAnswer(facts(ReviewRating.easy), always, MentorMemory());
      expect(MentorLines.poolFor(ReviewRating.easy).map((l) => l.id), contains(line!.id));
    });

    test('con Alessandro: sus frases de rutina; las del §17 y la frecuencia no cambian', () {
      List<MentorLine> routine(AnswerFacts f) => AlessandroVoice.studyPool(f.rating, topics: f.topics);
      final m = MentorMemory();
      final line = Mentor.onAnswer(facts(ReviewRating.again), always, m, routine: routine);
      expect(texts(AlessandroV3.muyDificil), contains(line!.text));
      // Dato real (olvidos de FSRS): manda la frase del §17.
      final hard = Mentor.onAnswer(facts(ReviewRating.again, lapses: 3), always, MentorMemory(), routine: routine);
      expect(hard!.id, MentorLines.mecanismo.id);
      // «Momentos clave»: calla igual que antes.
      final quiet = MentorMemory();
      final said = [
        for (var i = 0; i < 6; i++)
          Mentor.onAnswer(facts(ReviewRating.good), const MentorSettings(), quiet, routine: routine),
      ];
      expect(said.whereType<MentorLine>(), hasLength(6 ~/ Mentor.momentsEvery));
      // Apagado: nada.
      expect(
          Mentor.onAnswer(facts(ReviewRating.good), const MentorSettings(frequency: MentorFrequency.off),
              MentorMemory(), routine: routine),
          isNull);
    });
  });

  group('Arena', () {
    test('sucesos de vidas según los medios corazones reales', () {
      // Arena: 5 vidas = 10 medios corazones.
      CharacterLine? ev(int before, int after, {bool lost = false}) =>
          AlessandroVoice.arenaEvent(before: before, after: after, max: 10, lostBefore: lost);
      expect(ev(10, 9), AlessandroV3.arenaPrimeraPerdida);
      expect(ev(9, 8, lost: true), isNull);
      expect(ev(6, 5, lost: true), AlessandroV3.arenaMitad);
      expect(ev(4, 2, lost: true), AlessandroV3.arenaUltimaVida);
      expect(ev(10, 2), AlessandroV3.arenaUltimaVida); // gana el más grave
      expect(ev(2, 1, lost: true), isNull);
      expect(ev(2, 0, lost: true), isNull); // la derrota tiene su propia frase
      expect(ev(6, 8, lost: true), AlessandroV3.arenaRecuperacion);
      expect(ev(8, 8), isNull);
    });

    test('inicio, Vasallaje y retirada usan sus frases literales', () {
      expect(AlessandroVoice.arenaStart(SurvivalDifficulty.arena), [
        AlessandroV3.arenaTodasLasVidas,
        AlessandroV3.arenaAdicionales[1],
        AlessandroV3.arenaAdicionales[4], // menciona a Hunter (ya está en la app)
      ]);
      expect(AlessandroVoice.arenaStart(SurvivalDifficulty.quell), contains(AlessandroV3.arenaAdicionales[3]));
      expect(AlessandroVoice.arenaStart(SurvivalDifficulty.training), isNot(contains(AlessandroV3.arenaAdicionales[3])));
      expect(AlessandroVoice.arenaRetreat.text, startsWith('¿Retirarnos?'));
    });

    test('las reglas de corazones no cambian (Entrenamiento 7, Arena 5, Vasallaje 3)', () {
      expect(SurvivalRules.forDifficulty(SurvivalDifficulty.training).maxHalfHearts, 14);
      expect(SurvivalRules.forDifficulty(SurvivalDifficulty.arena).maxHalfHearts, 10);
      expect(SurvivalRules.forDifficulty(SurvivalDifficulty.quell).maxHalfHearts, 6);
    });
  });

  group('Exámenes, rachas y rangos', () {
    test('frase según el tramo (la de 100 % menciona a Hunter, que ya está en la app)', () {
      expect(AlessandroVoice.examResult(100), AlessandroV3.examenResultados[100]);
      expect(AlessandroVoice.examResult(95), AlessandroV3.examenResultados[90]);
      expect(AlessandroVoice.examResult(90), AlessandroV3.examenResultados[90]);
      expect(AlessandroVoice.examResult(89.9), AlessandroV3.examenResultados[80]);
      expect(AlessandroVoice.examResult(70), AlessandroV3.examenResultados[70]);
      expect(AlessandroVoice.examResult(60), AlessandroV3.examenResultados[60]);
      expect(AlessandroVoice.examResult(59.9), AlessandroV3.examenResultados[0]);
      expect(AlessandroVoice.examResult(0), AlessandroV3.examenResultados[0]);
    });

    test('racha más larga de aciertos verificados → frase del umbral', () {
      expect(AlessandroVoice.streak(0), isNull);
      expect(AlessandroVoice.streak(2), isNull);
      expect(AlessandroVoice.streak(3), AlessandroV3.rachas[3]);
      expect(AlessandroVoice.streak(7), AlessandroV3.rachas[5]);
      expect(AlessandroVoice.streak(12), AlessandroV3.rachas[10]); // menciona a Hunter
      expect(AlessandroVoice.streak(15), AlessandroV3.rachas[15]);
      expect(AlessandroVoice.streak(20), AlessandroV3.rachas[20]);
      expect(AlessandroVoice.streak(100), AlessandroV3.rachas[100]);
      expect(AlessandroVoice.streak(500), AlessandroV3.rachas[100]);
    });

    test('rangos por nivel del rango (0–7), no por nombre', () {
      for (var t = 0; t < 8; t++) {
        expect(AlessandroVoice.rank(t), t == 3 ? isNull : AlessandroV3.rangos[t], reason: 'tier $t');
      }
      expect(AlessandroVoice.rank(-1), isNull);
      expect(AlessandroVoice.rank(8), isNull);
      // Mismo tier aunque el usuario cambie los nombres.
      const custom = RankTable(['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']);
      expect(custom.tierFor(41), 4);
      expect(AlessandroVoice.rank(custom.tierFor(41)), AlessandroV3.rangos[4]);
    });

    test('antes del examen: 4 de 5 (la de Benjamin queda archivada)', () {
      expect(AlessandroVoice.examBefore, hasLength(4));
      expect(AlessandroVoice.examBefore, isNot(contains(AlessandroV3.examenAntes.first)));
    });
  });

  group('Frases archivadas (sin activar)', () {
    test('las que mencionan a Evelyn, Benjamin o «seis grandes mentes» nunca se eligen; las de Hunter, sí', () {
      final reachable = reachableIds().toSet();
      for (final l in AlessandroV3.lines) {
        if (l.mentions.any((m) => m != CastMember.blair && m != CastMember.hunter)) {
          expect(reachable, isNot(contains(l.id)), reason: l.id);
        }
      }
      // Las cuatro que mencionan a Hunter (activadas el 8 dic 2026).
      final hunter = [for (final l in AlessandroV3.lines) if (l.mentions.contains(CastMember.hunter)) l.id];
      expect(hunter, hasLength(4));
      expect(reachable, containsAll(hunter));
      expect(AlessandroVoice.welcome, hasLength(7));
    });

    test('escenas, frustración, afirmaciones sin verificar e insignias secundarias no se activan', () {
      final reachable = reachableIds().toSet();
      for (final l in [...AlessandroV3.frustracion, ...AlessandroV3.insignia]) {
        expect(reachable, isNot(contains(l.id)), reason: l.id);
      }
      for (final id in [
        for (final l in [...AlessandroV3.bien, ...AlessandroV3.medio, ...AlessandroV3.muyDificil])
          if (l.claims.isNotEmpty) l.id,
        AlessandroV3.arenaAdicionales[5].id,
      ]) {
        expect(reachable, isNot(contains(id)), reason: id);
      }
      expect(AlessandroV3.escenas.map((s) => s.member).toSet(),
          {CastMember.hunter, CastMember.blair, CastMember.evelyn, CastMember.benjamin, CastMember.tyler});
    });
  });
}
