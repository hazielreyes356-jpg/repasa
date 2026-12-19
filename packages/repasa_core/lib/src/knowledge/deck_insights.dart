import 'package:meta/meta.dart';

import '../data/cards_repository.dart';
import '../data/database.dart';
import '../db/sql_executor.dart';
import '../domain/deck_tree.dart';
import '../domain/models.dart';
import '../domain/preferences.dart';
import '../scheduling/fsrs_scheduler.dart';
import 'skill_tree.dart';

/// Tipo de una sesión en la actividad de un mazo.
enum DeckSessionKind {
  study('Sesión de estudio (FSRS)'),
  practice('Práctica (sin cambiar intervalos)'),
  survival('Supervivencia');

  const DeckSessionKind(this.label);
  final String label;
}

/// Una sesión de la actividad de un mazo: respuestas seguidas sin pausas de
/// más de [DeckInsightsRepository.sessionGap].
@immutable
class DeckSession {
  const DeckSession({
    required this.startMs,
    required this.endMs,
    required this.answered,
    required this.recalled,
    required this.kind,
  });

  final int startMs;
  final int endMs;
  final int answered;

  /// Respuestas que no fueron «Muy difícil».
  final int recalled;
  final DeckSessionKind kind;

  double get recallRate => answered == 0 ? 0 : recalled / answered;
}

/// Respuestas de un día en un mazo (para la gráfica de Estadísticas).
@immutable
class DeckDay {
  const DeckDay({required this.day, required this.answered, required this.recalled});

  /// Medianoche local del día.
  final DateTime day;
  final int answered;

  /// Respuestas que no fueron «Muy difícil».
  final int recalled;
}

/// Ficha de un mazo (solo lectura): temario, puntos débiles y actividad. Todo
/// sale de las tarjetas y del historial; nada se guarda.
class DeckInsightsRepository {
  DeckInsightsRepository(this._db);

  final RepasaDatabase _db;

  /// Pausa máxima entre respuestas de una misma sesión.
  static const sessionGap = Duration(minutes: 30);

  /// Temas por mazo como máximo.
  static const maxTopics = 40;

  static const _cols = 'c.id, c.deck_id, c.state, c.step, c.stability, c.difficulty, c.due, c.last_review, '
      'c.reps, c.lapses, n.tags';
  static const _from = 'FROM cards c JOIN notes n ON n.id = c.note_id JOIN decks k ON k.id = c.deck_id '
      'WHERE c.deleted = 0 AND n.deleted = 0 AND c.suspended = 0 AND k.deleted = 0 AND k.archived = 0';

  /// Temario del mazo [deckId]: sus submazos (en su orden) y, en los mazos
  /// sin submazos, los temas según sus etiquetas. Con etiquetas jerárquicas
  /// (`Obstetricia::Tema_10_…`) se baja hasta el primer nivel que de verdad
  /// separa temas, y el siguiente nivel queda como subtemas.
  Future<SkillNode> syllabus(String deckId, {required StudyPreferences prefs}) async {
    final tree = await _db.decks.tree(includeArchived: true);
    final deck = tree.deck(deckId);
    if (deck == null) {
      return SkillNode(id: 'deck:$deckId', title: '', kind: SkillNodeKind.deck, stats: SkillStats(), deckId: deckId);
    }
    final ids = tree.subtreeIds(deckId).toList();
    final perDeck = <String, SkillStats>{};
    final cardsByDeck = <String, List<_TopicCard>>{};
    final scheduler = RepasaScheduler(prefs.scheduler);
    final now = _db.clock.nowUtc();
    final dayEnd = _db.dayCalculator(prefs.dayStartHour).endOfStudyDay(now).millisecondsSinceEpoch;
    for (var i = 0; i < ids.length; i += 400) {
      final chunk = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
      final marks = List.filled(chunk.length, '?').join(', ');
      final rows = await _db.executor.select('SELECT $_cols $_from AND c.deck_id IN ($marks)', chunk);
      for (final r in rows) {
        final s = CardsRepository.scheduleFromRow(r);
        final recall = s.state == CardState.newCard ? null : scheduler.retrievability(s, now);
        final due = s.dueMs < dayEnd;
        final d = r.str('deck_id');
        perDeck.putIfAbsent(d, SkillStats.new).addCard(s, recall: recall, due: due);
        cardsByDeck.putIfAbsent(d, () => []).add(_TopicCard(r.str('id'), s, recall, due, tagPaths(r.str('tags'))));
      }
    }

    SkillNode deckNode(String id) {
      final node = SkillNode(
        id: 'deck:$id',
        title: tree.deck(id)!.name,
        kind: SkillNodeKind.deck,
        stats: SkillTreeRepository.rollUp(tree, perDeck, [id]),
        deckId: id,
      );
      final children = [
        for (final c in tree.node(id)?.children ?? const <DeckNode>[])
          if (!c.deck.archived) c,
      ];
      for (final c in children) {
        node.children.add(deckNode(c.deck.id));
      }
      if (children.isEmpty) node.children.addAll(_topicNodes(id, cardsByDeck[id] ?? const []));
      return node;
    }

    return deckNode(deckId);
  }

  /// Temas (y subtemas) de las tarjetas de un mazo sin submazos.
  static List<SkillNode> _topicNodes(String deckId, List<_TopicCard> cards) {
    final paths = [for (final c in cards) ...c.paths];
    if (paths.isEmpty) return const [];
    // Nivel del tema: se baja mientras todas las etiquetas compartan el mismo
    // segmento y haya algo debajo (como mucho, dos niveles).
    var level = 0;
    while (level < 2) {
      final values = {for (final p in paths) if (p.length > level) p[level]};
      final deeper = paths.any((p) => p.length > level + 1);
      if (values.length == 1 && deeper) {
        level++;
      } else {
        break;
      }
    }
    final topics = <String, _Group>{};
    for (final c in cards) {
      final seenTopic = <String>{};
      final seenSub = <String>{};
      for (final p in c.paths) {
        if (p.length <= level) continue;
        final key = p.sublist(0, level + 1).join('::');
        final g = topics.putIfAbsent(key, () => _Group(p[level]));
        if (seenTopic.add(key)) g.add(c);
        if (p.length > level + 1) {
          final subKey = p.sublist(0, level + 2).join('::');
          final sub = g.subs.putIfAbsent(subKey, () => _Group(p[level + 1]));
          if (seenSub.add(subKey)) sub.add(c);
        }
      }
    }
    final total = cards.length;
    final groups = topics.entries.where((e) => e.value.stats.total >= 2).toList();
    // Un solo tema que abarca todo el mazo no aporta nada.
    if (groups.isEmpty || (groups.length == 1 && groups.first.value.stats.total == total)) return const [];
    groups.sort((a, b) => compareTopics(a.value.title, b.value.title));
    return [
      for (final e in groups.take(maxTopics))
        _node(deckId, e.key, e.value)
          ..children.addAll([
            if (e.value.subs.length >= 2)
              for (final s in (e.value.subs.entries.toList()..sort((a, b) => compareTopics(a.value.title, b.value.title))))
                _node(deckId, s.key, s.value),
          ]),
    ];
  }

  static SkillNode _node(String deckId, String key, _Group g) => SkillNode(
        id: 'tag:$deckId:$key',
        title: prettyTopic(g.title),
        kind: SkillNodeKind.tag,
        stats: g.stats,
        deckId: deckId,
        tag: key,
        cardIds: g.cardIds,
      );

  /// Rutas de las etiquetas de una nota (sin las de control).
  static List<List<String>> tagPaths(String tags) => [
        for (final raw in tags.split(' '))
          if (raw.trim().isNotEmpty && !_isControl(raw.trim()))
            [for (final s in raw.trim().split('::')) if (s.isNotEmpty) s],
      ].where((p) => p.isNotEmpty).toList();

  static bool _isControl(String t) {
    final lower = t.toLowerCase();
    return lower.startsWith('error::') || lower == 'leech' || lower == 'marked';
  }

  static final _numbered = RegExp(
    r'^(tema|unidad|cap[ií]tulo|m[oó]dulo|bloque|parte|semana|clase)\s*(\d+)\s*[-:.]?\s*(.*)$',
    caseSensitive: false,
  );

  /// Nombre legible de una etiqueta: `Tema_10_Hipertension_Preeclampsia` →
  /// «Tema 10 · Hipertension Preeclampsia».
  static String prettyTopic(String raw) {
    final t = raw.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final m = _numbered.firstMatch(t);
    if (m == null) return t;
    final word = m.group(1)!;
    final head = '${word[0].toUpperCase()}${word.substring(1).toLowerCase()} ${int.parse(m.group(2)!)}';
    final rest = m.group(3)!.trim();
    return rest.isEmpty ? head : '$head · $rest';
  }

  /// Orden natural: «Tema 2» antes que «Tema 10».
  static int compareTopics(String a, String b) {
    final na = RegExp(r'\d+').firstMatch(a);
    final nb = RegExp(r'\d+').firstMatch(b);
    if (na != null && nb != null) {
      final pa = a.substring(0, na.start).toLowerCase();
      final pb = b.substring(0, nb.start).toLowerCase();
      if (pa == pb) {
        final c = int.parse(na.group(0)!).compareTo(int.parse(nb.group(0)!));
        if (c != 0) return c;
      }
    }
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  /// Temas más flojos: los del fondo del temario con al menos [minStudied]
  /// tarjetas estudiadas y recuerdo estimado por debajo de [below].
  static List<SkillNode> weakPoints(SkillNode root, {int minStudied = 5, int max = 4, double below = 0.9}) {
    final out = [
      for (final n in root.descendants)
        if (n.children.isEmpty && n.stats.studied >= minStudied && (n.stats.recall ?? 1) < below) n,
    ]..sort((a, b) => a.stats.recall!.compareTo(b.stats.recall!));
    return out.take(max).toList();
  }

  /// Respuestas por día de los últimos [days] días (el último es hoy), con
  /// los submazos. Los repasos deshechos no cuentan. Siempre devuelve [days]
  /// elementos, con ceros en los días sin estudio.
  Future<List<DeckDay>> daily(String deckId, {int days = 14, DateTime? now}) async {
    final today0 = now ?? DateTime.now();
    final today = DateTime(today0.year, today0.month, today0.day);
    final first = DateTime(today.year, today.month, today.day - (days - 1));
    final answered = List<int>.filled(days, 0);
    final recalled = List<int>.filled(days, 0);
    final tree = await _db.decks.tree(includeArchived: true);
    if (tree.deck(deckId) != null) {
      final ids = tree.subtreeIds(deckId).toList();
      for (var i = 0; i < ids.length; i += 400) {
        final chunk = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
        final marks = List.filled(chunk.length, '?').join(', ');
        final rows = await _db.executor.select(
          'SELECT l.reviewed_at, l.rating FROM review_logs l JOIN cards c ON c.id = l.card_id '
          "WHERE l.undone = 0 AND l.rating IS NOT NULL AND l.kind IN ('review', 'cram') "
          'AND l.reviewed_at >= ? AND c.deck_id IN ($marks)',
          [first.millisecondsSinceEpoch, ...chunk],
        );
        for (final r in rows) {
          final t = DateTime.fromMillisecondsSinceEpoch(r.int_('reviewed_at'));
          final d = DateTime(t.year, t.month, t.day);
          final idx = (d.difference(first).inHours / 24).round();
          if (idx < 0 || idx >= days) continue;
          answered[idx]++;
          if (r.int_('rating') >= 2) recalled[idx]++;
        }
      }
    }
    return [
      for (var i = 0; i < days; i++)
        DeckDay(day: DateTime(first.year, first.month, first.day + i), answered: answered[i], recalled: recalled[i]),
    ];
  }

  /// Sesiones recientes del mazo [deckId] con sus submazos (la más reciente
  /// primero). Los repasos deshechos no cuentan.
  Future<List<DeckSession>> sessions(String deckId, {int limit = 20}) async {
    final tree = await _db.decks.tree(includeArchived: true);
    if (tree.deck(deckId) == null) return const [];
    final ids = tree.subtreeIds(deckId).toList();
    final logs = <({int at, int rating, String kind, bool game})>[];
    for (var i = 0; i < ids.length; i += 400) {
      final chunk = ids.sublist(i, i + 400 > ids.length ? ids.length : i + 400);
      final marks = List.filled(chunk.length, '?').join(', ');
      final rows = await _db.executor.select(
        'SELECT l.reviewed_at, l.rating, l.kind, '
        'CASE WHEN EXISTS (SELECT 1 FROM game_events g WHERE g.review_log_id = l.id AND g.undone = 0) '
        'THEN 1 ELSE 0 END AS in_game '
        'FROM review_logs l JOIN cards c ON c.id = l.card_id '
        "WHERE l.undone = 0 AND l.rating IS NOT NULL AND l.kind IN ('review', 'cram') "
        'AND c.deck_id IN ($marks) ORDER BY l.reviewed_at DESC LIMIT 5000',
        chunk,
      );
      for (final r in rows) {
        logs.add((at: r.int_('reviewed_at'), rating: r.int_('rating'), kind: r.str('kind'), game: r.int_('in_game') == 1));
      }
    }
    logs.sort((a, b) => b.at.compareTo(a.at));
    final out = <DeckSession>[];
    var i = 0;
    while (i < logs.length && out.length < limit) {
      final end = logs[i].at;
      var start = end;
      var answered = 0;
      var recalled = 0;
      var games = 0;
      var crams = 0;
      while (i < logs.length && start - logs[i].at <= sessionGap.inMilliseconds) {
        final l = logs[i];
        start = l.at;
        answered++;
        if (l.rating >= 2) recalled++;
        if (l.game) games++;
        if (l.kind == 'cram') crams++;
        i++;
      }
      final kind = games * 2 > answered
          ? DeckSessionKind.survival
          : crams * 2 > answered
              ? DeckSessionKind.practice
              : DeckSessionKind.study;
      out.add(DeckSession(startMs: start, endMs: end, answered: answered, recalled: recalled, kind: kind));
    }
    return out;
  }
}

class _TopicCard {
  _TopicCard(this.id, this.schedule, this.recall, this.due, this.paths);

  final String id;
  final CardSchedule schedule;
  final double? recall;
  final bool due;
  final List<List<String>> paths;
}

class _Group {
  _Group(this.title);

  final String title;
  final SkillStats stats = SkillStats();
  final List<String> cardIds = [];
  final Map<String, _Group> subs = {};

  void add(_TopicCard c) {
    stats.addCard(c.schedule, recall: c.recall, due: c.due);
    cardIds.add(c.id);
  }
}
