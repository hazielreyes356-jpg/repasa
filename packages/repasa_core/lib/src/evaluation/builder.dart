import 'dart:math' as math;

import 'package:meta/meta.dart';

import 'config.dart';
import 'question.dart';

/// Pregunta disponible para un examen (del banco o generada).
@immutable
class ExamCandidate {
  const ExamCandidate({
    required this.snapshot,
    this.questionId,
    this.cardId,
    this.caseId,
    this.contentHash = '',
    this.createdAt = 0,
  });

  factory ExamCandidate.fromQuestion(BankQuestion q, {QuestionCase? questionCase}) =>
      ExamCandidate(
        snapshot: QuestionSnapshot.of(q, questionCase: questionCase),
        questionId: q.id.isEmpty ? null : q.id,
        cardId: q.sourceCardId,
        caseId: q.caseId,
        contentHash: q.contentHash,
        createdAt: q.createdAt,
      );

  final QuestionSnapshot snapshot;
  final String? questionId;
  final String? cardId;
  final String? caseId;
  final String contentHash;
  final int createdAt;
}

/// Pregunta elegida, con el orden en que se mostrarán sus opciones.
@immutable
class PlannedItem {
  const PlannedItem({
    required this.snapshot,
    required this.optionsOrder,
    this.questionId,
    this.cardId,
  });

  final QuestionSnapshot snapshot;
  final List<String> optionsOrder;
  final String? questionId;
  final String? cardId;
}

/// Resultado de la selección: las preguntas y cuántas había de verdad.
@immutable
class EvalPlan {
  const EvalPlan({
    required this.items,
    required this.available,
    required this.requested,
    this.notes = const [],
  });

  final List<PlannedItem> items;

  /// Preguntas reales que cumplían los filtros.
  final int available;
  final int requested;

  /// Avisos para el usuario (p. ej. especialidades con menos preguntas de
  /// las pedidas). El examen nunca se rellena con preguntas inventadas.
  final List<String> notes;

  bool get isShort => items.length < requested;
}

/// Selecciona y ordena las preguntas de un examen. Determinista dado el
/// generador aleatorio (las pruebas usan una semilla fija).
abstract final class ExamBuilder {
  static EvalPlan build(
    List<ExamCandidate> pool,
    EvalConfig config, {
    required math.Random random,
  }) {
    final unique = _dedupe(pool);
    final want = config.count;
    final notes = <String>[];
    List<ExamCandidate> chosen;

    if (config.mode == EvalMode.cases) {
      chosen = _byCases(unique, want, config.shuffleQuestions, random, notes);
    } else {
      switch (config.distribution) {
        case EvalDistribution.random:
          chosen = ([...unique]..shuffle(random)).take(want).toList();
        case EvalDistribution.balanced:
          chosen = _balanced(unique, want, random, (c) => c.snapshot.topicKey);
        case EvalDistribution.bySpecialty:
          chosen = config.specialtyWeights.isEmpty
              ? _balanced(unique, want, random, _specialtyOf)
              : _weighted(unique, want, config.specialtyWeights, random, notes);
      }
      if (!config.shuffleQuestions) {
        chosen.sort((a, b) {
          final t = a.snapshot.topicKey.compareTo(b.snapshot.topicKey);
          return t != 0 ? t : a.createdAt.compareTo(b.createdAt);
        });
      } else if (config.distribution != EvalDistribution.random) {
        chosen.shuffle(random);
      }
    }

    chosen = groupProgressive(chosen);

    if (chosen.length < want) {
      notes.add('Solo hay ${chosen.length} preguntas que cumplen los filtros '
          '(pediste $want). No se rellena con preguntas repetidas ni inventadas.');
    }

    final items = [
      for (final c in chosen)
        PlannedItem(
          snapshot: c.snapshot,
          questionId: c.questionId,
          cardId: c.cardId,
          optionsOrder: optionsOrder(c.snapshot, shuffle: config.shuffleOptions, random: random),
        ),
    ];
    return EvalPlan(
      items: items,
      available: unique.length,
      requested: want,
      notes: notes,
    );
  }

  /// Orden de presentación de las opciones. Barajar NO cambia cuál es la
  /// correcta: se guardan las claves originales.
  static List<String> optionsOrder(
    QuestionSnapshot s, {
    required bool shuffle,
    required math.Random random,
  }) {
    final keys = [for (final o in s.options) o.key];
    if (shuffle) keys.shuffle(random);
    return keys;
  }

  static String _specialtyOf(ExamCandidate c) {
    final s = c.snapshot.specialty.trim();
    return s.isEmpty ? 'Sin especialidad' : s;
  }

  /// Quita repetidas: misma pregunta del banco o mismo contenido (una
  /// generada igual a una del banco cede su lugar a la del banco).
  static List<ExamCandidate> _dedupe(List<ExamCandidate> pool) {
    final sorted = [...pool]..sort((a, b) {
        final aa = a.questionId != null ? 0 : 1;
        final bb = b.questionId != null ? 0 : 1;
        return aa.compareTo(bb);
      });
    final ids = <String>{};
    final hashes = <String>{};
    final out = <ExamCandidate>[];
    for (final c in sorted) {
      final id = c.questionId ?? 'card:${c.cardId}';
      if (!ids.add(id)) continue;
      if (c.contentHash.isNotEmpty && !hashes.add(c.contentHash)) continue;
      out.add(c);
    }
    return out;
  }

  /// Reparto por grupos en turnos (todas los temas aparecen antes de repetir
  /// tema).
  static List<ExamCandidate> _balanced(
    List<ExamCandidate> pool,
    int want,
    math.Random random,
    String Function(ExamCandidate) keyOf,
  ) {
    final groups = <String, List<ExamCandidate>>{};
    for (final c in pool) {
      groups.putIfAbsent(keyOf(c), () => []).add(c);
    }
    final keys = groups.keys.toList()..sort();
    keys.shuffle(random);
    for (final k in keys) {
      groups[k]!.shuffle(random);
    }
    final out = <ExamCandidate>[];
    var round = 0;
    while (out.length < want) {
      var added = false;
      for (final k in keys) {
        final g = groups[k]!;
        if (round < g.length && out.length < want) {
          out.add(g[round]);
          added = true;
        }
      }
      if (!added) break;
      round++;
    }
    return out;
  }

  /// Reparto por especialidad con pesos definidos por el usuario (método
  /// del mayor resto). Las especialidades sin pesos no entran.
  static List<ExamCandidate> _weighted(
    List<ExamCandidate> pool,
    int want,
    Map<String, int> weights,
    math.Random random,
    List<String> notes,
  ) {
    final total = weights.values.fold(0, (a, b) => a + b);
    if (total <= 0) return [];
    final names = weights.keys.toList()..sort();
    final quotas = <String, int>{};
    final remainders = <(String, double)>[];
    var assigned = 0;
    for (final n in names) {
      final exact = want * weights[n]! / total;
      final q = exact.floor();
      quotas[n] = q;
      assigned += q;
      remainders.add((n, exact - q));
    }
    remainders.sort((a, b) {
      final c = b.$2.compareTo(a.$2);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    for (var i = 0; assigned < want && i < remainders.length; i++, assigned++) {
      quotas[remainders[i].$1] = quotas[remainders[i].$1]! + 1;
    }
    final bySpecialty = <String, List<ExamCandidate>>{};
    for (final c in pool) {
      final key = _matchName(_specialtyOf(c), names);
      if (key != null) bySpecialty.putIfAbsent(key, () => []).add(c);
    }
    final out = <ExamCandidate>[];
    for (final n in names) {
      final g = [...?bySpecialty[n]]..shuffle(random);
      final q = quotas[n]!;
      if (g.length < q) {
        notes.add('$n: hay ${g.length} de $q preguntas pedidas.');
      }
      out.addAll(g.take(q));
    }
    return out;
  }

  static String? _matchName(String value, List<String> names) {
    final v = value.trim().toLowerCase();
    for (final n in names) {
      if (n.trim().toLowerCase() == v) return n;
    }
    return null;
  }

  /// Orden dentro de un caso: etapa, posición y fecha de creación.
  static int _inCase(ExamCandidate a, ExamCandidate b) {
    final s = a.snapshot.caseStage.compareTo(b.snapshot.caseStage);
    if (s != 0) return s;
    final o = a.snapshot.caseOrder.compareTo(b.snapshot.caseOrder);
    return o != 0 ? o : a.createdAt.compareTo(b.createdAt);
  }

  /// Las preguntas de un mismo caso progresivo van juntas y por etapas, en
  /// el lugar de la primera: la información de una etapa no debe aparecer
  /// antes que las preguntas de la etapa anterior.
  static List<ExamCandidate> groupProgressive(List<ExamCandidate> list) {
    final groups = <String, List<ExamCandidate>>{};
    for (final c in list) {
      final id = c.caseId ?? c.snapshot.caseData?.id;
      if (id == null || !c.snapshot.progressiveCase) continue;
      groups.putIfAbsent(id, () => []).add(c);
    }
    if (groups.values.every((g) => g.length < 2)) return list;
    for (final g in groups.values) {
      g.sort(_inCase);
    }
    final out = <ExamCandidate>[];
    final placed = <String>{};
    for (final c in list) {
      final id = c.caseId ?? c.snapshot.caseData?.id;
      final g = id == null ? null : groups[id];
      if (g == null || id == null) {
        out.add(c);
      } else if (placed.add(id)) {
        out.addAll(g);
      }
    }
    return out;
  }

  /// Tribunal Clínico: casos completos, cada uno con sus preguntas seguidas
  /// en su orden original (por etapas en los casos progresivos).
  static List<ExamCandidate> _byCases(
    List<ExamCandidate> pool,
    int want,
    bool shuffleCases,
    math.Random random,
    List<String> notes,
  ) {
    final byCase = <String, List<ExamCandidate>>{};
    for (final c in pool) {
      final id = c.caseId;
      if (id == null) continue;
      byCase.putIfAbsent(id, () => []).add(c);
    }
    for (final g in byCase.values) {
      g.sort(_inCase);
    }
    final caseIds = byCase.keys.toList()
      ..sort((a, b) => byCase[a]!.first.createdAt.compareTo(byCase[b]!.first.createdAt));
    if (shuffleCases) caseIds.shuffle(random);
    final out = <ExamCandidate>[];
    for (final id in caseIds) {
      final g = byCase[id]!;
      if (out.length + g.length <= want) out.addAll(g);
    }
    if (out.isEmpty && caseIds.isNotEmpty) {
      // Ningún caso cabe entero: se toma el más corto completo (un caso no
      // se parte).
      final shortest = caseIds.reduce((a, b) => byCase[a]!.length <= byCase[b]!.length ? a : b);
      out.addAll(byCase[shortest]!);
      notes.add('El caso más corto tiene ${out.length} preguntas; se incluye completo.');
    }
    return out;
  }
}
