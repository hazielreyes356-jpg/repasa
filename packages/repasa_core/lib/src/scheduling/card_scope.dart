import 'package:meta/meta.dart';

import '../db/sql_executor.dart';

/// Conjunto de tarjetas definido por mazos y/o etiquetas (por ejemplo, el
/// temario de un examen). Una tarjeta entra si está en uno de los mazos
/// **o** su nota lleva una de las etiquetas (o una subetiqueta `tag::…`).
@immutable
class CardScope {
  const CardScope({this.deckIds = const {}, this.tags = const []});

  /// Mazos ya expandidos con sus submazos.
  final Set<String> deckIds;

  /// Etiquetas tal como se guardan en `note_tags` (en minúsculas).
  final List<String> tags;

  bool get isEmpty => deckIds.isEmpty && tags.isEmpty;

  /// Condición SQL sobre la tabla `cards` con alias `c`, y sus argumentos.
  /// Sin mazos ni etiquetas no coincide ninguna tarjeta.
  ({String sql, List<Object?> args}) get condition {
    if (isEmpty) return (sql: '(0 = 1)', args: const []);
    final parts = <String>[];
    final args = <Object?>[];
    if (deckIds.isNotEmpty) {
      parts.add('c.deck_id IN (${placeholders(deckIds.length)})');
      args.addAll(deckIds);
    }
    if (tags.isNotEmpty) {
      // Sin LIKE: "_" y "%" son caracteres válidos en una etiqueta.
      final tagParts = <String>[];
      for (final t in tags) {
        final prefix = '$t::';
        tagParts.add('(tag = ? OR substr(tag, 1, ?) = ?)');
        args.addAll([t, prefix.length, prefix]);
      }
      parts.add('c.note_id IN (SELECT note_id FROM note_tags WHERE ${tagParts.join(' OR ')})');
    }
    return (sql: '(${parts.join(' OR ')})', args: args);
  }
}
