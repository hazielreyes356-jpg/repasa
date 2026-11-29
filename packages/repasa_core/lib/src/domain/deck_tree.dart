import 'models.dart';

/// Nodo del árbol de mazos.
class DeckNode {
  DeckNode(this.deck, this.depth);

  final Deck deck;
  final int depth;
  final List<DeckNode> children = [];
}

/// Árbol jerárquico construido a partir de la lista plana de mazos.
///
/// Los mazos cuyo padre no existe (o fue borrado, o crearía un ciclo por
/// datos inconsistentes) se tratan como raíces, para que nunca se pierdan.
class DeckTree {
  DeckTree(List<Deck> decks) {
    for (final d in decks) {
      _decks[d.id] = d;
    }
    for (final d in _sorted(decks)) {
      if (!_isRoot(d) || _nodes.containsKey(d.id)) continue;
      final node = DeckNode(d, 0);
      roots.add(node);
      _attach(node, {d.id});
    }
  }

  final Map<String, Deck> _decks = {};
  final List<DeckNode> roots = [];
  final Map<String, DeckNode> _nodes = {};

  bool _isRoot(Deck d) {
    final p = d.parentId;
    if (p == null || !_decks.containsKey(p)) return true;
    // Detección de ciclos en datos corruptos: si subiendo volvemos a d.
    final seen = <String>{d.id};
    String? cur = p;
    while (cur != null) {
      if (!seen.add(cur)) return true;
      cur = _decks[cur]?.parentId;
      if (cur != null && !_decks.containsKey(cur)) break;
    }
    return false;
  }

  void _attach(DeckNode node, Set<String> path) {
    _nodes[node.deck.id] = node;
    final kids = _sorted(_decks.values.where((c) => c.parentId == node.deck.id));
    for (final c in kids) {
      if (path.contains(c.id) || _nodes.containsKey(c.id)) continue;
      final child = DeckNode(c, node.depth + 1);
      node.children.add(child);
      _attach(child, {...path, c.id});
    }
  }

  static List<Deck> _sorted(Iterable<Deck> decks) => decks.toList()
    ..sort((a, b) {
      final c = a.position.compareTo(b.position);
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  DeckNode? node(String id) => _nodes[id];

  Deck? deck(String id) => _decks[id];

  /// IDs del mazo y todos sus descendientes.
  Set<String> subtreeIds(String id) {
    final n = _nodes[id];
    if (n == null) return {};
    final out = <String>{};
    void walk(DeckNode x) {
      out.add(x.deck.id);
      for (final c in x.children) {
        walk(c);
      }
    }

    walk(n);
    return out;
  }

  /// Nombre completo con jerarquía: "Medicina::Cirugía clínica".
  String fullName(String id, {String separator = '::'}) {
    final parts = <String>[];
    final seen = <String>{};
    String? cur = id;
    while (cur != null && seen.add(cur)) {
      final d = _decks[cur];
      if (d == null) break;
      parts.add(d.name);
      final n = _nodes[cur];
      cur = (n != null && n.depth == 0) ? null : d.parentId;
    }
    return parts.reversed.join(separator);
  }

  /// `true` si mover [id] bajo [newParentId] crearía un ciclo.
  bool wouldCreateCycle(String id, String? newParentId) {
    if (newParentId == null) return false;
    return subtreeIds(id).contains(newParentId);
  }

  /// Recorrido en preorden (para listas con sangría).
  List<DeckNode> flatten() {
    final out = <DeckNode>[];
    void walk(DeckNode n) {
      out.add(n);
      for (final c in n.children) {
        walk(c);
      }
    }

    for (final r in roots) {
      walk(r);
    }
    return out;
  }
}
