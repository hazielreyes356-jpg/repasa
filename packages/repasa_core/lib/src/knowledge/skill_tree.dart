import 'package:meta/meta.dart';

import '../data/cards_repository.dart';
import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/deck_tree.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../scheduling/fsrs_scheduler.dart';
import 'district_map.dart';

/// Estado de una habilidad (distrito, mazo o tema). Sale solo de datos
/// reales de FSRS: cobertura, recuerdo estimado hoy y estabilidad. No
/// bloquea nada: es una lectura del progreso, no un permiso para estudiar.
enum SkillState {
  empty('Sin tarjetas', 'No tiene tarjetas activas (sin contar las suspendidas ni los mazos archivados).'),
  unexplored('Sin explorar', 'Aún no has estudiado ninguna de sus tarjetas.'),
  learning('Aprendiendo', 'Has visto menos de la mitad de sus tarjetas, o la mayoría sigue en aprendizaje.'),
  progressing('En progreso', 'Ya lo estudias y lo recuerdas, pero todavía no está consolidado.'),
  mastered('Dominado', 'Has visto al menos el 90 % de sus tarjetas, las recuerdas en promedio al 90 % o más '
      'según FSRS y su estabilidad media es de 21 días o más.'),
  atRisk('En riesgo', 'Tu recuerdo estimado por FSRS bajó del 80 %: hay repasos atrasados.');

  const SkillState(this.label, this.rule);
  final String label;

  /// Explicación de cuándo se da (se muestra en la leyenda).
  final String rule;
}

/// Umbrales de los estados.
abstract final class SkillRules {
  static const masteredCoverage = 0.9;
  static const masteredRecall = 0.9;
  static const masteredStabilityDays = 21.0;
  static const riskRecall = 0.8;
  static const learningCoverage = 0.5;

  static SkillState stateOf(SkillStats s) {
    if (s.total == 0) return SkillState.empty;
    if (s.studied == 0) return SkillState.unexplored;
    final recall = s.recall;
    if (recall != null && recall < riskRecall) return SkillState.atRisk;
    final stability = s.meanStabilityDays;
    if (s.coverage >= masteredCoverage &&
        recall != null &&
        recall >= masteredRecall &&
        stability != null &&
        stability >= masteredStabilityDays) {
      return SkillState.mastered;
    }
    if (s.coverage < learningCoverage || s.learning * 2 > s.studied) return SkillState.learning;
    return SkillState.progressing;
  }
}

/// Cifras de un conjunto de tarjetas activas.
class SkillStats {
  int total = 0;

  /// Ya vistas (no nuevas).
  int studied = 0;

  /// En aprendizaje o reaprendizaje.
  int learning = 0;

  /// Estudiadas que vencen hoy o antes.
  int due = 0;
  double _recallSum = 0;
  int _recallN = 0;
  double _stabilitySum = 0;
  int _stabilityN = 0;

  int get newCount => total - studied;
  double get coverage => total == 0 ? 0 : studied / total;

  /// Recuerdo medio estimado hoy por FSRS (null = ninguna estudiada).
  double? get recall => _recallN == 0 ? null : _recallSum / _recallN;

  /// Estabilidad media en días (null = ninguna con estabilidad).
  double? get meanStabilityDays => _stabilityN == 0 ? null : _stabilitySum / _stabilityN;

  SkillState get state => SkillRules.stateOf(this);

  void addCard(CardSchedule s, {required double? recall, required bool due}) {
    total++;
    if (s.state == CardState.newCard) return;
    studied++;
    if (s.state == CardState.learning || s.state == CardState.relearning) learning++;
    if (due) this.due++;
    if (recall != null) {
      _recallSum += recall;
      _recallN++;
    }
    final st = s.stability;
    if (st != null) {
      _stabilitySum += st;
      _stabilityN++;
    }
  }

  void addAll(SkillStats o) {
    total += o.total;
    studied += o.studied;
    learning += o.learning;
    due += o.due;
    _recallSum += o._recallSum;
    _recallN += o._recallN;
    _stabilitySum += o._stabilitySum;
    _stabilityN += o._stabilityN;
  }
}

enum SkillNodeKind { district, deck, tag }

/// Nodo del árbol de habilidades.
class SkillNode {
  SkillNode({
    required this.id,
    required this.title,
    required this.kind,
    required this.stats,
    this.deckId,
    this.tag,
    this.cardIds = const [],
  });

  final String id;
  final String title;
  final SkillNodeKind kind;
  final SkillStats stats;

  /// Mazo del nodo (nodos de mazo) o mazo que contiene el tema (nodos de tema).
  final String? deckId;

  /// Etiqueta raíz del tema (nodos de tema).
  final String? tag;

  /// Tarjetas del tema (solo nodos de tema; para practicarlas).
  final List<String> cardIds;
  final List<SkillNode> children = [];

  SkillState get state => stats.state;

  /// Todos los nodos de debajo (sin este), en orden.
  Iterable<SkillNode> get descendants sync* {
    for (final c in children) {
      yield c;
      yield* c.descendants;
    }
  }
}

/// Distrito del mapa con sus cifras.
@immutable
class DistrictOverview {
  const DistrictOverview({required this.district, required this.stats, required this.deckIds});
  final DistrictEntry district;
  final SkillStats stats;

  /// Mazos enlazados que siguen existiendo (sin los borrados).
  final List<String> deckIds;
}

/// Calcula el árbol de habilidades y las cifras del mapa (solo lectura).
class SkillTreeRepository {
  SkillTreeRepository(this._db);

  final RepasaDatabase _db;

  /// Temas por mazo como máximo.
  static const maxTagNodes = 12;

  static const _skillCols = 'c.id, c.deck_id, c.state, c.step, c.stability, c.difficulty, c.due, c.last_review, '
      'c.reps, c.lapses';
  static const _skillFrom = 'FROM cards c JOIN notes n ON n.id = c.note_id JOIN decks k ON k.id = c.deck_id '
      'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 AND k.deleted = 0 AND k.archived = 0';

  /// Cifras propias de cada mazo (sin sus submazos).
  Future<Map<String, SkillStats>> statsByDeck({required StudyPreferences prefs}) async {
    final rows = await _db.executor.select('SELECT $_skillCols $_skillFrom', const []);
    final scheduler = RepasaScheduler(prefs.scheduler);
    final now = _db.clock.nowUtc();
    final dayEnd = _dayEnd(prefs);
    final out = <String, SkillStats>{};
    for (final r in rows) {
      final s = CardsRepository.scheduleFromRow(r);
      out.putIfAbsent(r.str('deck_id'), SkillStats.new).addCard(
            s,
            recall: s.state == CardState.newCard ? null : scheduler.retrievability(s, now),
            due: s.dueMs < dayEnd,
          );
    }
    return out;
  }

  int _dayEnd(StudyPreferences prefs) =>
      _db.dayCalculator(prefs.dayStartHour).endOfStudyDay(_db.clock.nowUtc()).millisecondsSinceEpoch;

  /// Mazos de [ids] sin repetir los que ya están dentro de otro de la lista.
  static List<String> topmost(DeckTree tree, Iterable<String> ids) {
    final valid = [for (final id in ids) if (tree.deck(id) != null) id];
    final out = <String>[];
    for (final id in valid) {
      final covered = valid.any((o) => o != id && tree.subtreeIds(o).contains(id));
      if (!covered && !out.contains(id)) out.add(id);
    }
    return out;
  }

  /// Cifras de un mazo con sus submazos.
  static SkillStats rollUp(DeckTree tree, Map<String, SkillStats> perDeck, Iterable<String> deckIds) {
    final s = SkillStats();
    final seen = <String>{};
    for (final id in deckIds) {
      for (final d in tree.subtreeIds(id)) {
        if (seen.add(d)) {
          final own = perDeck[d];
          if (own != null) s.addAll(own);
        }
      }
    }
    return s;
  }

  /// Distritos del mapa con sus cifras.
  Future<List<DistrictOverview>> overview(DistrictMap map, {required StudyPreferences prefs}) async {
    final tree = await _db.decks.tree();
    final perDeck = await statsByDeck(prefs: prefs);
    final out = <DistrictOverview>[];
    for (final d in map.entries) {
      final ids = topmost(tree, d.deckIds);
      out.add(DistrictOverview(district: d, stats: rollUp(tree, perDeck, ids), deckIds: ids));
    }
    return out;
  }

  /// Árbol de habilidades de un distrito: sus mazos, los submazos y, en los
  /// mazos sin submazos, los temas según la primera parte de las etiquetas
  /// (`cardio::arritmias` → «cardio»).
  Future<SkillNode> districtTree(DistrictEntry district, {required StudyPreferences prefs}) async {
    final tree = await _db.decks.tree();
    final roots = topmost(tree, district.deckIds);
    final all = <String>{for (final id in roots) ...tree.subtreeIds(id)};
    final perDeck = <String, SkillStats>{};
    // Temas por mazo hoja: etiqueta raíz → cifras y tarjetas.
    final tagStats = <String, Map<String, SkillStats>>{};
    final tagCards = <String, Map<String, List<String>>>{};
    final leaves = {for (final id in all) if ((tree.node(id)?.children ?? const []).isEmpty) id};
    if (all.isNotEmpty) {
      final ids = all.toList();
      final skillMarks = List.filled(ids.length, '?').join(', ');
      final rows = await _db.executor.select(
        'SELECT $_skillCols, n.tags $_skillFrom AND c.deck_id IN ($skillMarks)',
        ids,
      );
      final scheduler = RepasaScheduler(prefs.scheduler);
      final now = _db.clock.nowUtc();
      final dayEnd = _dayEnd(prefs);
      for (final r in rows) {
        final s = CardsRepository.scheduleFromRow(r);
        final recall = s.state == CardState.newCard ? null : scheduler.retrievability(s, now);
        final due = s.dueMs < dayEnd;
        final deckId = r.str('deck_id');
        perDeck.putIfAbsent(deckId, SkillStats.new).addCard(s, recall: recall, due: due);
        if (!leaves.contains(deckId)) continue;
        for (final root in topicTags(r.str('tags').split(' '))) {
          tagStats.putIfAbsent(deckId, () => {}).putIfAbsent(root, SkillStats.new).addCard(s, recall: recall, due: due);
          tagCards.putIfAbsent(deckId, () => {}).putIfAbsent(root, () => []).add(r.str('id'));
        }
      }
    }

    SkillNode deckNode(String id) {
      final node = SkillNode(
        id: 'deck:$id',
        title: tree.deck(id)!.name,
        kind: SkillNodeKind.deck,
        stats: rollUp(tree, perDeck, [id]),
        deckId: id,
      );
      final children = tree.node(id)?.children ?? const [];
      for (final child in children) {
        if (!child.deck.archived) node.children.add(deckNode(child.deck.id));
      }
      if (children.isEmpty) {
        final topics = tagStats[id] ?? const {};
        final total = node.stats.total;
        final groups = topics.entries.where((e) => e.value.total >= 2).toList()
          ..sort((a, b) {
            final c = b.value.total.compareTo(a.value.total);
            return c != 0 ? c : a.key.compareTo(b.key);
          });
        // Un solo tema que abarca todo el mazo no aporta nada.
        final useful = !(groups.length == 1 && groups.first.value.total == total);
        if (useful) {
          for (final e in groups.take(maxTagNodes)) {
            node.children.add(SkillNode(
              id: 'tag:$id:${e.key}',
              title: e.key,
              kind: SkillNodeKind.tag,
              stats: e.value,
              deckId: id,
              tag: e.key,
              cardIds: tagCards[id]![e.key]!,
            ));
          }
        }
      }
      return node;
    }

    final root = SkillNode(
      id: 'district:${district.id}',
      title: district.name,
      kind: SkillNodeKind.district,
      stats: rollUp(tree, perDeck, roots),
    );
    for (final id in roots) {
      root.children.add(deckNode(id));
    }
    return root;
  }

  /// Etiquetas raíz que sirven como tema (sin las de control como
  /// `error::…` ni `leech`), sin repetir.
  static Set<String> topicTags(Iterable<String> tags) {
    final out = <String>{};
    for (final raw in tags) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      final lower = t.toLowerCase();
      if (lower.startsWith('error::') || lower == 'leech' || lower == 'marked') continue;
      final root = t.split('::').first;
      if (root.isNotEmpty) out.add(root);
    }
    return out;
  }
}
