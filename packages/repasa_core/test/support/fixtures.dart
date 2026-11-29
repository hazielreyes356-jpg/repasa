import 'dart:math' as math;

import 'package:repasa_core/repasa_core.dart';

import 'sqlite_executor.dart';

/// Instante de referencia: 10 de marzo de 2026, 15:00 UTC.
final DateTime t0 = DateTime.utc(2026, 3, 10, 15);

class TestDevice {
  TestDevice._(this.db, this.clock, this.executor);

  final RepasaDatabase db;
  final FixedClock clock;
  final SqliteTestExecutor executor;

  static Future<TestDevice> open({
    DateTime? start,
    int seed = 1,
    SqliteTestExecutor? executor,
    FixedClock? clock,
  }) async {
    final c = clock ?? FixedClock(start ?? t0);
    final x = executor ?? SqliteTestExecutor.memory();
    final db = await RepasaDatabase.open(
      x,
      clock: c,
      ids: IdGenerator(
        random: math.Random(seed),
        nowMs: () => c.nowUtc().millisecondsSinceEpoch,
      ),
      // Zona horaria fija (UTC) para que las pruebas no dependan de la máquina.
      dayCalculator: (h) => StudyDayCalculator(
        dayStartHour: h,
        toLocal: (u) => u.toUtc(),
        localToUtc: (y, m, d, hour) => DateTime.utc(y, m, d, hour),
      ),
    );
    return TestDevice._(db, c, x);
  }

  Future<Deck> deck(String name, {String? parentId}) =>
      db.decks.create(name: name, parentId: parentId);

  Future<NoteSaveResult> basic(String deckId, String front, String back,
          {List<String> tags = const []}) =>
      db.notes.create(
        noteTypeId: BuiltinNoteTypes.basicId,
        fields: {'front': front, 'back': back},
        deckId: deckId,
        tags: tags,
      );

  Future<List<CardRecord>> cardsOf(String noteId) => db.cards.forNote(noteId);
}
