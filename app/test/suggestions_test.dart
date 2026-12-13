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
import 'package:repasa/src/official/suggestion_screens.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa_core/repasa_core.dart';

/// Sugerencias de casos y estadísticas anónimas (Fase 2B, parte 2). Datos
/// que se notan falsos.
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

class FakeCatalog implements OfficialCatalogSource {
  final cases = <String, OfficialCase>{};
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
  Future<void> save(OfficialCase oc) async => cases[oc.id] = oc;

  @override
  Future<void> remove(String id) async => cases.remove(id);

  @override
  Future<void> uploadMedia(String id, Uint8List bytes, String mime) async {}

  @override
  Future<Uint8List?> downloadMedia(String id) async => null;
}

/// Sugerencias en memoria (en lugar de Supabase).
class FakeSuggestions implements CaseSuggestionSource {
  final items = <CaseSuggestion>[];
  List<OfficialQuestionStats> statRows = const [];

  @override
  Future<void> submit(CaseSuggestion s) async => items.insert(0, s);

  @override
  Future<List<CaseSuggestion>> mine() async => [...items];

  @override
  Future<void> withdraw(String id) async => items.removeWhere((s) => s.id == id && s.editable);

  @override
  Future<List<CaseSuggestion>> all() async => [...items];

  @override
  Future<void> review(String id, SuggestionStatus status, String reply) async {
    final i = items.indexWhere((s) => s.id == id);
    final s = items[i];
    items[i] = CaseSuggestion(
      id: s.id,
      kind: s.kind,
      title: s.title,
      body: s.body,
      officialCaseId: s.officialCaseId,
      caseContent: s.caseContent,
      status: status,
      adminReply: reply,
    );
  }

  @override
  Future<List<OfficialQuestionStats>> stats() async => statRows;
}

BankQuestion question(String id, int stage) => BankQuestion(
      id: id,
      stem: 'Pregunta de prueba $id',
      options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de $id')],
      answer: 'C',
      origin: QuestionOrigin.official,
      reviewStatus: QuestionReviewStatus.reviewed,
      caseStage: stage,
      caseOrder: stage,
    );

OfficialCase officialCase() => OfficialCase(
      data: const QuestionCase(id: 'caso-oficial-prueba', title: 'Caso oficial de prueba', description: 'Presentación'),
      questions: [question('q1', 0), question('q2', 0)],
      status: OfficialStatus.published,
      publishedAt: 1,
      createdAt: 1,
      updatedAt: 1,
    );

Widget appWith(RepasaDatabase db, FakeCatalog catalog, FakeSuggestions? suggestions) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        audioOutputEnabledProvider.overrideWithValue(false),
        officialSourceProvider.overrideWithValue(catalog),
        suggestionSourceProvider.overrideWithValue(suggestions),
        officialOwnerProvider.overrideWithValue(() => owner),
      ],
      child: const RepasaApp(),
    );

Future<void> go(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
  await settle(tester);
}

Future<void> wide(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> menu(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Sugerencias'));
  await settle(tester);
  await tester.tap(find.text(item).last);
  await settle(tester);
}

void main() {
  testWidgets('Usuario: sugiere una mejora, pide un caso, ve «Mis sugerencias» y retira una', (tester) async {
    await wide(tester);
    final db = await memoryDb();
    final catalog = FakeCatalog()..cases['caso-oficial-prueba'] = officialCase();
    final sug = FakeSuggestions();
    await tester.pumpWidget(appWith(db, catalog, sug));
    await settle(tester);
    await go(tester, '/evaluacion/distrito');
    await tester.tap(find.byTooltip('Actualizar'));
    await settle(tester);

    // Mejora de un caso oficial: el texto es obligatorio.
    await tester.tap(find.byTooltip('Sugerir una mejora'));
    await settle(tester);
    expect(find.text('Mejora: Caso oficial de prueba'), findsOneWidget);
    await tester.tap(find.text('Enviar'));
    await settle(tester);
    expect(find.text('Cuéntale al administrador qué propones.'), findsOneWidget);
    expect(sug.items, isEmpty);
    await tester.enterText(find.byKey(const Key('suggestion-body')), 'Texto de prueba de la mejora');
    await tester.tap(find.text('Enviar'));
    await settle(tester);
    expect(sug.items.single.kind, SuggestionKind.improve);
    expect(sug.items.single.officialCaseId, 'caso-oficial-prueba');
    expect(sug.items.single.body, 'Texto de prueba de la mejora');

    // Pedir un caso nuevo.
    await menu(tester, 'Pedir un caso nuevo');
    await tester.enterText(find.byKey(const Key('suggestion-title')), 'Pedido de prueba');
    await tester.enterText(find.byKey(const Key('suggestion-body')), 'Texto de prueba del pedido');
    await tester.tap(find.text('Enviar'));
    await settle(tester);
    expect(sug.items.first.kind, SuggestionKind.request);

    // Una ya respondida por el administrador.
    await sug.review(sug.items.last.id, SuggestionStatus.reviewing, 'Respuesta de prueba');

    await menu(tester, 'Mis sugerencias');
    expect(find.text('Pedido de prueba'), findsOneWidget);
    expect(find.text('En revisión'), findsOneWidget);
    expect(find.text('Respuesta: Respuesta de prueba'), findsOneWidget);
    expect(find.byTooltip('Retirar'), findsOneWidget, reason: 'solo se retira la que sigue enviada');
    await tester.tap(find.byTooltip('Retirar'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Retirar'));
    await settle(tester);
    expect(sug.items.single.title, 'Mejora: Caso oficial de prueba');
    expect(find.text('Pedido de prueba'), findsNothing);
    await done(tester);
  });

  testWidgets('Usuario: envía un caso completo de su banco; sin conexión avisa y no envía', (tester) async {
    await wide(tester);
    final db = await memoryDb();
    final local = await db.evaluation.saveCase(const QuestionCase(
      id: '',
      title: 'Caso de prueba del usuario',
      description: 'Presentación de prueba',
      stages: [CaseStage(content: 'Información de prueba de la etapa dos')],
    ));
    await db.evaluation.saveQuestion(question('', 1).copyWith(caseId: () => local.id, origin: QuestionOrigin.manual));
    final sug = FakeSuggestions();
    await tester.pumpWidget(appWith(db, FakeCatalog(), sug));
    await settle(tester);
    await go(tester, '/evaluacion/distrito');
    await menu(tester, 'Enviar un caso completo');
    await tester.tap(find.text('Caso de prueba del usuario').last);
    await settle(tester);
    expect(find.text('Enviar caso completo'), findsOneWidget);
    await tester.tap(find.text('Enviar'));
    await settle(tester);
    final s = sug.items.single;
    expect(s.kind, SuggestionKind.fullCase);
    expect(s.title, 'Caso de prueba del usuario');
    final oc = s.submittedCase(() => 'id-de-prueba')!;
    expect(oc.questions.single.caseStage, 1);
    expect(oc.data.stages.single.content, 'Información de prueba de la etapa dos');
    await done(tester);

    // Sin servidor: mensaje y nada enviado.
    await tester.pumpWidget(appWith(await memoryDb(), FakeCatalog(), null));
    await settle(tester);
    await go(tester, '/evaluacion/distrito');
    await menu(tester, 'Pedir un caso nuevo');
    await tester.enterText(find.byKey(const Key('suggestion-title')), 'Pedido de prueba');
    await tester.enterText(find.byKey(const Key('suggestion-body')), 'Texto de prueba');
    await tester.tap(find.text('Enviar'));
    await settle(tester);
    expect(find.text(offlineSuggestions), findsOneWidget);
    await done(tester);
  });

  testWidgets('Administrador: acepta un caso completo (entra a su banco como borrador) y ve estadísticas',
      (tester) async {
    await wide(tester);
    final db = await memoryDb();
    final catalog = FakeCatalog()
      ..admin = true
      ..cases['caso-oficial-prueba'] = officialCase();
    final sent = officialCase();
    final sug = FakeSuggestions()
      ..items.add(CaseSuggestion.fullCase(
        id: 'sugerencia-1',
        oc: OfficialCase(
          data: const QuestionCase(id: 'x', title: 'Caso enviado de prueba', description: 'Presentación'),
          questions: sent.questions,
        ),
        body: 'Nota de prueba',
      ))
      ..statRows = const [
        OfficialQuestionStats(
          officialQuestionId: 'q1',
          enough: true,
          people: 6,
          answers: 8,
          correct: 6,
          topWrongKey: 'B',
          topWrongCount: 2,
        ),
        OfficialQuestionStats(officialQuestionId: 'q2', enough: false),
      ];
    await tester.pumpWidget(appWith(db, catalog, sug));
    await settle(tester);
    await go(tester, '/evaluacion/distrito/admin');
    await tester.tap(find.byTooltip('Sugerencias de usuarios'));
    await settle(tester);
    expect(find.text('Caso enviado de prueba'), findsOneWidget);
    await tester.tap(find.text('Caso enviado de prueba'));
    await settle(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Aceptada').last);
    await settle(tester);
    await tester.tap(find.text('Copiar el caso a mi banco como borrador'));
    await tester.enterText(find.byKey(const Key('suggestion-reply')), 'Respuesta de prueba');
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(sug.items.single.status, SuggestionStatus.accepted);
    expect(sug.items.single.adminReply, 'Respuesta de prueba');
    final mine = [for (final x in await db.evaluation.cases()) if (x.title == 'Caso enviado de prueba') x];
    expect(mine, hasLength(1));
    expect(mine.single.isOfficial, isFalse, reason: 'entra como caso editable del banco');
    expect(catalog.cases, hasLength(1), reason: 'nada se publica solo');

    await go(tester, '/evaluacion/distrito/admin/estadisticas');
    expect(find.textContaining('6 personas · 8 respuestas · 75 % de aciertos'), findsOneWidget);
    expect(find.textContaining('Incorrecta más elegida: B) Opción B de q1 (2)'), findsOneWidget);
    expect(find.text('Menos de 5 personas: aún sin números.'), findsOneWidget);
    await done(tester);
  });

  testWidgets('Un usuario común no entra a la bandeja ni a las estadísticas', (tester) async {
    await wide(tester);
    final db = await memoryDb();
    await tester.pumpWidget(appWith(db, FakeCatalog(), FakeSuggestions()));
    await settle(tester);
    await go(tester, '/evaluacion/distrito/admin/sugerencias');
    expect(find.text('Solo para el administrador'), findsOneWidget);
    await go(tester, '/evaluacion/distrito/admin/estadisticas');
    expect(find.text('Solo para el administrador'), findsOneWidget);
    await done(tester);
  });
}
