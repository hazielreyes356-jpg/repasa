import 'package:meta/meta.dart';

import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/preferences.dart';

/// Atributo académico del personaje. Se calcula SOLO con evidencia del
/// historial (retención observada en repasos auténticos), nunca con XP.
@immutable
class AttributeSpec {
  const AttributeSpec(
    this.id,
    this.name,
    this.keywords, {
    this.allDecks = false,
    this.minPreviousIntervalDays = 0,
    this.measuredLater,
    this.simulator = false,
  });

  final String id;
  final String name;

  /// Palabras que, en el nombre del mazo (con sus mazos padre) o en una
  /// etiqueta, indican que una tarjeta aporta evidencia a este atributo.
  final List<String> keywords;

  /// Usa todas las tarjetas (memoria a largo plazo).
  final bool allDecks;

  /// Solo repasos cuyo intervalo anterior era de al menos estos días.
  final int minPreviousIntervalDays;

  /// Si aún no hay actividades que lo midan: cuáles lo medirán.
  final String? measuredLater;

  /// Se mide con las decisiones del simulador clínico, no con tarjetas.
  final bool simulator;

  bool get measurableNow => measuredLater == null;

  static const all = <AttributeSpec>[
    AttributeSpec('memory', 'Memoria a largo plazo', [], allDecks: true, minPreviousIntervalDays: 21),
    AttributeSpec('clinical_reasoning', 'Razonamiento clínico', ['caso', 'razonamiento']),
    AttributeSpec('pathophysiology', 'Fisiopatología', ['fisiopat', 'mecanismo']),
    AttributeSpec('pharmacology', 'Farmacología',
        ['farmac', 'fármac', 'medicament', 'antibiot', 'antibiót']),
    AttributeSpec('differential', 'Diagnóstico diferencial', ['diferencial', 'ddx']),
    AttributeSpec('interpretation', 'Interpretación de estudios',
        ['ecg', 'electrocardio', 'laborat', 'gasometr', 'imagen', 'radiolog', 'tomograf', 'ultrason']),
    AttributeSpec('anatomy', 'Anatomía', ['anatom', 'histolog', 'embriolog']),
    AttributeSpec('decisions', 'Toma de decisiones clínicas simuladas', [], simulator: true),
    AttributeSpec('integration', 'Integración de conocimientos', ['integra', 'enarm', 'mixto']),
    AttributeSpec('explanation', 'Capacidad de explicación', [],
        measuredLater: 'el modo Feynman (próxima entrega)'),
  ];
}

enum AttributeStatus {
  notMeasured('Aún sin actividades que lo midan'),
  insufficient('Datos insuficientes'),
  reinforce('Requiere refuerzo'),
  consolidating('En consolidación'),
  solid('Sólido');

  const AttributeStatus(this.label);
  final String label;
}

@immutable
class AttributeResult {
  const AttributeResult({
    required this.spec,
    required this.status,
    this.reviews = 0,
    this.recalled = 0,
    this.recentReviews = 0,
    this.recentRecalled = 0,
    this.deckNames = const [],
    this.deckIds = const [],
    this.targetRetention = 0.9,
  });

  final AttributeSpec spec;
  final AttributeStatus status;

  /// Repasos usados como evidencia (últimos [AttributesRepository.windowDays]
  /// días) y cuántos se recordaron (Difícil o mejor).
  final int reviews;
  final int recalled;

  /// Los mismos datos en los últimos [AttributesRepository.recentDays] días.
  final int recentReviews;
  final int recentRecalled;

  /// Mazos cuyo nombre coincide (las etiquetas se cuentan aparte).
  final List<String> deckNames;
  final List<String> deckIds;
  final double targetRetention;

  double? get retention => reviews == 0 ? null : recalled / reviews;

  int get olderReviews => reviews - recentReviews;

  /// Diferencia de retención reciente frente a la anterior (puntos sobre 1),
  /// solo si ambas partes tienen al menos 10 repasos.
  double? get trend {
    if (recentReviews < 10 || olderReviews < 10) return null;
    return recentRecalled / recentReviews - (recalled - recentRecalled) / olderReviews;
  }

  /// Texto con la evidencia usada (se muestra tal cual en la app).
  String get evidence {
    if (!spec.measurableNow) return 'Se medirá con ${spec.measuredLater}.';
    if (spec.simulator) {
      final base = '$reviews decisiones en el simulador clínico (Guardia médica e Investigación) en los '
          'últimos ${AttributesRepository.windowDays} días';
      if (status == AttributeStatus.insufficient) {
        return '$base. Hacen falta al menos ${AttributesRepository.minDecisions} para estimarlo.';
      }
      return '$base: acertaste ${(retention! * 100).round()} %. Sólido desde 85 %; en consolidación desde 70 %.';
    }
    final what = spec.allDecks
        ? 'repasos de tarjetas maduras (intervalo anterior de ${spec.minPreviousIntervalDays} días o más)'
        : 'repasos de tarjetas en mazos o con etiquetas que contienen '
            '${spec.keywords.map((k) => '«$k»').join(', ')}';
    final base = '$reviews $what en los últimos ${AttributesRepository.windowDays} días';
    final r = retention;
    if (status == AttributeStatus.insufficient) {
      return '$base. Hacen falta al menos ${AttributesRepository.minReviews} para estimarlo.';
    }
    return '$base: recordaste ${(r! * 100).round()} %. '
        'Tu retención deseada en FSRS es ${(targetRetention * 100).round()} %.';
  }

  String? get recommendation => switch (status) {
        AttributeStatus.reinforce =>
          'Practica las más difíciles de estos mazos y revisa por qué las olvidas.',
        AttributeStatus.consolidating => 'Mantén los repasos al día: vas por buen camino.',
        AttributeStatus.solid => 'Buen dominio. Ponlo a prueba en contextos nuevos (casos, combates).',
        AttributeStatus.insufficient when spec.simulator =>
          'Haz casos de Guardia médica o Investigación (primero revísalos y apruébalos).',
        AttributeStatus.insufficient => spec.allDecks
            ? 'Sigue repasando: tus tarjetas aún no han llegado a intervalos largos.'
            : 'Etiqueta o nombra tus mazos con alguna de las palabras clave para medirlo.',
        AttributeStatus.notMeasured => null,
      };
}

/// Calcula los atributos con la retención observada (no con estimaciones).
class AttributesRepository {
  AttributesRepository(this._db);

  final RepasaDatabase _db;

  static const windowDays = 90;
  static const recentDays = 30;
  static const minReviews = 20;

  /// Decisiones mínimas del simulador para estimar.
  static const minDecisions = 10;

  Future<List<AttributeResult>> compute({required StudyPreferences prefs}) async {
    final tree = await _db.decks.tree();
    final nowMs = _db.clock.nowUtc().millisecondsSinceEpoch;
    final since = nowMs - windowDays * Duration.millisecondsPerDay;
    final recent = nowMs - recentDays * Duration.millisecondsPerDay;
    final target = prefs.scheduler.desiredRetention;
    final out = <AttributeResult>[];

    for (final spec in AttributeSpec.all) {
      if (!spec.measurableNow) {
        out.add(AttributeResult(spec: spec, status: AttributeStatus.notMeasured, targetRetention: target));
        continue;
      }
      if (spec.simulator) {
        final d = await _db.clinical.decisions(sinceMs: since, recentMs: recent);
        final AttributeStatus status;
        if (d.total < minDecisions) {
          status = AttributeStatus.insufficient;
        } else {
          final acc = d.correct / d.total;
          status = acc >= 0.85
              ? AttributeStatus.solid
              : acc >= 0.70
                  ? AttributeStatus.consolidating
                  : AttributeStatus.reinforce;
        }
        out.add(AttributeResult(
          spec: spec,
          status: status,
          reviews: d.total,
          recalled: d.correct,
          recentReviews: d.recentTotal,
          recentRecalled: d.recentCorrect,
          targetRetention: target,
        ));
        continue;
      }
      final deckIds = <String>[];
      final deckNames = <String>[];
      if (!spec.allDecks) {
        for (final node in tree.flatten()) {
          final full = tree.fullName(node.deck.id).toLowerCase();
          if (spec.keywords.any(full.contains)) {
            deckIds.add(node.deck.id);
            if (spec.keywords.any(node.deck.name.toLowerCase().contains)) deckNames.add(node.deck.name);
          }
        }
      }
      final args = <Object?>[recent, recent, since, spec.minPreviousIntervalDays];
      var filter = '';
      if (!spec.allDecks) {
        final tagLikes = [for (final _ in spec.keywords) 'lower(t.tag) LIKE ?'];
        final deckClause = deckIds.isEmpty ? '0' : 'c.deck_id IN (${placeholders(deckIds.length)})';
        filter = 'AND ($deckClause OR EXISTS (SELECT 1 FROM note_tags t '
            'WHERE t.note_id = c.note_id AND (${tagLikes.join(' OR ')}))) ';
        args
          ..addAll(deckIds)
          ..addAll([for (final k in spec.keywords) '%$k%']);
      }
      final rows = await _db.executor.select(
        'WITH x AS (SELECT l.card_id, l.rating, l.state_before, l.reviewed_at, '
        'LAG(l.interval_days) OVER (PARTITION BY l.card_id ORDER BY l.reviewed_at, l.id) AS prev_ivl '
        "FROM review_logs l WHERE l.kind = 'review' AND l.undone = 0 AND l.rating IS NOT NULL) "
        'SELECT COUNT(*) AS n, SUM(CASE WHEN x.rating >= 2 THEN 1 ELSE 0 END) AS ok, '
        'SUM(CASE WHEN x.reviewed_at >= ? THEN 1 ELSE 0 END) AS n_recent, '
        'SUM(CASE WHEN x.reviewed_at >= ? AND x.rating >= 2 THEN 1 ELSE 0 END) AS ok_recent '
        'FROM x JOIN cards c ON c.id = x.card_id JOIN notes n ON n.id = c.note_id '
        'WHERE c.deleted = 0 AND n.deleted = 0 AND x.state_before = 2 AND x.reviewed_at >= ? '
        'AND COALESCE(x.prev_ivl, 0) >= ? '
        '$filter',
        args,
      );
      final r = rows.first;
      final n = r.intOrNull('n') ?? 0;
      final ok = r.intOrNull('ok') ?? 0;
      final AttributeStatus status;
      if (n < minReviews) {
        status = AttributeStatus.insufficient;
      } else {
        final retention = ok / n;
        status = retention >= target - 0.03
            ? AttributeStatus.solid
            : retention >= target - 0.12
                ? AttributeStatus.consolidating
                : AttributeStatus.reinforce;
      }
      out.add(AttributeResult(
        spec: spec,
        status: status,
        reviews: n,
        recalled: ok,
        recentReviews: r.intOrNull('n_recent') ?? 0,
        recentRecalled: r.intOrNull('ok_recent') ?? 0,
        deckNames: deckNames,
        deckIds: deckIds,
        targetRetention: target,
      ));
    }
    return out;
  }
}
