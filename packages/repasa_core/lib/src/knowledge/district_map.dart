import 'package:meta/meta.dart';

import '../data/database.dart';
import '../domain/deck_tree.dart';
import '../domain/models.dart';
import '../domain/personalization.dart';

/// Un distrito del mapa: un nombre y los mazos que agrupa. Es solo una vista:
/// quitar un distrito o un mazo del mapa nunca borra el mazo ni sus tarjetas.
@immutable
class DistrictEntry {
  const DistrictEntry({required this.id, required this.name, required this.deckIds, this.subject});

  final String id;
  final String name;
  final List<String> deckIds;

  /// Ilustración elegida (null = la del primer mazo).
  final DeckSubject? subject;

  static const maxName = 40;

  /// Mensaje de error del nombre, o null si es válido.
  static String? validateName(String name) {
    final n = name.trim();
    if (n.isEmpty) return 'Escribe un nombre.';
    if (n.length > maxName) return 'Máximo $maxName caracteres.';
    return null;
  }

  DistrictEntry copyWith({String? name, List<String>? deckIds, DeckSubject? subject, bool clearSubject = false}) =>
      DistrictEntry(
        id: id,
        name: name ?? this.name,
        deckIds: deckIds ?? this.deckIds,
        subject: clearSubject ? null : (subject ?? this.subject),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'decks': deckIds,
        if (subject != null) 'subject': subject!.name,
      };

  static DistrictEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final name = j['name'];
    if (id is! String || id.isEmpty || name is! String) return null;
    final rawDecks = j['decks'];
    DeckSubject? subject;
    for (final s in DeckSubject.values) {
      if (s.name == j['subject']) subject = s;
    }
    final clean = name.trim();
    return DistrictEntry(
      id: id,
      name: clean.isEmpty
          ? 'Distrito'
          : clean.length > maxName
              ? clean.substring(0, maxName)
              : clean,
      deckIds: [
        if (rawDecks is List)
          for (final d in rawDecks)
            if (d is String && d.isNotEmpty) d,
      ],
      subject: subject,
    );
  }
}

/// Mapa de distritos. Automático (un distrito por mazo principal) hasta que
/// el estudiante lo edita; entonces se guarda tal cual en el ajuste
/// sincronizado `district_map`.
@immutable
class DistrictMap {
  const DistrictMap(this.entries, {this.custom = false});

  final List<DistrictEntry> entries;

  /// `false` = automático: se rehace con los mazos principales actuales.
  final bool custom;

  static const maxDistricts = 40;

  /// Un distrito por cada mazo principal sin archivar.
  factory DistrictMap.auto(DeckTree tree) => DistrictMap([
        for (final n in tree.roots)
          if (!n.deck.archived) DistrictEntry(id: 'deck:${n.deck.id}', name: n.deck.name, deckIds: [n.deck.id]),
      ]);

  DistrictEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Mazos principales sin archivar que ningún distrito incluye (ni entero ni
  /// en parte).
  List<Deck> unlinkedRoots(DeckTree tree) {
    final linked = <String>{for (final e in entries) ...e.deckIds};
    return [
      for (final n in tree.roots)
        if (!n.deck.archived && !tree.subtreeIds(n.deck.id).any(linked.contains)) n.deck,
    ];
  }

  /// Añade o reemplaza [entry]. Un mazo pertenece a un solo distrito: se
  /// quita de los demás.
  DistrictMap withEntry(DistrictEntry entry) {
    final mine = entry.deckIds.toSet();
    final out = <DistrictEntry>[];
    var replaced = false;
    for (final e in entries) {
      if (e.id == entry.id) {
        out.add(entry);
        replaced = true;
      } else {
        out.add(e.copyWith(deckIds: [for (final d in e.deckIds) if (!mine.contains(d)) d]));
      }
    }
    if (!replaced) {
      if (out.length >= maxDistricts) throw StateError('El mapa admite como máximo $maxDistricts distritos.');
      out.add(entry);
    }
    return DistrictMap(out, custom: true);
  }

  /// Quita el distrito del mapa (sus mazos no se tocan).
  DistrictMap without(String id) => DistrictMap([for (final e in entries) if (e.id != id) e], custom: true);

  /// Mueve el distrito [delta] posiciones.
  DistrictMap moved(String id, int delta) {
    final list = [...entries];
    final i = list.indexWhere((e) => e.id == id);
    if (i < 0) return this;
    final j = (i + delta).clamp(0, list.length - 1);
    if (i == j) return this;
    final e = list.removeAt(i);
    list.insert(j, e);
    return DistrictMap(list, custom: true);
  }

  Map<String, Object?> toJson() => {
        'v': 1,
        'custom': custom,
        if (custom) 'districts': [for (final e in entries) e.toJson()],
      };
}

/// Guarda y carga el mapa de distritos.
class DistrictMapRepository {
  DistrictMapRepository(this._db);

  final RepasaDatabase _db;

  static const settingsKey = 'district_map';

  /// El mapa guardado o, si no se ha editado, el automático.
  Future<DistrictMap> load() async {
    final j = await _db.settings.getJson(settingsKey);
    final tree = await _db.decks.tree();
    if (j == null || j['custom'] != true) return DistrictMap.auto(tree);
    final raw = j['districts'];
    final seen = <String>{};
    return DistrictMap([
      if (raw is List)
        for (final r in raw)
          if (DistrictEntry.fromJson(r) case final e? when seen.add(e.id)) e,
    ], custom: true);
  }

  /// Guarda el mapa como editado.
  Future<void> save(DistrictMap map) =>
      _db.settings.setJson(settingsKey, DistrictMap(map.entries, custom: true).toJson());

  /// Vuelve al mapa automático (un distrito por mazo principal).
  Future<void> reset() => _db.settings.setJson(settingsKey, const DistrictMap([]).toJson());

  /// Id para un distrito nuevo.
  String newId() => _db.ids.newId();
}
