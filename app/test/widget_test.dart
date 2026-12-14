import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa/src/app.dart';
import 'package:repasa/src/data/drift_executor.dart';
import 'package:repasa/src/district/district_theme.dart';
import 'package:repasa/src/district/motion.dart';
import 'package:repasa/src/evaluation/exam_results_screen.dart';
import 'package:repasa/src/learning/recovery_screen.dart';
import 'package:repasa/src/music/music_controller.dart';
import 'package:repasa/src/screens/package_import_screen.dart';
import 'package:repasa/src/state/providers.dart';
import 'package:repasa/src/sync/account_lock.dart';
import 'package:repasa/src/sync/sync_controller.dart';
import 'package:repasa/src/theme/app_theme.dart';
import 'package:repasa/src/widgets/markup_view.dart';
import 'package:repasa/src/widgets/media_sync_badge.dart';
import 'package:repasa/src/world/graphics_panel.dart';
import 'package:repasa_core/repasa_core.dart';

Future<RepasaDatabase> memoryDb() async {
  final drift = AppDriftDatabase(NativeDatabase.memory());
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

/// La pantalla de estudio tiene un cronómetro periódico, así que no se puede
/// usar pumpAndSettle: se avanza el tiempo en pasos fijos.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('MarkupView oculta el cloze activo en el frente y lo muestra al reverso',
      (tester) async {
    const text = 'Agente: {{c1::E. coli::bacteria}} y {{c2::IVU}}';
    // Texto VISIBLE (sin las etiquetas para lectores de pantalla, que el
    // hueco del cloze sí tiene: «espacio en blanco, pista: …»).
    String visible() => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => r.text.toPlainText(includeSemanticsLabels: false))
        .join(' ');

    await tester.pumpWidget(wrap(const MarkupView(text, cloze: ClozeRender(active: 1, revealed: false))));
    expect(visible(), contains('[bacteria]'));
    expect(visible(), isNot(contains('E. coli')));
    expect(visible(), contains('IVU'));

    await tester.pumpWidget(wrap(const MarkupView(text, cloze: ClozeRender(active: 1, revealed: true))));
    expect(visible(), contains('E. coli'));
    expect(visible(), isNot(contains('[bacteria]')));
  });

  testWidgets('flujo completo: mazo → tarjeta → estudiar → calificar → programada', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Microbiología');
    final res = await db.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {
        'front': '¿Microorganismo más frecuente en IVU comunitaria no complicada?',
        'back': '*Escherichia coli*',
        'explanation': 'Agente etiológico predominante.',
      },
      deckId: deck.id,
    );
    final cardId = (await db.cards.forNote(res.note.id)).single.id;

    await tester.pumpWidget(ProviderScope(
      // Sin complemento nativo de audio en las pruebas.
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    expect(find.text('Microbiología'), findsWidgets);

    // Abrir la sesión de estudio desde el botón del mazo.
    await tester.tap(find.byTooltip('Estudiar Microbiología'));
    await settle(tester);
    expect(find.textContaining('IVU comunitaria', findRichText: true), findsOneWidget);
    expect(find.textContaining('Escherichia', findRichText: true), findsNothing);

    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    expect(find.textContaining('Escherichia coli', findRichText: true), findsOneWidget);
    expect(find.textContaining('Agente etiológico', findRichText: true), findsOneWidget);

    // "Bien" del juego = "Fácil" de FSRS (misma calificación que antes).
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
    await settle(tester);
    expect(find.textContaining('Sesión terminada'), findsOneWidget);

    final card = await db.cards.byId(cardId);
    expect(card!.schedule.state, CardState.review);
    expect(card.schedule.due.isAfter(DateTime.now().toUtc()), isTrue);
    expect(await db.reviews.logsForCard(cardId), hasLength(1));

    // Seguir estudiando: práctica libre sin cambiar el intervalo.
    expect(find.text('¿Quieres seguir estudiando?'), findsOneWidget);
    final practice = find.byKey(const Key('extra-practice-1'));
    await tester.ensureVisible(practice);
    await tester.tap(practice);
    await settle(tester);
    expect(find.textContaining('IVU comunitaria', findRichText: true), findsOneWidget);
    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
    await settle(tester);
    expect(find.textContaining('Sesión terminada'), findsOneWidget);
    final after = await db.cards.byId(cardId);
    expect(after!.schedule.dueMs, card.schedule.dueMs);
    final logs = await db.reviews.logsForCard(cardId);
    expect(logs, hasLength(2));
    expect(logs.last.kind, ReviewKind.cram);

    // Desmontar para cancelar temporizadores de la sesión.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  survivalTests();
  districtTests();
  companionLookTests();
  examTests();
  errorsBossTests();
  mapTests();
  worldTests();
  clinicalTests();
  mentorTests();
  analysisTests();
  evaluationTests();
  accountAndMediaTests();
  packageTests();
  insightsTests();
  examRewardTests();
  richTextTests();
}

void survivalTests() {
  testWidgets('supervivencia: selector con 3 modos (Arena por defecto) y partida con corazones', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Farmacología');
    final cardIds = <String>[];
    for (final q in ['¿Antídoto del paracetamol?', '¿Antídoto de la heparina?']) {
      final res = await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': q, 'back': 'Respuesta'},
        deckId: deck.id,
      );
      cardIds.addAll((await db.cards.forNote(res.note.id)).map((c) => c.id));
    }
    expect((await db.survival.preferences()).difficulty, SurvivalDifficulty.arena);

    await tester.pumpWidget(ProviderScope(
      // Sin complemento nativo de audio en las pruebas.
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);

    // Encabezado cinematográfico: botones reales del panel.
    expect(find.text('ESTUDIAR AHORA'), findsOneWidget);
    await tester.tap(find.text('MODO SUPERVIVENCIA'));
    await settle(tester);
    expect(find.text('Elige tu dificultad'), findsOneWidget);
    // Las tarjetas de modo muestran el nombre en mayúsculas.
    for (final name in ['ENTRENAMIENTO', 'ARENA', 'VASALLAJE']) {
      expect(find.text(name), findsWidgets);
    }
    expect(find.text('Modo activo'), findsOneWidget);
    expect(find.textContaining('Entrar · modo Arena (5 ♥)'), findsOneWidget);

    await tester.tap(find.textContaining('Entrar · modo Arena'));
    await settle(tester);
    expect(find.text('Modo Arena'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('5 de 5 corazones')), findsOneWidget);

    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.byTooltip('Bien (tecla 4)'));
    await settle(tester);
    // La acompañante de fábrica es Blair (id `jei`): su reacción literal.
    final arenaPool = {for (final l in BlairVoice.arenaPool(GameGrade.good)) l.text};
    expect(arenaPool.where((t) => find.text(t).evaluate().isNotEmpty), hasLength(1));
    expect(find.text('¡Lo has hecho excelente!'), findsNothing);
    expect(find.textContaining('+15 XP'), findsOneWidget); // 10 × 1,5

    // La respuesta se registró en FSRS como "Fácil", igual que en el estudio normal.
    final logs = [for (final id in cardIds) ...await db.reviews.logsForCard(id)];
    expect(logs.single.rating, ReviewRating.easy);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}

void districtTests() {
  testWidgets('Academia del Distrito: secciones, música y personalización persistente', (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    expect(find.text('REPASA'), findsOneWidget);
    expect(find.text('ACADEMIA DEL DISTRITO'), findsOneWidget);

    // Navegar por las secciones nuevas del menú lateral.
    await tester.tap(find.text('Progreso').first);
    await settle(tester);
    expect(find.text('Misiones de hoy'), findsWidgets);
    expect(find.text('Atributos académicos'), findsOneWidget);
    expect(find.text('Datos insuficientes'), findsWidgets);
    expect(find.text('Aprendiz'), findsWidgets);
    await tester.tap(find.text('Personajes').first);
    await settle(tester);
    expect(find.text('Blair Danforth'), findsWidgets);
    expect(find.text('Hunter Cross'), findsWidgets);
    expect(find.text('Lía'), findsNothing);
    expect(find.text('Teo'), findsNothing);
    expect(find.text('Mara'), findsNothing);
    expect(find.text('Comandante de la Academia'), findsWidgets);
    expect(find.text('Líder Supremo de la Academia del Distrito'), findsWidgets);
    expect(find.text('Alessandro Salvatore'), findsWidgets);
    expect(find.text('Subcomandante de la Academia'), findsWidgets);

    // Música: las pistas Lo-fi originales están en la biblioteca y se elige una.
    await tester.tap(find.text('Música').first);
    await settle(tester);
    await tester.tap(find.text('Lo-fi'));
    await settle(tester);
    expect(find.text('Brasas en la ventana'), findsWidgets);
    await tester.tap(find.text('Guardia nocturna').first);
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect((await db.settings.music()).lastTrackId, 'builtin:lofi-05');

    // Personalización: cambiar el tema se guarda solo y sobrevive a un reinicio.
    await tester.tap(find.text('Ajustes').first);
    await settle(tester);
    await tester.tap(find.text('Personalización — Tu distrito, tu historia'));
    await settle(tester);
    await tester.tap(find.text('Clásico'));
    await settle(tester);
    expect((await db.settings.personalization()).visualTheme, VisualTheme.classic);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}

void companionLookTests() {
  testWidgets('Personajes: imagen y nombre propios de un acompañante, y volver al original',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    // PNG válido de 1×1 píxeles.
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');
    final m = await db.media.addImage(png, fileName: 'teo.png');
    await db.settings.savePersonalization(const PersonalizationPreferences(companion: 'jei')
        .withCompanionLook('jei', CompanionLook(imageId: m.id, name: 'Comandante Blair')));
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    await tester.tap(find.text('Personajes').first);
    await settle(tester);
    // El nombre propio sustituye al original y se ve la imagen.
    expect(find.text('Comandante Blair'), findsWidgets);
    expect(find.text('Hunter Cross'), findsWidgets);
    expect(find.byType(Image), findsWidgets);
    // El expediente del acompañante actual (Blair) tiene su botón «Personalizar».
    final edit = find.text('Personalizar');
    expect(edit, findsOneWidget);

    // El editor permite volver al dibujo y al nombre originales.
    await tester.ensureVisible(edit.first);
    await tester.tap(edit.first);
    await settle(tester);
    expect(find.text('Personalizar a Blair Danforth'), findsOneWidget);
    expect(find.text('Usar el dibujo original'), findsOneWidget);
    await tester.tap(find.text('Restablecer original'));
    await settle(tester);
    // Pide confirmación antes de restablecer.
    expect(find.text('¿Restablecer a Blair Danforth?'), findsOneWidget);
    expect((await db.settings.personalization()).companionLooks, isNotEmpty);
    await tester.tap(find.text('Restablecer'));
    await settle(tester);
    expect((await db.settings.personalization()).companionLooks, isEmpty);
    await settle(tester);
    expect(find.text('Comandante Blair'), findsNothing);
    expect(find.text('Blair Danforth'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}

void examTests() {
  testWidgets('Exámenes: plan del día, sesión del examen, continuar y sesión rápida', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Cardiología');
    for (var i = 0; i < 3; i++) {
      await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta $i', 'back': 'Respuesta $i'},
        deckId: deck.id,
      );
    }
    final when = DateTime.now().add(const Duration(days: 4));
    await db.exams.save(Exam(
      id: '',
      subject: 'Final de cardiología',
      date: DateTime.utc(when.year, when.month, when.day),
      deckIds: [deck.id],
    ));

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    // Inicio: el examen más cercano y la sesión rápida.
    expect(find.text('Final de cardiología'), findsOneWidget);
    expect(find.text('Sesión rápida'), findsOneWidget);

    // Plan del examen: 3 nuevas en 3-4 días de estudio → 1 al día.
    await tester.tap(find.text('Exámenes').first);
    await settle(tester);
    expect(find.text('Final de cardiología'), findsOneWidget);
    expect(find.text('Aprende 1 tarjeta nueva'), findsOneWidget);

    // La sesión del examen solo usa su temario y sus objetivos.
    await tester.tap(find.text('Estudiar para el examen'));
    await settle(tester);
    expect(find.text('Examen · Final de cardiología'), findsOneWidget);
    expect(find.text('Plan de examen · FSRS'), findsOneWidget);
    expect(find.textContaining('Pregunta', findRichText: true), findsOneWidget);

    // Salir sin terminar: Inicio ofrece continuar.
    await tester.tap(find.byTooltip('Salir (Esc)'));
    await settle(tester);
    await tester.tap(find.text('Inicio').first);
    await settle(tester);
    expect(find.textContaining('Continuar donde lo dejaste'), findsOneWidget);

    // Sesión rápida de 10 minutos.
    await tester.tap(find.text('10 min'));
    await settle(tester);
    expect(find.textContaining('Sesión de 10 min'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void errorsBossTests() {
  test('dueLabel: hoy, mañana, fecha y pendiente', () {
    final now = DateTime(2026, 12, 1, 10);
    int at(DateTime d) => d.millisecondsSinceEpoch;
    expect(dueLabel(at(DateTime(2026, 12, 1, 22)), now: now), 'hoy');
    expect(dueLabel(at(DateTime(2026, 12, 2, 8)), now: now), 'mañana');
    expect(dueLabel(at(DateTime(2026, 12, 5, 8)), now: now), 'el 5/12/2026 (en 4 días)');
    expect(dueLabel(at(DateTime(2026, 11, 28)), now: now), contains('pendiente'));
  });

  testWidgets('Combate contra el jefe: reglas, marcador, «¿por qué fallaste?» y victoria guardada',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Urgencias');
    final sched = RepasaScheduler(const StudyPreferences().scheduler);
    final past = DateTime.now().toUtc().subtract(const Duration(days: 40));
    final ids = <String>[];
    for (var i = 0; i < 6; i++) {
      final r = await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta de combate $i', 'back': 'Respuesta $i'},
        deckId: deck.id,
      );
      final id = (await db.cards.forNote(r.note.id)).single.id;
      // Estudiada hace 40 días: hoy le toca repaso (cuenta para FSRS).
      await db.reviews.answer(cardId: id, rating: ReviewRating.easy, scheduler: sched, nowUtc: past);
      ids.add(id);
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);

    await tester.tap(find.byTooltip('Opciones de Urgencias').first);
    await settle(tester);
    await tester.tap(find.text('Combate contra el jefe'));
    await settle(tester);
    // Sin temas reconocibles: tres fases por dificultad.
    expect(find.text('Guardián de Urgencias'), findsOneWidget);
    expect(find.text('6 tarjetas en 3 fases:'), findsOneWidget);
    await tester.tap(find.text('¡Al combate!'));
    await settle(tester);

    expect(find.text('Resistencia 9/9'), findsOneWidget);
    expect(find.text('Combate · fase 1 de 3: Calentamiento'), findsOneWidget);
    expect(find.byTooltip('En un combate no se puede deshacer'), findsOneWidget);

    // Un fallo: quita una vida y pregunta por qué, sin bloquear.
    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.byTooltip('Muy difícil · FSRS Otra vez (tecla 1)'));
    await settle(tester);
    expect(find.text('Sin daño'), findsOneWidget);
    expect(find.text('¿Por qué fallaste la anterior?'), findsOneWidget);
    await tester.tap(find.text('Confusión'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Anotado: Confusión'), findsOneWidget);
    await settle(tester);
    expect(find.text('¿Por qué fallaste la anterior?'), findsNothing);
    expect(find.text('Anotado: Confusión'), findsNothing);
    expect((await db.notes.tagCounts())['error::confusion'], 1);

    // Cinco aciertos con «Bien» (2 de daño cada uno) derrotan al jefe (9).
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.textContaining('Mostrar respuesta'));
      await settle(tester);
      await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
      await settle(tester);
    }
    expect(find.text('¡Victoria!'), findsOneWidget);
    expect(find.text('Falladas en el combate'), findsOneWidget);
    expect(find.text('Confusión'), findsOneWidget);

    final history = await db.bosses.history();
    expect(history, hasLength(1));
    expect(history.single.outcome, BossOutcome.victory);
    expect(history.single.answered, 6);
    expect(history.single.correct, 5);

    // Todas tocaban hoy: las 6 respuestas son repasos auténticos de FSRS.
    var authentic = 0;
    for (final id in ids) {
      authentic += (await db.reviews.logsForCard(id)).where((l) => l.kind != ReviewKind.cram).length;
    }
    expect(authentic, 12);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Registro de errores y recuperación guiada en 4 pasos', (tester) async {
    tester.view.physicalSize = const Size(1400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Nefrología');
    final r = await db.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {
        'front': '¿Dónde actúa la furosemida?',
        'back': 'Asa de Henle',
        'explanation': 'Inhibe el cotransportador.',
      },
      deckId: deck.id,
    );
    final cardId = (await db.cards.forNote(r.note.id)).single.id;
    await db.reviews.answer(
      cardId: cardId,
      rating: ReviewRating.good,
      scheduler: RepasaScheduler(const StudyPreferences().scheduler),
      nowUtc: DateTime.now().toUtc().subtract(const Duration(days: 3)),
    );
    // Tres fallos de práctica recientes: toca recuperación guiada.
    for (var i = 0; i < 3; i++) {
      await db.reviews.recordCram(cardId: cardId, rating: ReviewRating.again);
    }
    final dueBefore = (await db.cards.byId(cardId))!.schedule.dueMs;

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);

    // Progreso resume el registro y lo abre.
    await tester.tap(find.text('Progreso').first);
    await settle(tester);
    expect(find.text('Errores'), findsOneWidget);
    final open = find.text('Abrir el registro de errores');
    await tester.ensureVisible(open);
    await tester.tap(open);
    await settle(tester);

    expect(find.text('¿Dónde actúa la furosemida?'), findsOneWidget);
    expect(find.textContaining('Fallada 3 veces'), findsOneWidget);
    expect(find.text('Sin clasificar (1)'), findsOneWidget);

    // Clasificar desde el menú del tipo de error.
    await tester.tap(find.text('Sin clasificar').last);
    await settle(tester);
    await tester.tap(find.text('Razonamiento').last);
    await settle(tester);
    expect((await db.notes.byId(r.note.id))!.tags, contains('error::razonamiento'));
    expect(find.text('Razonamiento (1)'), findsOneWidget);

    // Recuperación guiada.
    await tester.tap(find.text('Recuperación guiada'));
    await settle(tester);
    expect(find.textContaining('Inhibe el cotransportador', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'Bloquea la reabsorción en el asa');
    await tester.tap(find.text('Siguiente'));
    await settle(tester);
    expect((await db.notes.byId(r.note.id))!.fields['explanation'],
        'Inhibe el cotransportador.\n\n*Con mis palabras:* Bloquea la reabsorción en el asa');

    // Paso 3: la pregunta al revés; se registra como práctica.
    expect(find.textContaining('al revés'), findsOneWidget);
    await tester.tap(find.text('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.text('Me salió bien'));
    await settle(tester);
    final logs = await db.reviews.logsForCard(cardId);
    expect(logs.last.kind, ReviewKind.cram);
    expect(logs.last.rating, ReviewRating.good);
    expect((await db.cards.byId(cardId))!.schedule.dueMs, dueBefore);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);

    expect(find.text('Tu próxima recuperación'), findsOneWidget);
    await tester.tap(find.text('Terminar'));
    await settle(tester);
    expect(find.text('Registro de errores'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void mapTests() {
  testWidgets('Mapa de la Academia: distritos, árbol de habilidades y edición sin borrar mazos', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final cardio = await db.decks.create(name: 'Cardiología');
    final arr = await db.decks.create(name: 'Arritmias', parentId: cardio.id);
    final urg = await db.decks.create(name: 'Urgencias');
    final sched = RepasaScheduler(const StudyPreferences().scheduler);
    for (final f in ['FA', 'Flutter']) {
      final r = await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': f, 'back': 'R'},
        deckId: arr.id,
      );
      if (f == 'FA') {
        final id = (await db.cards.forNote(r.note.id)).single.id;
        await db.reviews.answer(
          cardId: id,
          rating: ReviewRating.good,
          scheduler: sched,
          nowUtc: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
        );
      }
    }
    for (final (f, tag) in [('S1', 'shock::septico'), ('S2', 'shock::septico'), ('T1', 'trauma'), ('T2', 'trauma')]) {
      await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': f, 'back': 'R'},
        deckId: urg.id,
        tags: [tag],
      );
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);

    await tester.tap(find.text('Mapa'));
    await settle(tester);
    expect(find.text('Mapa de la Academia'), findsOneWidget);
    // Un distrito por mazo principal, con su estado real.
    expect(find.text('Cardiología'), findsOneWidget);
    expect(find.text('Urgencias'), findsOneWidget);
    expect(find.text('Aprendiendo'), findsOneWidget);
    expect(find.text('Sin explorar'), findsOneWidget);

    // Árbol de habilidades: mazo y temas por etiqueta.
    await tester.tap(find.text('Urgencias'));
    await settle(tester);
    expect(find.text('Habilidades'), findsOneWidget);
    expect(find.text('Estudiar el distrito'), findsOneWidget);
    expect(find.text('shock'), findsOneWidget);
    expect(find.text('trauma'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);

    // Editar: renombrar un distrito y quitar otro del mapa.
    await tester.tap(find.byTooltip('Editar el mapa'));
    await settle(tester);
    await tester.tap(find.byTooltip('Editar Urgencias'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Sala de choque');
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    await tester.tap(find.byTooltip('Quitar Cardiología del mapa'));
    await settle(tester);
    await tester.tap(find.text('Listo'));
    await settle(tester);

    final map = await db.districts.load();
    expect(map.custom, isTrue);
    expect([for (final e in map.entries) e.name], ['Sala de choque']);
    // Quitar del mapa no borra el mazo ni sus tarjetas.
    expect((await db.decks.tree()).deck(cardio.id), isNotNull);
    expect(await db.cards.search(CardQuery(deckIds: {arr.id})), hasLength(2));
    expect(find.text('Sala de choque'), findsOneWidget);
    expect(find.text('Mazos fuera del mapa'), findsOneWidget);

    // Volver a añadirlo desde «Mazos fuera del mapa».
    await tester.tap(find.widgetWithText(ActionChip, 'Cardiología'));
    await settle(tester);
    expect([for (final e in (await db.districts.load()).entries) e.name], ['Sala de choque', 'Cardiología']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void worldTests() {
  testWidgets('Perfil gráfico: «Bajo» detiene escenas y partículas; «Alto» las permite', (tester) async {
    late BuildContext ctx;
    Future<void> pump(GraphicsProfile g) => tester.pumpWidget(MaterialApp(
          home: MotionScope(
            level: MotionLevel.full,
            particles: true,
            graphics: g,
            child: Builder(builder: (c) {
              ctx = c;
              return const SizedBox();
            }),
          ),
        ));
    await pump(GraphicsProfile.low);
    expect(MotionScope.ambient(ctx), isFalse);
    expect(MotionScope.particlesOn(ctx), isFalse);
    await pump(GraphicsProfile.medium);
    expect(MotionScope.ambient(ctx), isTrue);
    expect(MotionScope.particlesOn(ctx), isFalse);
    expect(MotionScope.weatherAnimated(ctx), isFalse);
    await pump(GraphicsProfile.high);
    expect(MotionScope.particlesOn(ctx), isTrue);
    expect(MotionScope.weatherAnimated(ctx), isTrue);
  });

  testWidgets('Ajustes gráficos: se guardan en este dispositivo', (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: GraphicsSettingsPanel()))),
    ));
    await settle(tester);
    await tester.tap(find.text('Bajo'));
    await settle(tester);
    expect((await db.atmosphere.graphics()).profile, GraphicsProfile.low);
    expect(find.text(GraphicsProfile.low.description), findsOneWidget);
    await tester.tap(find.text('Según tu estudio'));
    await settle(tester);
    await tester.tap(find.text('Niebla').last);
    await settle(tester);
    expect((await db.atmosphere.graphics()).weather, WeatherMode.fog);
    // No se sincroniza.
    expect(await db.settings.getJson(AtmosphereRepository.metaKey), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Campamento con datos reales y campaña opcional', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Urgencias');
    final r = await db.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {'front': 'Choque', 'back': 'R'},
      deckId: deck.id,
    );
    // Estudiada hace 300 días y nunca repasada: atrasada y en riesgo.
    await db.reviews.answer(
      cardId: (await db.cards.forNote(r.note.id)).single.id,
      rating: ReviewRating.good,
      scheduler: RepasaScheduler(const StudyPreferences().scheduler),
      nowUtc: DateTime.now().toUtc().subtract(const Duration(days: 300)),
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    final go = find.text('CAMPAMENTO');
    await tester.ensureVisible(go);
    await tester.tap(go);
    await settle(tester);

    expect(find.text('Plan de hoy'), findsOneWidget);
    expect(find.text('Ponerte al día: 1 repaso atrasado'), findsOneWidget);
    expect(find.text('Distrito en riesgo: Urgencias'), findsOneWidget);
    expect(find.text('Blair Danforth · Comandante de la Academia'), findsOneWidget);
    expect(find.textContaining('Lluvia: tienes 1 repaso atrasado.'), findsWidgets);
    // Un repaso hecho: capítulo 1 cumplido, el 2 en curso.
    expect(find.text('Capítulo 2 de 6: La primera ronda'), findsOneWidget);

    await tester.tap(find.text('Abrir la campaña'));
    await settle(tester);
    expect(find.text('Capítulo 1: Llegada al Distrito'), findsOneWidget);
    expect(find.text('Se abre al terminar el capítulo anterior.'), findsNWidgets(4));
    await tester.tap(find.text('Mostrar la campaña en el campamento'));
    await settle(tester);
    expect(await db.campaign.enabled(), isFalse);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('La campaña está oculta.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void clinicalTests() {
  testWidgets('Simulador: revisar y aprobar un caso, hacer la guardia y guardar el resultado', (tester) async {
    tester.view.physicalSize = const Size(1400, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    final open = find.text('SIMULADOR CLÍNICO');
    await tester.ensureVisible(open);
    await tester.tap(open);
    await settle(tester);

    // Nada se usa sin revisar.
    expect(find.text(kSimulationNotice), findsOneWidget);
    expect(find.text('Primero aprueba algún caso'), findsNWidgets(2));
    await tester.tap(find.text('Fiebre, confusión e hipotensión'));
    await settle(tester);
    expect(find.text('Pendiente de tu revisión'), findsOneWidget);
    final approve = find.text('Aprobar para usar');
    await tester.ensureVisible(approve);
    await tester.tap(approve);
    await settle(tester);
    final reviews = await db.clinical.reviews();
    expect(reviews['guardia-choque-septico-01']?.approved, isTrue);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('1 de 3 casos aprobados.'), findsOneWidget);
    await tester.tap(find.text('Empezar'));
    await settle(tester);

    // Paso 1: correcta. Paso 2: incorrecta. Paso 3: correcta.
    await tester.tap(find.text(
        'Hemocultivos lo antes posible e iniciar antimicrobianos de inmediato, idealmente en la primera hora, sin retrasarlos.'));
    await settle(tester);
    expect(find.text('Decisión correcta.'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);
    await tester.tap(find.text('Iniciar vasopresor sin dar líquidos.'));
    await settle(tester);
    expect(find.text('Decisión incorrecta.'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);
    await tester.tap(find.text('Norepinefrina como vasopresor de primera línea, con una PAM objetivo inicial de 65 mmHg.'));
    await settle(tester);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);

    expect(find.text('Guardia terminada'), findsOneWidget);
    expect(find.text('3 decisiones: 2 correctas.'), findsOneWidget);
    final history = await db.clinical.history();
    expect(history, hasLength(1));
    expect(history.single.answers, hasLength(3));
    expect(history.single.correct, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void mentorTests() {
  testWidgets('Mentor: sin datos no inventa lagunas y guarda la frecuencia', (tester) async {
    tester.view.physicalSize = const Size(1400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    final open = find.text('MENTOR');
    await tester.ensureVisible(open);
    await tester.tap(open);
    await settle(tester);

    expect(find.text('Vas por buen camino'), findsOneWidget);
    expect(find.text('Todo al día'), findsOneWidget);
    expect(find.textContaining('Aún no hay datos suficientes'), findsOneWidget);
    expect(find.text('Cuando falles alguna tarjeta, aparecerá aquí para explicarla.'), findsOneWidget);

    await tester.tap(find.text('Nunca'));
    await settle(tester);
    expect((await db.mentor.settings()).frequency, MentorFrequency.off);
    expect(find.text(MentorFrequency.off.hint), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Mentor: reacciona a cada respuesta si se elige y comenta el resumen', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await db.mentor.saveSettings(const MentorSettings(frequency: MentorFrequency.always));
    final deck = await db.decks.create(name: 'Farmacología');
    for (var i = 0; i < 2; i++) {
      await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta $i', 'back': 'Respuesta $i'},
        deckId: deck.id,
      );
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    await tester.tap(find.byTooltip('Estudiar Farmacología'));
    await settle(tester);

    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
    await tester.pump(const Duration(milliseconds: 300));
    // La acompañante de fábrica es Blair (id `jei`): una frase de su grupo
    // de «Bien» (la hora solo decide si entra la de la tarde).
    final easy = {
      for (final hour in [null, 15])
        for (final l in BlairVoice.studyPool(ReviewRating.easy, hour: hour)) l.text,
    };
    expect(easy.where((t) => find.text(t).evaluate().isNotEmpty), hasLength(1));
    await settle(tester);

    await tester.tap(find.textContaining('Mostrar respuesta'));
    await settle(tester);
    await tester.tap(find.byTooltip('Bien · FSRS Fácil (tecla 4)'));
    await settle(tester);
    expect(find.textContaining('Sesión terminada'), findsOneWidget);
    // Su despedida (según la hora) con el dato del comentario de siempre.
    final goodbyes = {
      for (var hour = 0; hour < 24; hour++)
        BlairVoice.sessionEnd(answered: 2, ratings: [0, 0, 0, 2], finished: true, hour: hour)!.text,
    };
    expect(goodbyes.where((t) => find.text('«$t»').evaluate().isNotEmpty), hasLength(1));
    expect(find.text('100 % de aciertos.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Modo Feynman: explicar, autoevaluarse y añadirlo a la nota', (tester) async {
    tester.view.physicalSize = const Size(1400, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Fisiología');
    final res = await db.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {'front': '¿Qué determina el gasto cardiaco?', 'back': 'Frecuencia por volumen sistólico'},
      deckId: deck.id,
    );
    final cardId = (await db.cards.forNote(res.note.id)).single.id;
    final sched = RepasaScheduler(const StudyPreferences().scheduler);
    await db.reviews.answer(cardId: cardId, rating: ReviewRating.again, scheduler: sched);

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    final open = find.text('MENTOR');
    await tester.ensureVisible(open);
    await tester.tap(open);
    await settle(tester);
    expect(find.text('¿Qué determina el gasto cardiaco?'), findsOneWidget);
    await tester.tap(find.text('Explicar'));
    await settle(tester);

    expect(find.text('Modo Feynman'), findsOneWidget);
    expect(find.textContaining('gasto cardiaco', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Lo que bombea el corazón por minuto.');
    await settle(tester);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);

    expect(find.textContaining('Frecuencia por volumen', findRichText: true), findsOneWidget);
    final good = find.widgetWithText(ChoiceChip, 'Bien');
    expect(good, findsNWidgets(FeynmanCriterion.values.length));
    for (var i = 0; i < FeynmanCriterion.values.length; i++) {
      await tester.tap(good.at(i));
      await tester.pump();
    }
    await tester.tap(find.text('Siguiente'));
    await settle(tester);

    expect(find.text('«Has comprendido el concepto. Ahora aplícalo.»'), findsOneWidget);
    await tester.tap(find.text('Terminar'));
    await settle(tester);

    final history = await db.mentor.feynmanHistory();
    expect(history.single.cardId, cardId);
    expect(history.single.marks.values.toSet(), {FeynmanMark.good});
    final note = await db.notes.byId(res.note.id);
    expect(note!.field('explanation'), contains('*Explicación Feynman:* Lo que bombea el corazón por minuto.'));
    expect(find.text('1 explicación evaluada.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void analysisTests() {
  Future<void> openAnalysis(WidgetTester tester, RepasaDatabase db) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    await tester.tap(find.text('Estadísticas').first);
    await settle(tester);
    await tester.tap(find.text('Análisis avanzado'));
    await settle(tester);
    expect(find.text('Análisis del aprendizaje'), findsOneWidget);
  }

  testWidgets('Análisis avanzado: sin historial muestra un estado vacío', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await openAnalysis(tester, db);
    expect(find.text('Todavía no hay historial'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Análisis avanzado: observado frente a FSRS, intervalos y exámenes', (tester) async {
    tester.view.physicalSize = const Size(1400, 7000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final sched = RepasaScheduler(const StudyPreferences().scheduler);
    final deck = await db.decks.create(name: 'Cardiología');
    final now = DateTime.now().toUtc();
    for (var i = 0; i < 12; i++) {
      final r = await db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': 'Pregunta $i', 'back': 'Respuesta $i'},
        deckId: deck.id,
        tags: ['cardio'],
      );
      final id = (await db.cards.forNote(r.note.id)).single.id;
      await db.reviews.answer(
          cardId: id, rating: ReviewRating.easy, scheduler: sched, nowUtc: now.subtract(const Duration(days: 55)));
      await db.reviews.answer(
        cardId: id,
        rating: i < 10 ? ReviewRating.good : ReviewRating.again,
        scheduler: sched,
        nowUtc: now.subtract(const Duration(days: 20)),
      );
    }
    final exam = await db.exams.save(Exam(
      id: '',
      subject: 'Parcial de cardiología',
      date: DateTime.utc(now.year, now.month, now.day).subtract(const Duration(days: 10)),
      deckIds: [deck.id],
    ));
    await db.exams.saveResult(exam.id, const ExamResult(score: 8.5));

    await openAnalysis(tester, db);
    expect(find.text('Retención observada frente a la estimada por FSRS'), findsOneWidget);
    // 10 de 12 recordadas, 35 días después del repaso anterior.
    expect(find.text('83 % (12)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('comparison-group-3')).at(1));
    await tester.pump();
    expect(find.textContaining('31 a 90 días: recordaste 10 de 12'), findsOneWidget);
    expect(find.textContaining('Cardiología ·'), findsOneWidget);
    expect(find.text('8.5 de 10 (85 %)'), findsOneWidget);
    expect(find.text('Aún no has jugado casos en este periodo.'), findsOneWidget);

    // Con 30 días cambia el periodo y aparece la comparación con el anterior.
    await tester.tap(find.text('30 días'));
    await settle(tester);
    expect(find.textContaining('frente a los 30 días anteriores'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Exámenes: registrar la calificación de un examen pasado', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final now = DateTime.now();
    await db.exams.save(Exam(
      id: '',
      subject: 'Final de fisiología',
      date: DateTime.utc(now.year, now.month, now.day).subtract(const Duration(days: 3)),
    ));
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    await tester.tap(find.text('Exámenes').first);
    await settle(tester);
    await tester.tap(find.byTooltip('Opciones del examen'));
    await settle(tester);
    await tester.tap(find.text('Registrar calificación'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Obtuve'), '9,2');
    await tester.tap(find.text('Guardar'));
    await settle(tester);
    expect(find.text('Calificación: 9.2 de 10'), findsOneWidget);
    expect((await db.exams.all()).single.result, const ExamResult(score: 9.2));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

void evaluationTests() {
  testWidgets('Centro de Evaluación: configurar, responder, entregar y revisar sin tocar FSRS', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    // Datos de prueba que se notan falsos.
    for (var i = 1; i <= 2; i++) {
      await db.evaluation.saveQuestion(BankQuestion(
        id: '',
        stem: 'Pregunta de prueba $i',
        options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de prueba $i')],
        answer: 'B',
      ));
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    await tester.tap(find.text('Exámenes').first);
    await settle(tester);
    await tester.tap(find.text('Centro de Evaluación'));
    await settle(tester);
    expect(find.text('Tienes 2 preguntas en el banco.'), findsOneWidget);

    // Configuración: solo hay 2 preguntas; el examen no se rellena.
    await tester.tap(find.text('Examen del Consejo'));
    await settle(tester);
    expect(find.textContaining('el examen tendrá 2'), findsOneWidget);
    await tester.tap(find.text('Empezar'));
    await settle(tester);
    expect(find.text('Hay menos preguntas de las pedidas'), findsOneWidget);
    await tester.tap(find.text('Empezar con 2'));
    await settle(tester);

    // Examen: una correcta (B) y una incorrecta (A).
    expect(find.text('Pregunta 1 de 2'), findsOneWidget);
    await tester.tap(find.textContaining('Opción B de prueba', findRichText: true).first);
    await settle(tester);
    await tester.tap(find.text('Siguiente'));
    await settle(tester);
    expect(find.text('Pregunta 2 de 2'), findsOneWidget);
    await tester.tap(find.textContaining('Opción A de prueba', findRichText: true).first);
    await settle(tester);
    await tester.tap(find.text('Entregar'));
    await settle(tester);
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Entregar'),
    ));
    await settle(tester);

    // Resultados y revisión desde la instantánea.
    expect(find.text('Resultados'), findsOneWidget);
    expect(find.text('50 %'), findsOneWidget);
    await tester.tap(find.text('Incorrectas (1)'));
    await settle(tester);
    expect(find.byType(ReviewItem), findsOneWidget);

    final s = (await db.evaluation.history()).single;
    expect(s.status, EvalStatus.finished);
    expect((s.correctCount, s.incorrectCount, s.blankCount), (1, 1, 0));
    // El examen no escribe en FSRS.
    final logs = await db.executor.select('SELECT COUNT(*) AS n FROM review_logs');
    expect(logs.first['n'], 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Fase 1B: datos ocultos al cerrar sesión y estado de las imágenes.
void accountAndMediaTests() {
  test('bloqueo: solo con nube, con datos de una cuenta y otra sesión', () {
    expect(accountLocked(cloudEnabled: false, userId: null, boundUserId: 'u1'), isFalse);
    expect(accountLocked(cloudEnabled: true, userId: null, boundUserId: null), isFalse);
    expect(accountLocked(cloudEnabled: true, userId: 'u1', boundUserId: 'u1'), isFalse);
    expect(accountLocked(cloudEnabled: true, userId: null, boundUserId: 'u1'), isTrue);
    expect(accountLocked(cloudEnabled: true, userId: 'u2', boundUserId: 'u1'), isTrue);
  });

  test('bloqueo: solo deja ver la pantalla de bloqueo y la de cuenta', () {
    expect(lockRedirect('/mazos', locked: true), lockPath);
    expect(lockRedirect('/', locked: true), lockPath);
    expect(lockRedirect(lockPath, locked: true), isNull);
    expect(lockRedirect('/cuenta', locked: true), isNull);
    expect(lockRedirect(lockPath, locked: false), '/');
    expect(lockRedirect('/mazos', locked: false), isNull);
  });

  test('estado de las imágenes: textos', () {
    String label(MediaSyncState s, {bool cloud = true, bool syncing = false}) =>
        mediaSyncLook(s, cloud: cloud, syncing: syncing).$2;
    expect(label(MediaSyncState.synced, cloud: false), 'Guardada en este dispositivo');
    expect(label(MediaSyncState.pending), 'Pendiente de subir');
    expect(label(MediaSyncState.pending, syncing: true), 'Sincronizando…');
    expect(label(MediaSyncState.error), contains('se reintentará'));
    expect(label(MediaSyncState.synced), 'Sincronizada');
    expect(label(MediaSyncState.cloudOnly), contains('En la nube'));
    expect(cloudActive(SyncPhase.disabled), isFalse);
    expect(cloudActive(SyncPhase.signedOut), isFalse);
    expect(cloudActive(SyncPhase.idle), isTrue);
  });

  testWidgets('editor: cada imagen muestra su estado', (tester) async {
    final db = await memoryDb();
    final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List.filled(32, 1)]);
    final m = await db.media.addImage(png, fileName: 'prueba.png');
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: wrap(MediaSyncBadge(mediaId: m.id)),
    ));
    await settle(tester);
    // Sin nube configurada en las pruebas: se guarda solo en el dispositivo.
    expect(find.byTooltip('Guardada en este dispositivo'), findsOneWidget);
    expect((await db.media.syncInfo(m.id))!.state, MediaSyncState.pending);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  Future<(RepasaDatabase, Deck, AccountLock, void Function(String?))> lockedSetup() async {
    final db = await memoryDb();
    final deck = await db.decks.create(name: 'Microbiología');
    await db.setMeta(SyncEngine.boundUserKey, 'u-1');
    String? user;
    final lock = AccountLock(
      db,
      cloudEnabled: true,
      readUserId: () => user,
      initialBoundUserId: 'u-1',
      knownBound: true,
    );
    return (db, deck, lock, (String? u) => user = u);
  }

  Widget app(RepasaDatabase db, AccountLock lock) => ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          audioOutputEnabledProvider.overrideWithValue(false),
          accountLockProvider.overrideWithValue(lock),
        ],
        child: const RepasaApp(),
      );

  testWidgets('cerrar sesión: los datos quedan ocultos hasta que vuelve la misma cuenta',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (db, deck, lock, setUser) = await lockedSetup();
    await tester.pumpWidget(app(db, lock));
    await settle(tester);
    expect(find.text('Datos guardados y ocultos'), findsOneWidget);
    expect(find.text('Microbiología'), findsNothing);

    // Ninguna otra pantalla se abre mientras tanto.
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go('/mazos');
    await settle(tester);
    expect(find.text('Datos guardados y ocultos'), findsOneWidget);
    expect(find.text('Microbiología'), findsNothing);

    // Vuelve a entrar la misma cuenta: todo sigue ahí.
    setUser('u-1');
    await lock.refresh();
    await settle(tester);
    expect(find.text('Datos guardados y ocultos'), findsNothing);
    router.go('/mazos');
    await settle(tester);
    expect(find.text('Microbiología'), findsWidgets);
    expect(await db.decks.byId(deck.id), isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('pantalla de bloqueo: borrar los datos avisa de lo no subido y pide escribir BORRAR',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (db, deck, lock, _) = await lockedSetup();
    await tester.pumpWidget(app(db, lock));
    await settle(tester);
    await tester.tap(find.text('Borrar los datos de este dispositivo'));
    await settle(tester);
    expect(find.textContaining('nunca se'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'BORRAR');
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
    await settle(tester);
    expect(find.text('Datos guardados y ocultos'), findsNothing);
    expect(await db.decks.byId(deck.id), isNull);
    expect(lock.locked, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Fase 5: importar un paquete .zip con vista previa.
void packageTests() {
  testWidgets('importar paquete: vista previa, importa y las tarjetas llegan nuevas', (tester) async {
    final a = await memoryDb();
    final deck = await a.decks.create(name: 'Microbiología');
    await a.notes.create(
      noteTypeId: BuiltinNoteTypes.basicId,
      fields: {'front': 'Pregunta de prueba 1', 'back': 'Respuesta de prueba 1'},
      deckId: deck.id,
    );
    final bytes = (await ContentPackageExporter(a).export(deckIds: {deck.id}, title: 'Microbiología')).bytes;
    final b = await memoryDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(b)],
      child: wrap(PackageImportScreen(initialBytes: bytes)),
    ));
    await settle(tester);
    expect(find.textContaining('1 tarjeta nueva'), findsOneWidget);
    expect(find.textContaining('1 mazo nuevo: Microbiología'), findsOneWidget);
    await tester.tap(find.text('Importar'));
    await settle(tester);
    expect(find.text('Importación terminada'), findsOneWidget);
    expect(find.text('Tarjetas nuevas: 1'), findsOneWidget);
    final cards = await b.executor.select('SELECT reps FROM cards WHERE deleted = 0');
    expect(cards.single['reps'], 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('importar paquete: un archivo que no es paquete muestra el motivo', (tester) async {
    final db = await memoryDb();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: wrap(PackageImportScreen(initialBytes: Uint8List.fromList([1, 2, 3]))),
    ));
    await settle(tester);
    expect(find.textContaining('No es un paquete'), findsOneWidget);
    expect(find.text('Importar'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Fase 4: informe de rendimiento y archivo de errores.
void insightsTests() {
  testWidgets('informe con recomendación explicada y nota guardada en el archivo de errores', (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final ev = db.evaluation;
    // Datos de prueba que se notan falsos.
    for (var i = 1; i <= 2; i++) {
      await ev.saveQuestion(BankQuestion(
        id: '',
        stem: 'Pregunta de prueba $i',
        options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de prueba $i')],
        answer: 'B',
        specialty: 'Especialidad de prueba',
      ));
    }
    final config = EvalMode.simulation.defaults.copyWith(count: 2);
    final pool = await ev.candidates(config);
    final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
    final s = await ev.start(name: 'Examen de prueba', config: config, items: plan.items);
    await ev.select(s.id, 0, 'A', confidence: EvalConfidence.certain);
    await ev.select(s.id, 1, 'B', confidence: EvalConfidence.doubtful);
    await ev.submit(s.id);

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go('/evaluacion/informe');
    await settle(tester);
    expect(find.text('Informe de rendimiento'), findsWidgets);
    // La recomendación dice por qué aparece y con cuántos datos.
    expect(find.text('Posible concepto erróneo'), findsOneWidget);
    expect(find.textContaining('1 pregunta cuya última respuesta fue incorrecta'), findsOneWidget);
    // Con 2 preguntas (mínimo 10) no se da el porcentaje como dato.
    expect(find.textContaining('muestra insuficiente'), findsWidgets);

    router.go('/evaluacion/errores');
    await settle(tester);
    expect(find.text('Pendiente (1)'), findsOneWidget);
    await tester.tap(find.textContaining('Pregunta de prueba').first);
    await settle(tester);
    expect(find.text('Tus notas'), findsOneWidget);
    await tester.tap(find.text('Sin elegir'));
    await settle(tester);
    await tester.tap(find.text('Confusión de conceptos').last);
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Nota'), 'Nota de prueba');
    await tester.tap(find.text('Guardar nota'));
    await settle(tester);
    final notes = await db.insights.errorNotes();
    expect(notes.values.single.type, ExamErrorType.confusion);
    expect(notes.values.single.note, 'Nota de prueba');
    expect(find.text('Tus notas'), findsNothing);
    expect(find.textContaining('Confusión de conceptos · Nota de prueba'), findsOneWidget);
    // Nada de esto escribe en FSRS.
    final logs = await db.executor.select('SELECT COUNT(*) AS n FROM review_logs');
    expect(logs.first['n'], 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Fase 6: XP, mensaje del acompañante y logros del Centro de Evaluación.
void examRewardTests() {
  testWidgets('resultados: XP del examen con su desglose y mensaje del acompañante (desactivable)', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    final ev = db.evaluation;
    // Datos de prueba que se notan falsos.
    for (var i = 1; i <= 2; i++) {
      await ev.saveQuestion(BankQuestion(
        id: '',
        stem: 'Pregunta de prueba $i',
        options: [for (final k in ['A', 'B', 'C', 'D']) QuestionOption(k, 'Opción $k de prueba $i')],
        answer: 'B',
        difficulty: QuestionDifficulty.medium,
      ));
    }
    final config = EvalMode.simulation.defaults.copyWith(count: 2);
    final pool = await ev.candidates(config);
    final plan = ExamBuilder.build(pool.candidates, config, random: math.Random(1));
    final s = await ev.start(name: 'Examen de prueba', config: config, items: plan.items);
    await ev.select(s.id, 0, 'B');
    await ev.select(s.id, 1, 'A');
    await ev.submit(s.id);

    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go('/evaluacion/resultado/${s.id}');
    await settle(tester);
    // 1 acierto (+3) y 1 incorrecta (+1).
    expect(find.text('+4 XP'), findsOneWidget);
    // La acompañante de fábrica es Blair: su frase para menos de 60 %.
    final low = BlairV6.examenResultados[0]!.text;
    expect(find.textContaining(low, findRichText: true), findsWidgets);
    await tester.tap(find.text('Cómo se calculó'));
    await settle(tester);
    expect(find.text('+4 XP de este examen'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await settle(tester);

    // Sin mensajes en exámenes: el acompañante no aparece; la XP sigue.
    await db.survival.savePreferences(const GamePreferences(examMessages: false));
    await settle(tester);
    expect(find.textContaining(low, findRichText: true), findsNothing);
    expect(find.text('+4 XP'), findsOneWidget);
    // La XP entra en el progreso, sin tocar FSRS.
    final p = await db.progression.progression(prefs: const StudyPreferences());
    expect(p.total[XpSource.exams], 4);
    final logs = await db.executor.select('SELECT COUNT(*) AS n FROM review_logs');
    expect(logs.first['n'], 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// Fragmento de texto con [text] dentro de los RichText de la pantalla.
TextSpan? spanWith(WidgetTester tester, String text) {
  TextSpan? found;
  for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
    r.text.visitChildren((span) {
      if (span is TextSpan && span.text == text) {
        found = span;
        return false;
      }
      return true;
    });
    if (found != null) break;
  }
  return found;
}

RichText richTextContaining(WidgetTester tester, String text) => tester
    .widgetList<RichText>(find.byType(RichText))
    .firstWhere((r) => r.text.toPlainText().contains(text));

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

void richTextTests() {
  testWidgets('formato: colores, títulos, recuadros, línea y alineación en un teléfono', (tester) async {
    tester.view.physicalSize = const Size(360, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const sample = '# Título de prueba\n'
        'Texto con {rojo: palabra roja} y {azul: **índigo**}.\n'
        '\n'
        '> [!perla] Perla de prueba\n'
        '\n'
        '> [!ojo] Ojo de prueba\n'
        '\n'
        '> [!mnemo] Mnemotecnia de prueba\n'
        '> - con una lista\n'
        '---\n'
        '::: centro\n'
        'Centrado de prueba\n'
        ':::\n'
        '::: justificado\n'
        'Justificado de prueba con varias palabras para que ocupe más de una línea en el teléfono.\n'
        ':::\n'
        '::: derecha\n'
        'Derecha\n'
        ':::';
    await tester.pumpWidget(wrap(const SingleChildScrollView(child: MarkupView(sample))));
    expect(tester.takeException(), isNull);

    expect(find.text('Perla clínica'), findsOneWidget);
    expect(find.text('Ojo'), findsOneWidget);
    expect(find.text('Mnemotecnia'), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

    final scheme = Theme.of(tester.element(find.byType(MarkupView))).colorScheme;
    expect(spanWith(tester, 'palabra roja')!.style!.color, resolveMarkupColor(MarkupColor.rojo, scheme).color);
    final indigo = spanWith(tester, 'índigo')!.style!;
    expect((indigo.color, indigo.fontWeight),
        (resolveMarkupColor(MarkupColor.azul, scheme).color, FontWeight.w700));
    expect(spanWith(tester, 'Título de prueba')!.style!.fontSize,
        greaterThan(spanWith(tester, 'Texto con ')!.style!.fontSize!));

    expect(richTextContaining(tester, 'Centrado de prueba').textAlign, TextAlign.center);
    expect(richTextContaining(tester, 'Justificado de prueba').textAlign, TextAlign.justify);
    expect(richTextContaining(tester, 'Derecha').textAlign, TextAlign.right);
    final view = tester.getRect(find.byType(MarkupView));
    final right = tester.getRect(find.text('Derecha', findRichText: true).first);
    expect(right.right, closeTo(view.right, 1));
    final centered = tester.getRect(find.text('Centrado de prueba', findRichText: true).first);
    expect(centered.center.dx, closeTo(view.center.dx, 1));

    // Sin ancho fijo (dentro de un desplazamiento horizontal) tampoco falla.
    await tester.pumpWidget(wrap(const SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: MarkupView('# T\n> [!ojo] x\n---\n::: centro\nc\n:::\n{rojo: r}'),
    )));
    expect(tester.takeException(), isNull);
  });

  testWidgets('formato: una lista dentro de ::: justificado ocupa el ancho y se justifica (también en tarjetas)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const text = '::: justificado\n'
        '1. Uno de prueba\n'
        '2. Segundo elemento de prueba con varias palabras para que ocupe más de una línea en el teléfono.\n'
        ':::';
    // Las caras de las tarjetas se dibujan centradas.
    await tester.pumpWidget(wrap(const SingleChildScrollView(
      child: MarkupView(text, textAlign: TextAlign.center),
    )));
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.text('1.')).dx, closeTo(8, 1));
    expect(tester.getTopLeft(find.text('2.')).dx, closeTo(8, 1));
    expect(richTextContaining(tester, 'Segundo elemento de prueba').textAlign, TextAlign.justify);
  });

  testWidgets('la paleta se lee en el tema claro y en el del Distrito (negro y blanco con fondo)', (tester) async {
    final themes = [
      buildTheme(0xFF3F51B5, Brightness.light),
      buildDistrictTheme(AccentColor.crimson, const []),
    ];
    for (final theme in themes) {
      final scheme = theme.colorScheme;
      for (final c in MarkupColor.values) {
        final r = resolveMarkupColor(c, scheme);
        expect(contrastRatio(r.color, r.background ?? scheme.surface), greaterThanOrEqualTo(3.0),
            reason: '${c.id} con fondo ${scheme.brightness}');
      }
    }
    await tester.pumpWidget(MaterialApp(
      theme: buildDistrictTheme(AccentColor.crimson, const []),
      home: const Scaffold(body: MarkupView('{negro: oscuro} y {blanco: claro}')),
    ));
    expect(spanWith(tester, 'oscuro')!.style!.backgroundColor, isNotNull);
    expect(spanWith(tester, 'claro')!.style!.backgroundColor, isNull);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(0xFF3F51B5, Brightness.light),
      home: const Scaffold(body: MarkupView('{negro: oscuro} y {blanco: claro}')),
    ));
    // El cambio de tema se anima: se espera a que termine.
    await tester.pump(const Duration(seconds: 1));
    expect(spanWith(tester, 'oscuro')!.style!.backgroundColor, isNull);
    expect(spanWith(tester, 'claro')!.style!.backgroundColor, isNotNull);
  });

  testWidgets('editor: los botones de color, alineación y recuadro escriben las marcas', (tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await memoryDb();
    await db.decks.create(name: 'Mazo de prueba');
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), audioOutputEnabledProvider.overrideWithValue(false)],
      child: const RepasaApp(),
    ));
    await settle(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/nota/nueva');
    await settle(tester);

    final field = find.widgetWithText(TextField, 'Pregunta *');
    String text() => tester.widget<TextField>(field).controller!.text;
    await tester.enterText(field, 'hola');
    await settle(tester);

    await tester.tap(find.byTooltip('Color del texto'));
    await settle(tester);
    await tester.tap(find.text('Carmesí').last);
    await settle(tester);
    expect(text(), 'hola{carmesi: texto}');

    await tester.tap(find.byTooltip('Alineación'));
    await settle(tester);
    await tester.tap(find.text('Centrado').last);
    await settle(tester);
    expect(text(), '::: centro\nhola{carmesi: texto}\n:::');

    await tester.tap(find.byTooltip('Recuadro'));
    await settle(tester);
    await tester.tap(find.text('Perla clínica').last);
    await settle(tester);
    expect(text(), '::: centro\n> [!perla] hola{carmesi: texto}\n:::');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
