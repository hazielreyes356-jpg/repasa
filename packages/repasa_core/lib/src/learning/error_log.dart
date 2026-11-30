import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';

/// Por qué falló el estudiante una tarjeta. Se guarda como etiqueta de la
/// nota (`error::confusion`…), igual que Anki marca las tarjetas
/// problemáticas: viaja con la sincronización, se ve y se edita en el
/// editor, y sirve para filtrar en Explorar o en un examen.
enum ErrorType {
  knowledge('conocimiento', 'Falta de conocimiento', 'No lo había estudiado o no lo sabía.'),
  confusion('confusion', 'Confusión', 'Lo mezclé con otro concepto parecido.'),
  interpretation('interpretacion', 'Interpretación', 'Entendí mal la pregunta.'),
  reasoning('razonamiento', 'Razonamiento', 'Sabía los datos pero llegué a una conclusión equivocada.'),
  retrieval('recuperacion', 'Recuperación', 'Lo sabía, pero no me salió a tiempo.'),
  incomplete('incompleta', 'Respuesta incompleta', 'Me faltó una parte de la respuesta.');

  const ErrorType(this.id, this.label, this.hint);
  final String id;
  final String label;
  final String hint;

  static const tagPrefix = 'error::';

  /// Etiqueta de la nota para este tipo.
  String get tag => '$tagPrefix$id';

  static ErrorType? fromId(String id) {
    for (final t in values) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Tipo guardado en las etiquetas de una nota (el primero reconocido).
  static ErrorType? fromTags(Iterable<String> tags) {
    for (final tag in tags) {
      final t = tag.toLowerCase();
      if (t.startsWith(tagPrefix)) {
        final type = fromId(t.substring(tagPrefix.length));
        if (type != null) return type;
      }
    }
    return null;
  }
}

/// Una tarjeta fallada recientemente.
@immutable
class ErrorEntry {
  const ErrorEntry({
    required this.cardId,
    required this.noteId,
    required this.front,
    required this.deckId,
    required this.type,
    required this.fails,
    required this.lapses,
    required this.lastFailMs,
    required this.dueMs,
  });

  final String cardId;
  final String noteId;

  /// Texto del campo de orden de la nota (normalmente la pregunta).
  final String front;
  final String deckId;

  /// Clasificación elegida por el estudiante (null = sin clasificar).
  final ErrorType? type;

  /// Veces que respondió «Muy difícil» (Otra vez) en el periodo.
  final int fails;

  /// Olvidos totales según FSRS.
  final int lapses;
  final int lastFailMs;
  final int dueMs;

  /// Olvidada varias veces: conviene la recuperación guiada.
  bool get needsRecovery => lapses >= ErrorLogRepository.recoveryLapses || fails >= 3;
}

/// Registro de errores: tarjetas falladas y su clasificación.
class ErrorLogRepository {
  ErrorLogRepository(this._db);

  final RepasaDatabase _db;

  /// Olvidos (FSRS) a partir de los cuales se sugiere la recuperación guiada.
  static const recoveryLapses = 3;

  /// Clasifica el error de la nota (o lo quita con `null`), sin tocar sus
  /// campos ni sus otras etiquetas.
  Future<void> classify({required String noteId, required ErrorType? type}) async {
    final note = await _db.notes.byId(noteId);
    if (note == null) throw StateError('La nota ya no existe.');
    final tags = [
      for (final t in note.tags)
        if (!t.toLowerCase().startsWith(ErrorType.tagPrefix)) t,
      if (type != null) type.tag,
    ];
    final current = ErrorType.fromTags(note.tags);
    final hadOthers = note.tags.where((t) => t.toLowerCase().startsWith(ErrorType.tagPrefix)).length;
    if (current == type && hadOthers <= (type == null ? 0 : 1)) return;
    await _db.notes.update(note, tags: tags);
  }

  /// Tarjetas con al menos un «Otra vez» auténtico o de práctica en los
  /// últimos [days] días, de la más reciente a la más antigua.
  Future<List<ErrorEntry>> recent({required StudyPreferences prefs, int days = 30, int limit = 300}) async {
    final since = _db.dayCalculator(prefs.dayStartHour).startOfStudyDay(_db.clock.nowUtc()).millisecondsSinceEpoch -
        (days - 1) * Duration.millisecondsPerDay;
    final rows = await _db.executor.select(
      'SELECT c.id, c.note_id, c.deck_id, c.lapses, c.due, n.sort_field, n.tags, '
      'COUNT(*) AS fails, MAX(l.reviewed_at) AS last_fail '
      'FROM review_logs l JOIN cards c ON c.id = l.card_id JOIN notes n ON n.id = c.note_id '
      'WHERE l.rating = 1 AND l.undone = 0 AND l.reviewed_at >= ? '
      'AND c.deleted = 0 AND n.deleted = 0 '
      'GROUP BY c.id ORDER BY last_fail DESC LIMIT ?',
      [since, limit],
    );
    return [
      for (final r in rows)
        ErrorEntry(
          cardId: r.str('id'),
          noteId: r.str('note_id'),
          front: r.str('sort_field'),
          deckId: r.str('deck_id'),
          type: ErrorType.fromTags(_splitTags(r.str('tags'))),
          fails: r.int_('fails'),
          lapses: r.int_('lapses'),
          lastFailMs: r.int_('last_fail'),
          dueMs: r.int_('due'),
        ),
    ];
  }

  /// Cuántas tarjetas hay de cada tipo (y sin clasificar, con clave null).
  static Map<ErrorType?, int> countByType(Iterable<ErrorEntry> entries) {
    final out = <ErrorType?, int>{};
    for (final e in entries) {
      out[e.type] = (out[e.type] ?? 0) + 1;
    }
    return out;
  }

  static List<String> _splitTags(String stored) =>
      [for (final t in stored.split(' ')) if (t.trim().isNotEmpty) t.trim()];
}
