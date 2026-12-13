import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/official/official_providers.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

/// Casos del Distrito (Fase 2B, parte 1): recibir, ocultar, ver sin editar,
/// publicar desde el banco y examen por etapas. Datos que se notan falsos.
const owner = 'usuario-de-prueba';

Future<RepasaDatabase> memoryDb() async {
  final drift = AppDriftDatabase(NativeDatabase.memory());
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Catálogo en memoria (en lugar de Supabase).
class FakeCatalog implements OfficialCatalogSource {
  final cases = <String, OfficialCase>{};
  final media = <String, Uint8List>{};
  bool admin = false;

  @override
  Future<bool> isAdmin() async => admin;

  @override
  Future<Map<String, int>> publishedIndex() async => {
        for (final c in cases.values)
          if (c.status == OfficialStatus.published) c.id: c.revision,
      };

  @override
  Future<List<OfficialCase>> fetch(Set<String> ids) async => [
        for (final id in ids)
          if (cases[id] case final OfficialCase c) c,
      ];

  @override
  Future<List<OfficialCase>> all() async => cases.values.toList();

  @override
  Future<void> save(OfficialCase oc) async => cases[oc.id] = OfficialCase.fromRow(oc.toRow())!;

  @override
  Future<void> remove(String id) async => cases.remove(id);

  @override
  Future<void> uploadMedia(String id, Uint8List bytes, String mime) async => media[id] = bytes;

  @override
  Future<Uint8List?> downloadMedia(String id) async => media[id];
}

BankQuestion question(String id, int stage) => BankQuestion(
      id: id,
      stem: 'Pregunta de prueba $id',
      options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de $id')],
      answer: 'C',
      references: const [QuestionReference(text: 'Referencia de prueba')],
      origin: QuestionOrigin.official,
      reviewStatus: QuestionReviewStatus.reviewed,
      caseStage: stage,
      caseOrder: stage,
    );

OfficialCase stagedCase() => OfficialCase(
      data: const QuestionCase(
        id: 'caso-oficial-prueba',
        title: 'Caso oficial de prueba',
        description: 'Presentación de prueba',
        stages: [CaseStage(title: 'Estudios', content: 'Resultados de prueba de la etapa dos')],
      ),
      questions: [question('q1', 0), question('q2', 1)],
      status: OfficialStatus.published,
      revision: 1,
      createdAt: 1,
      updatedAt: 1,
    );

Widget appWith(RepasaDatabase db, FakeCatalog source) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        audioOutputEnabledProvider.overrideWithValue(false),
        officialSourceProvider.overrideWithValue(source),
        officialOwnerProvider.overrideWithValue(() => owner),
      ],
      child: const RepasaApp(),
    );

Future<void> go(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
  await settle(tester);
}

void main() {
  testWidgets('Casos del Distrito: actualizar, ocultar y verlos sin poder editarlos', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final source = FakeCatalog()..cases['caso-oficial-prueba'] = stagedCase();
    await tester.pumpWidget(appWith(db, source));
    await settle(tester);
    await go(tester, '/evaluacion/distrito');
    expect(find.text('Aún no tienes casos del Distrito'), findsOneWidget);
    expect(find.text('Administrar casos oficiales'), findsNothing, reason: 'no es administrador');

    await tester.tap(find.byTooltip('Actualizar'));
    await settle(tester);
    expect(find.text('Caso oficial de prueba'), findsOneWidget);
    expect(find.text('2 preguntas · 2 etapas'), findsOneWidget);

    // Ocultarlo de los exámenes (no borra nada).
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect((await db.officialCases.copies()).single.hidden, isTrue);
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect((await db.officialCases.copies()).single.hidden, isFalse);

    // Abrirlo: se lee, pero no se edita ni se borra.
    await tester.tap(find.text('Caso oficial de prueba'));
    await settle(tester);
    expect(find.text(EvaluationRepository.officialReadOnly), findsOneWidget);
    expect(find.text('Resultados de prueba de la etapa dos'), findsOneWidget);
    expect(find.text('Guardar caso'), findsNothing);
    expect(find.byTooltip('Borrar'), findsNothing);
    expect(find.text('Agregar etapa'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Examen con un caso por etapas: «Continuar el caso» revela la etapa y fija la anterior',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await db.officialCases.apply([stagedCase()], ownerKey: owner);
    final ev = db.evaluation;
    final config = EvalMode.cases.defaults.copyWith(count: 10);
    final pool = await ev.candidates(config);
    final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
    final s = await ev.start(name: 'Examen de prueba', config: config, items: plan.items);

    await tester.pumpWidget(appWith(db, FakeCatalog()));
    await settle(tester);
    await go(tester, '/evaluacion/examen/${s.id}');
    expect(find.textContaining('Pregunta de prueba q1', findRichText: true), findsOneWidget);
    expect(find.textContaining('Resultados de prueba de la etapa dos', findRichText: true), findsNothing);
    expect(find.text('Continuar el caso'), findsOneWidget);
    expect(find.text('Siguiente'), findsNothing);

    await tester.tap(find.text('Continuar el caso'));
    await settle(tester);
    expect(find.textContaining('en blanco', findRichText: true), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Continuar'));
    await settle(tester);
    expect(find.textContaining('Pregunta de prueba q2', findRichText: true), findsOneWidget);
    expect(find.textContaining('Resultados de prueba de la etapa dos', findRichText: true), findsOneWidget);

    // La etapa anterior queda fija.
    final back = find.text('Anterior');
    if (back.evaluate().isNotEmpty) {
      await tester.tap(back);
      await settle(tester);
      expect(find.text('Esta etapa del caso ya pasó: su respuesta queda como estaba.'), findsOneWidget);
    }
    final answers = await ev.answers(s.id);
    final gate = CaseStageGate.of(answers);
    expect([for (final a in answers) gate.frozen(a)], [true, false]);
    expect([for (final a in answers) gate.hidden(a)], [false, false]);
    expect((await db.executor.select('SELECT COUNT(*) AS n FROM review_logs')).first['n'], 0,
        reason: 'los exámenes no tocan FSRS');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Administrador: publica un caso de su banco y lo recibe como los usuarios', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final ev = db.evaluation;
    final local = await ev.saveCase(const QuestionCase(
      id: '',
      title: 'Caso de prueba del banco',
      description: 'Presentación de prueba',
      stages: [CaseStage(content: 'Información de prueba de la etapa dos')],
    ));
    await ev.saveQuestion(question('', 1).copyWith(caseId: () => local.id, origin: QuestionOrigin.manual));
    final source = FakeCatalog()..admin = true;
    await tester.pumpWidget(appWith(db, source));
    await settle(tester);
    await go(tester, '/evaluacion/distrito');
    expect(find.text('Administrar casos oficiales'), findsOneWidget);
    await tester.tap(find.text('Administrar casos oficiales'));
    await settle(tester);
    expect(find.text('El catálogo está vacío'), findsOneWidget);

    await tester.tap(find.text('Publicar un caso de mi banco'));
    await settle(tester);
    await tester.tap(find.text('Caso de prueba del banco').last);
    await settle(tester);
    expect(find.text('Publicar caso oficial'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Publicar'));
    await settle(tester);

    expect(source.cases.values.single.status, OfficialStatus.published);
    expect(source.cases.values.single.questions.single.caseStage, 1);
    expect((await db.officialCases.links()).values.single, local.id);
    expect(find.textContaining('Publicado · versión 1'), findsOneWidget);
    // El administrador también recibe su copia de solo lectura.
    expect((await db.officialCases.copies()).single.data.title, 'Caso de prueba del banco');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
