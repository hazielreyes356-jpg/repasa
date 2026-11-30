import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';

/// Ruta del paquete de casos incluido.
const kClinicalPackAsset = 'assets/clinical/casos_base.json';

/// Paquete de casos (validado al leerlo).
final clinicalPackProvider = FutureProvider<ClinicalPack>((ref) async {
  return ClinicalPack.parse(await rootBundle.loadString(kClinicalPackAsset));
});

/// Revisiones del estudiante (sincronizadas).
final clinicalReviewsProvider = FutureProvider.autoDispose<Map<String, ClinicalReview>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).clinical.reviews();
});

final clinicalHistoryProvider = FutureProvider.autoDispose<List<ClinicalResult>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).clinical.history(limit: 20);
});
