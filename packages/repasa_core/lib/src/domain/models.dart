import 'package:meta/meta.dart';

/// Estado de aprendizaje de una tarjeta.
///
/// `newCard` (nunca estudiada) es un concepto de la app; FSRS modela una
/// tarjeta nueva como `learning` en el paso 0 sin estabilidad.
enum CardState {
  newCard(0, 'Nueva'),
  learning(1, 'Aprendiendo'),
  review(2, 'Repaso'),
  relearning(3, 'Reaprendiendo');

  const CardState(this.value, this.label);
  final int value;
  final String label;

  static CardState fromValue(int v) => CardState.values.firstWhere(
        (s) => s.value == v,
        orElse: () => throw ArgumentError('Estado inválido: $v'),
      );

  bool get isLearningLike =>
      this == CardState.learning || this == CardState.relearning;
}

/// Calificación del recuerdo (escala de FSRS).
enum ReviewRating {
  again(1, 'Otra vez'),
  hard(2, 'Difícil'),
  good(3, 'Bien'),
  easy(4, 'Fácil');

  const ReviewRating(this.value, this.label);
  final int value;
  final String label;

  static ReviewRating fromValue(int v) => ReviewRating.values.firstWhere(
        (r) => r.value == v,
        orElse: () => throw ArgumentError('Calificación inválida: $v'),
      );
}

/// Tipo de entrada del historial.
///
/// * `review`: revisión normal; modifica la programación.
/// * `reschedule`: cambio manual de fecha (posponer); conserva la memoria.
/// * `reset`: la tarjeta vuelve a ser nueva (olvidar).
/// * `cram`: repaso personalizado que NO altera la programación.
enum ReviewKind {
  review,
  reschedule,
  reset,
  cram;

  static ReviewKind fromName(String n) => ReviewKind.values.firstWhere(
        (k) => k.name == n,
        orElse: () => throw ArgumentError('Tipo de revisión inválido: $n'),
      );
}

@immutable
class Deck {
  const Deck({
    required this.id,
    required this.name,
    this.parentId,
    this.description = '',
    this.color,
    this.position = 0,
    this.archived = false,
    this.newLimit,
    this.reviewLimit,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? parentId;
  final String name;
  final String description;

  /// Color ARGB de 32 bits (o `null` para el color por defecto del tema).
  final int? color;
  final double position;
  final bool archived;

  /// Límites diarios propios; `null` = usar los globales.
  final int? newLimit;
  final int? reviewLimit;
  final int createdAt;
  final int updatedAt;

  Deck copyWith({
    String? name,
    Object? parentId = _unset,
    String? description,
    Object? color = _unset,
    double? position,
    bool? archived,
    Object? newLimit = _unset,
    Object? reviewLimit = _unset,
  }) =>
      Deck(
        id: id,
        name: name ?? this.name,
        parentId: identical(parentId, _unset) ? this.parentId : parentId as String?,
        description: description ?? this.description,
        color: identical(color, _unset) ? this.color : color as int?,
        position: position ?? this.position,
        archived: archived ?? this.archived,
        newLimit: identical(newLimit, _unset) ? this.newLimit : newLimit as int?,
        reviewLimit:
            identical(reviewLimit, _unset) ? this.reviewLimit : reviewLimit as int?,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  @override
  String toString() => 'Deck($name)';
}

const Object _unset = Object();

@immutable
class NoteRecord {
  const NoteRecord({
    required this.id,
    required this.noteTypeId,
    required this.fields,
    this.tags = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String noteTypeId;

  /// Campos por clave estable (`front`, `back`, `text`, `explanation`…),
  /// con contenido en el formato de marcado de Repasa.
  final Map<String, String> fields;
  final List<String> tags;
  final int createdAt;
  final int updatedAt;

  String field(String key) => fields[key] ?? '';
}

/// Estado de programación (caché derivada del historial de revisiones).
@immutable
class CardSchedule {
  const CardSchedule({
    required this.state,
    this.step,
    this.stability,
    this.difficulty,
    required this.dueMs,
    this.lastReviewMs,
    this.reps = 0,
    this.lapses = 0,
  });

  /// Tarjeta nunca estudiada.
  const CardSchedule.newCard()
      : state = CardState.newCard,
        step = null,
        stability = null,
        difficulty = null,
        dueMs = 0,
        lastReviewMs = null,
        reps = 0,
        lapses = 0;

  final CardState state;
  final int? step;
  final double? stability;
  final double? difficulty;
  final int dueMs;
  final int? lastReviewMs;
  final int reps;
  final int lapses;

  DateTime get due => DateTime.fromMillisecondsSinceEpoch(dueMs, isUtc: true);

  CardSchedule copyWith({int? dueMs}) => CardSchedule(
        state: state,
        step: step,
        stability: stability,
        difficulty: difficulty,
        dueMs: dueMs ?? this.dueMs,
        lastReviewMs: lastReviewMs,
        reps: reps,
        lapses: lapses,
      );

  @override
  bool operator ==(Object other) =>
      other is CardSchedule &&
      other.state == state &&
      other.step == step &&
      other.stability == stability &&
      other.difficulty == difficulty &&
      other.dueMs == dueMs &&
      other.lastReviewMs == lastReviewMs &&
      other.reps == reps &&
      other.lapses == lapses;

  @override
  int get hashCode => Object.hash(
      state, step, stability, difficulty, dueMs, lastReviewMs, reps, lapses);

  @override
  String toString() =>
      'CardSchedule(${state.name}, step=$step, S=$stability, D=$difficulty, '
      'due=${due.toIso8601String()}, reps=$reps, lapses=$lapses)';
}

@immutable
class CardRecord {
  const CardRecord({
    required this.id,
    required this.noteId,
    required this.deckId,
    required this.ord,
    this.suspended = false,
    this.flag = 0,
    this.position = 0,
    this.schedule = const CardSchedule.newCard(),
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String noteId;
  final String deckId;

  /// Índice de plantilla (tarjetas estándar) o número de cloze − 1.
  final int ord;
  final bool suspended;
  final int flag;

  /// Orden de presentación de tarjetas nuevas.
  final int position;
  final CardSchedule schedule;
  final int createdAt;
  final int updatedAt;
}

@immutable
class ReviewLogRecord {
  const ReviewLogRecord({
    required this.id,
    required this.cardId,
    required this.kind,
    this.rating,
    required this.stateBefore,
    required this.reviewedAtMs,
    this.durationMs = 0,
    this.intervalDays,
    this.dueAfterMs,
    this.undone = false,
  });

  final String id;
  final String cardId;
  final ReviewKind kind;
  final ReviewRating? rating;
  final CardState stateBefore;
  final int reviewedAtMs;
  final int durationMs;

  /// Intervalo resultante en días (informativo, para estadísticas).
  final double? intervalDays;

  /// Para `reschedule`: nueva fecha de vencimiento.
  final int? dueAfterMs;
  final bool undone;
}

@immutable
class MediaRecord {
  const MediaRecord({
    required this.id,
    required this.mime,
    required this.fileName,
    required this.size,
  });

  final String id;
  final String mime;
  final String fileName;
  final int size;
}

/// Contadores de una cola de estudio.
@immutable
class DueCounts {
  const DueCounts({
    this.newCount = 0,
    this.learning = 0,
    this.review = 0,
    this.total = 0,
    this.suspended = 0,
  });

  final int newCount;
  final int learning;
  final int review;

  /// Tarjetas vivas (no borradas) del mazo y sus submazos.
  final int total;
  final int suspended;

  int get dueTotal => newCount + learning + review;

  DueCounts operator +(DueCounts o) => DueCounts(
        newCount: newCount + o.newCount,
        learning: learning + o.learning,
        review: review + o.review,
        total: total + o.total,
        suspended: suspended + o.suspended,
      );

  @override
  String toString() =>
      'DueCounts(new=$newCount, learn=$learning, review=$review, total=$total)';
}
