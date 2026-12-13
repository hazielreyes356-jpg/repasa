import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../state/providers.dart';
import 'supabase_catalog.dart';
import 'supabase_suggestions.dart';

/// Catálogo de casos oficiales del servidor (`null` sin servidor). Las
/// pruebas lo reemplazan por uno en memoria.
final officialSourceProvider = Provider<OfficialCatalogSource?>(
  (ref) => Env.hasBackend ? SupabaseOfficialCatalog(Supabase.instance.client) : null,
);

/// Sugerencias de casos y estadísticas anónimas (`null` sin servidor). Las
/// pruebas lo reemplazan por uno en memoria.
final suggestionSourceProvider = Provider<CaseSuggestionSource?>(
  (ref) => Env.hasBackend ? SupabaseCaseSuggestions(Supabase.instance.client) : null,
);

/// Cuenta con sesión iniciada (su id), leída en el momento.
final officialOwnerProvider = Provider<String? Function()>(
  (ref) => () => Env.hasBackend ? Supabase.instance.client.auth.currentUser?.id : null,
);

/// La cuenta actual es administradora (lo decide el servidor). Solo sirve
/// para mostrar u ocultar botones: las reglas del servidor son la
/// protección real.
final isAdminProvider = FutureProvider<bool>((ref) async {
  final source = ref.watch(officialSourceProvider);
  final owner = ref.watch(officialOwnerProvider)();
  if (source == null || owner == null) return false;
  try {
    return await source.isAdmin();
  } on Object {
    return false;
  }
});

/// Copias locales de los casos oficiales.
final officialCopiesProvider = FutureProvider<List<OfficialCaseCopy>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).officialCases.copies();
});

/// Trae los casos oficiales al banco del usuario. Devuelve `null` si no hay
/// servidor o sesión. Los errores (sin conexión, servidor sin la migración)
/// se lanzan: quien llama decide si los muestra.
Future<CatalogApplyResult?> refreshOfficialCatalog(
  RepasaDatabase db,
  OfficialCatalogSource? source,
  String? owner, {
  bool full = false,
}) async {
  if (source == null || owner == null) return null;
  return OfficialCatalogSync(db, source).refresh(ownerKey: owner, full: full);
}
