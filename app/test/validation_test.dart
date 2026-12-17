import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

/// Entrega 8 · validación de la app:
/// - cada recurso declarado en pubspec.yaml existe, se carga y tiene el
///   formato que dice su extensión (audio, imágenes, fuentes, casos);
/// - todas las pantallas abren sin errores en un teléfono y en escritorio.
void main() {
  group('Recursos declarados', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    /// Entradas de `flutter: assets:` y de las fuentes en pubspec.yaml.
    List<String> declared() {
      final lines = File('pubspec.yaml').readAsLinesSync();
      final out = <String>[];
      var inAssets = false;
      for (final l in lines) {
        final t = l.trim();
        if (l.startsWith('  assets:')) {
          inAssets = true;
          continue;
        }
        if (inAssets && l.startsWith('  ') && !l.startsWith('    ')) inAssets = false;
        if (inAssets && t.startsWith('- ')) out.add(t.substring(2).trim());
        if (t.startsWith('- asset: ')) out.add(t.substring('- asset: '.length).trim());
      }
      return out;
    }

    bool starts(Uint8List b, List<int> sig, [int at = 0]) {
      if (b.length < at + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (b[at + i] != sig[i]) return false;
      }
      return true;
    }

    /// Comprueba la firma del archivo según su extensión.
    String? formatProblem(String key, Uint8List b) {
      final ext = key.split('.').last.toLowerCase();
      if (b.isEmpty) return 'está vacío';
      switch (ext) {
        case 'mp3':
          final ok = starts(b, ascii.encode('ID3')) || (b.length > 1 && b[0] == 0xFF && (b[1] & 0xE0) == 0xE0);
          return ok ? null : 'no parece MP3';
        case 'wav':
          return starts(b, ascii.encode('RIFF')) && starts(b, ascii.encode('WAVE'), 8) ? null : 'no parece WAV';
        case 'webp':
          return starts(b, ascii.encode('RIFF')) && starts(b, ascii.encode('WEBP'), 8) ? null : 'no parece WebP';
        case 'png':
          return starts(b, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) ? null : 'no parece PNG';
        case 'gif':
          return starts(b, ascii.encode('GIF87a')) || starts(b, ascii.encode('GIF89a')) ? null : 'no parece GIF';
        case 'ttf' || 'otf':
          return starts(b, [0, 1, 0, 0]) || starts(b, ascii.encode('OTTO')) || starts(b, ascii.encode('true'))
              ? null
              : 'no parece una fuente';
        case 'json':
          try {
            jsonDecode(utf8.decode(b));
            return null;
          } on FormatException {
            return 'JSON inválido';
          }
        case 'txt':
          return null;
        default:
          return 'extensión no comprobada';
      }
    }

    test('cada recurso existe, se carga y tiene un formato válido', () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final all = manifest.listAssets();
      final problems = <String>[];
      final entries = declared();
      expect(entries, isNotEmpty);
      for (final entry in entries) {
        final keys = entry.endsWith('/') ? [for (final k in all) if (k.startsWith(entry)) k] : [entry];
        if (keys.isEmpty) problems.add('$entry: la carpeta no tiene archivos');
        for (final k in keys) {
          try {
            final data = await rootBundle.load(k);
            final problem = formatProblem(k, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
            if (problem != null) problems.add('$k: $problem');
          } on Object catch (e) {
            problems.add('$k: no se pudo cargar ($e)');
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('el paquete de casos clínicos se valida sin problemas', () async {
      final pack = ClinicalPack.parse(await rootBundle.loadString('assets/clinical/casos_base.json'));
      expect(pack.problems, isEmpty);
      expect(pack.cases, isNotEmpty);
    });
  });

  group('Navegación', () {
    const routes = [
      '/',
      '/mazos',
      '/examenes',
      '/explorar',
      '/estadisticas',
      '/recompensas',
      '/personajes',
      '/musica',
      '/ajustes',
      '/ajustes/personalizacion',
      '/supervivencia',
      '/nota/nueva',
      '/simulador',
      '/campamento',
      '/campana',
      '/mapa',
      '/errores',
      '/recuperar',
      '/analisis',
      '/mentor',
      '/importar',
      '/cuenta',
      '/importar/paquete',
      '/estudiar',
      '/evaluacion',
      '/evaluacion/nuevo?modo=exam_simulation',
      '/evaluacion/nuevo?modo=exam_enarm_style',
      '/evaluacion/historial',
      '/evaluacion/informe',
      '/evaluacion/errores',
      '/evaluacion/archivo',
      '/evaluacion/pregunta/nueva',
      '/evaluacion/casos',
      '/evaluacion/caso/nuevo',
      '/evaluacion/distrito',
      '/evaluacion/distrito/admin',
      '/evaluacion/importar',
    ];

    Future<RepasaDatabase> seeded() async {
      final db = await RepasaDatabase.open(DriftSqlExecutor(AppDriftDatabase(NativeDatabase.memory())));
      final sched = RepasaScheduler(const StudyPreferences().scheduler);
      final deck = await db.decks.create(name: 'Cardiología');
      final sub = await db.decks.create(name: 'Arritmias', parentId: deck.id);
      for (var i = 0; i < 4; i++) {
        final r = await db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {'front': 'Pregunta $i', 'back': 'Respuesta $i'},
          deckId: i.isEven ? deck.id : sub.id,
          tags: ['cardio'],
        );
        final id = (await db.cards.forNote(r.note.id)).single.id;
        if (i < 2) {
          await db.reviews.answer(cardId: id, rating: i == 0 ? ReviewRating.again : ReviewRating.good, scheduler: sched);
        }
      }
      final when = DateTime.now().add(const Duration(days: 6));
      await db.exams.save(Exam(
        id: '',
        subject: 'Final de cardiología',
        date: DateTime.utc(when.year, when.month, when.day),
        deckIds: [deck.id],
      ));
      // Centro de Evaluación: un caso, preguntas de prueba, un examen
      // terminado y otro abierto.
      final ev = db.evaluation;
      final caso = await ev.saveCase(const QuestionCase(id: '', title: 'Caso de prueba 1', description: 'Texto de prueba'));
      for (var i = 1; i <= 3; i++) {
        await ev.saveQuestion(BankQuestion(
          id: '',
          caseId: i == 1 ? caso.id : null,
          deckId: deck.id,
          stem: 'Pregunta de prueba con un enunciado bastante largo para comprobar el ajuste de línea $i',
          options: [
            for (final k in ['A', 'B', 'C', 'D'])
              QuestionOption(k, 'Opción $k de prueba $i con un texto largo que tiene que ajustarse al ancho'),
          ],
          answer: 'C',
          explanation: 'Explicación de prueba',
          specialty: 'Especialidad de prueba',
          topic: 'Tema de prueba $i',
          tags: ['etiqueta-de-prueba'],
        ));
      }
      final config = EvalMode.simulation.defaults.copyWith(count: 3);
      Future<EvalSession> start(String name) async {
        final pool = await ev.candidates(config);
        final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
        return ev.start(name: name, config: config, items: plan.items);
      }

      final done = await start('Examen de prueba terminado');
      await ev.select(done.id, 0, 'C', confidence: EvalConfidence.sure);
      await ev.select(done.id, 1, 'A', confidence: EvalConfidence.certain);
      await ev.submit(done.id);
      await start('Examen de prueba abierto');
      return db;
    }

    /// Rutas con identificadores de los datos sembrados.
    Future<List<String>> dynamicRoutes(RepasaDatabase db) async {
      final ev = db.evaluation;
      final done = (await ev.history()).first.id;
      final open = (await ev.openSessions()).first.id;
      final question = (await ev.questions(const QuestionQuery())).first.id;
      final caso = (await ev.cases()).first.id;
      return [
        '/evaluacion/resultado/$done',
        '/evaluacion/convertir?sesion=$done',
        '/evaluacion/pregunta/$question',
        '/evaluacion/caso/$caso',
        '/evaluacion/examen/$open',
      ];
    }

    for (final (name, size) in const [('teléfono', Size(390, 844)), ('escritorio', Size(1280, 800))]) {
      testWidgets('todas las pantallas abren sin errores en $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final db = await seeded();
        final extra = await dynamicRoutes(db);
        final errors = <String>[];
        var current = '/';
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          // Archivo y línea del widget que causó el error, para corregirlo
          // (rutas de Linux y de Windows). El detalle completo va al registro.
          final where =
              RegExp(r'(?:lib|package:repasa)/src/[\w/]+\.dart:\d+:\d+').firstMatch(details.toString())?.group(0);
          errors.add('$current: ${details.exceptionAsString().split('\n').first}${where == null ? '' : ' ($where)'}');
          stdout.writeln('Error en $current:\n$details');
        };
        try {
          await tester.pumpWidget(ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              audioOutputEnabledProvider.overrideWithValue(false),
            ],
            child: const RepasaApp(),
          ));
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
          for (final r in [...routes, ...extra]) {
            current = r;
            router.go(r);
            for (var i = 0; i < 20; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            final e = tester.takeException();
            if (e != null) {
              errors.add('$r: $e');
              stdout.writeln('Error en $r: $e${e is Error ? '\n${e.stackTrace}' : ''}');
            }
          }
          current = 'salida';
          router.go('/');
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 5));
        } finally {
          FlutterError.onError = previous;
        }
        expect(errors, isEmpty, reason: errors.join('\n'));
      });
    }
  });

  group('Estudiar sin gamificación', () {
    for (final game in [true, false]) {
      testWidgets(game ? 'con elementos de juego: el resumen muestra la XP' : 'sin elementos de juego: FSRS igual, sin XP',
          (tester) async {
        tester.view.physicalSize = const Size(1400, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final db = await RepasaDatabase.open(DriftSqlExecutor(AppDriftDatabase(NativeDatabase.memory())));
        await db.settings.savePersonalization(PersonalizationPreferences(showGameElements: game));
        final deck = await db.decks.create(name: 'Farmacología');
        final r = await db.notes.create(
          noteTypeId: BuiltinNoteTypes.basicId,
          fields: {'front': 'Pregunta', 'back': 'Respuesta'},
          deckId: deck.id,
        );
        final cardId = (await db.cards.forNote(r.note.id)).single.id;
        await tester.pumpWidget(ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
          child: const RepasaApp(),
        ));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.byTooltip('Estudiar Farmacología'));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.textContaining('Mostrar respuesta'));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.textContaining('Sesión terminada'), findsOneWidget);
        // FSRS programó la tarjeta en ambos casos.
        expect((await db.cards.byId(cardId))!.schedule.state, CardState.review);
        expect(find.text('Experiencia'), game ? findsOneWidget : findsNothing);
        if (!game) expect(find.textContaining('XP'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  });
}

