import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import 'companions.dart';

/// Personalización ("Tu distrito, tu historia"). Se guarda al instante y la
/// interfaz se actualiza sola al cambiar la base.
final personalizationProvider = FutureProvider<PersonalizationPreferences>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).settings.personalization();
});

/// Valor actual (o los valores por defecto mientras carga).
PersonalizationPreferences personalizationOf(WidgetRef ref) =>
    ref.watch(personalizationProvider).value ?? const PersonalizationPreferences();

/// Guarda un cambio de personalización a partir del valor más reciente.
Future<void> updatePersonalization(
  WidgetRef ref,
  PersonalizationPreferences Function(PersonalizationPreferences p) change,
) async {
  final db = ref.read(databaseProvider);
  final current = await db.settings.personalization();
  await db.settings.savePersonalization(change(current));
}

final deckVisualsProvider = FutureProvider<DeckVisuals>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).settings.deckVisuals();
});

/// Los acompañantes con el aspecto propio del usuario (imagen, nombre,
/// papel y descripción) aplicado.
final companionsProvider = Provider<List<CompanionSpec>>((ref) {
  final looks = ref.watch(
      personalizationProvider.select((p) => p.value?.companionLooks ?? const <String, CompanionLook>{}));
  return [for (final s in CompanionSpec.all) s.withLook(looks[s.id])];
});

/// Un acompañante por id, con su aspecto propio (el primero si no existe).
CompanionSpec companionById(List<CompanionSpec> all, String id) =>
    all.firstWhere((c) => c.id == id, orElse: () => all.first);

/// Acompañante elegido.
final companionProvider = Provider<CompanionSpec>((ref) {
  final id = ref.watch(personalizationProvider.select((p) => p.value?.companion ?? 'lia'));
  return companionById(ref.watch(companionsProvider), id);
});

/// Bytes de una imagen de la biblioteca local (fondo o avatar propios).
final localImageProvider = FutureProvider.family<Uint8List?, String>((ref, id) {
  return ref.watch(databaseProvider).localAssets.bytes(id);
});
