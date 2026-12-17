import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Datos de la biblioteca de mazos (fase 4A): todo sale de datos reales.

/// Momentos de cada mazo (próximo repaso y último estudio), sin submazos.
final deckTimesProvider = FutureProvider.autoDispose<Map<String, DeckTimes>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).decks.times();
});

/// Cifras de FSRS de cada mazo (recuerdo estimado), sin submazos.
final deckSkillsProvider = FutureProvider.autoDispose<Map<String, SkillStats>>((ref) async {
  ref.watch(dbRevisionProvider);
  final prefs = await ref.watch(studyPrefsProvider.future);
  return ref.watch(databaseProvider).skills.statsByDeck(prefs: prefs);
});

/// Un mazo tal como se muestra en la biblioteca.
class DeckEntry {
  const DeckEntry({
    required this.overview,
    required this.subject,
    required this.favorite,
    this.recall,
    this.times = const DeckTimes(),
    this.parentName,
  });

  final DeckOverview overview;
  final DeckSubject subject;
  final bool favorite;

  /// Recuerdo medio estimado hoy por FSRS (con submazos); null = sin datos.
  final double? recall;
  final DeckTimes times;

  /// Nombre del mazo padre (para los submazos), o null.
  final String? parentName;

  Deck get deck => overview.node.deck;
  DueCounts get counts => overview.counts;

  /// Hay repasos o tarjetas en aprendizaje esperando ahora mismo.
  bool get pendingNow => counts.review > 0 || counts.learning > 0;
}

/// IDs del mazo de [node] y de todos sus submazos.
Iterable<String> subtreeOf(DeckNode node) sync* {
  yield node.deck.id;
  for (final c in node.children) {
    yield* subtreeOf(c);
  }
}

/// Construye las entradas a partir del resumen de mazos y de los datos que ya
/// estén cargados (los que falten se muestran como «—»).
List<DeckEntry> buildDeckEntries(
  List<DeckOverview> list, {
  required DeckVisuals visuals,
  Map<String, DeckTimes>? times,
  Map<String, SkillStats>? skills,
}) {
  final names = {for (final o in list) o.node.deck.id: o.node.deck.name};
  return [
    for (final o in list) _entry(o, visuals, times, skills, names),
  ];
}

DeckEntry _entry(
  DeckOverview o,
  DeckVisuals visuals,
  Map<String, DeckTimes>? times,
  Map<String, SkillStats>? skills,
  Map<String, String> names,
) {
  final ids = subtreeOf(o.node).toList();
  double? recall;
  if (skills != null) {
    final s = SkillStats();
    for (final id in ids) {
      final own = skills[id];
      if (own != null) s.addAll(own);
    }
    recall = s.recall;
  }
  int? next;
  int? last;
  if (times != null) {
    for (final id in ids) {
      final t = times[id];
      if (t == null) continue;
      final n = t.nextDue;
      final l = t.lastStudied;
      if (n != null && (next == null || n < next)) next = n;
      if (l != null && (last == null || l > last)) last = l;
    }
  }
  final d = o.node.deck;
  return DeckEntry(
    overview: o,
    subject: visuals.subjectFor(d.id, d.name),
    favorite: visuals.isFavorite(d.id),
    recall: recall,
    times: DeckTimes(nextDue: next, lastStudied: last),
    parentName: d.parentId == null ? null : names[d.parentId],
  );
}

/// Orden de la biblioteca.
enum DeckSort {
  recent('Recientes'),
  name('Nombre'),
  pending('Pendientes'),
  progress('Progreso');

  const DeckSort(this.label);
  final String label;
}

/// Compara dos mazos hermanos: favoritos primero y luego por [sort].
int compareDecks(DeckEntry a, DeckEntry b, DeckSort sort) {
  if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
  final byName = a.deck.name.toLowerCase().compareTo(b.deck.name.toLowerCase());
  final c = switch (sort) {
    DeckSort.recent => (b.times.lastStudied ?? -1).compareTo(a.times.lastStudied ?? -1),
    DeckSort.name => 0,
    DeckSort.pending => b.counts.dueTotal.compareTo(a.counts.dueTotal),
    DeckSort.progress => b.overview.progress.compareTo(a.overview.progress),
  };
  if (c != 0) return c;
  // Mismo criterio: se respeta el orden manual de los mazos y luego el nombre.
  final p = a.deck.position.compareTo(b.deck.position);
  return sort == DeckSort.name || p == 0 ? byName : p;
}

/// Mazos en orden de árbol (cada submazo bajo su padre), con hermanos
/// ordenados por [sort]. Los submazos de los mazos en [collapsed] se omiten.
List<DeckEntry> orderedTree(List<DeckEntry> entries, DeckSort sort, {Set<String> collapsed = const {}}) {
  final byId = {for (final e in entries) e.deck.id: e};
  final children = <String?, List<DeckEntry>>{};
  for (final e in entries) {
    final parent = e.deck.parentId;
    final key = parent != null && byId.containsKey(parent) ? parent : null;
    children.putIfAbsent(key, () => []).add(e);
  }
  final out = <DeckEntry>[];
  void walk(String? parent, Set<String> path) {
    final kids = children[parent];
    if (kids == null) return;
    kids.sort((a, b) => compareDecks(a, b, sort));
    for (final k in kids) {
      if (!path.add(k.deck.id)) continue;
      out.add(k);
      if (!collapsed.contains(k.deck.id)) walk(k.deck.id, path);
    }
  }

  walk(null, <String>{});
  return out;
}

/// Mazos que coinciden con la búsqueda [query] (ya normalizada) y la materia
/// [subject], en lista plana ordenada por [sort].
List<DeckEntry> filtered(List<DeckEntry> entries, DeckSort sort, {String query = '', DeckSubject? subject}) {
  final out = [
    for (final e in entries)
      if ((query.isEmpty || Markup.normalizeForSearch(e.deck.name).contains(query) ||
              Markup.normalizeForSearch(e.deck.description).contains(query)) &&
          (subject == null || e.subject == subject))
        e,
  ]..sort((a, b) => compareDecks(a, b, sort));
  return out;
}

/// «Pendientes ahora», «Próximo repaso en 8 h 24 min»…
String nextReviewLabel(DeckEntry e, DateTime now) {
  if (e.pendingNow) return 'Pendientes ahora';
  final next = e.times.nextDue;
  if (next == null) {
    return e.counts.newCount > 0 ? 'Nuevas listas para hoy' : 'Sin repasos programados';
  }
  final wait = DateTime.fromMillisecondsSinceEpoch(next, isUtc: true).difference(now.toUtc());
  if (wait.inMinutes < 1) return 'Pendientes ahora';
  return 'Próximo repaso en ${formatWait(wait)}';
}

/// Espera legible: «12 min», «8 h 24 min», «3 días».
String formatWait(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  if (d.inHours < 24) {
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} h' : '${d.inHours} h $m min';
  }
  final days = (d.inHours / 24).round();
  return days == 1 ? '1 día' : '$days días';
}
