import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';

import '../district/companions.dart';
import '../state/providers.dart';

/// Vínculo con un acompañante: nivel actual y actividad reciente.
class BondInfo {
  const BondInfo({required this.status, required this.events});

  final BondStatus status;

  /// Del más reciente al más antiguo.
  final List<BondEvent> events;
}

/// Vínculo con un acompañante (se refresca solo cuando cambia la base).
final bondInfoProvider = FutureProvider.family<BondInfo, String>((ref, companionId) async {
  ref.watch(dbRevisionProvider);
  final db = ref.watch(databaseProvider);
  return BondInfo(
    status: await db.bond.statusOf(companionId),
    events: await db.bond.events(companionId: companionId, limit: 12),
  );
});

/// Puntos de vínculo de cada acompañante, por id.
final bondPointsProvider = FutureProvider<Map<String, int>>((ref) {
  ref.watch(dbRevisionProvider);
  return ref.watch(databaseProvider).bond.pointsByCompanion();
});

/// Nivel de vínculo de cada acompañante, por id.
final bondLevelsProvider = Provider<Map<String, BondLevel>>((ref) {
  final points = ref.watch(bondPointsProvider).value ?? const <String, int>{};
  return {for (final e in points.entries) e.key: BondStatus.fromPoints(e.value).level};
});

/// Vigila el estudio y da puntos de vínculo al acompañante activo cuando
/// termina una actividad real (ver `BondRepository.scan`). Vive toda la
/// sesión; se agrupa el trabajo (unos segundos tras el último cambio) para no
/// consultar la base a cada repaso. Un fallo aquí nunca interrumpe el estudio.
final bondTrackerProvider = Provider<bool>((ref) {
  final db = ref.watch(databaseProvider);
  Timer? timer;
  var running = false;
  var rerun = false;

  Future<void> run() async {
    if (running) {
      rerun = true;
      return;
    }
    running = true;
    try {
      do {
        rerun = false;
        final prefs = await db.settings.study();
        final look = await db.settings.personalization();
        if (!ref.mounted) return;
        // El acompañante activo se lee de la base (no de la interfaz, que al
        // arrancar aún no cargó) y se resuelve igual que el resto de la app.
        final id = CompanionSpec.byId(look.companion).id;
        await db.bond.scan(companionId: id, prefs: prefs);
      } while (rerun && ref.mounted);
    } on Object {
      // Sin vínculo no pasa nada: se reintenta con el siguiente cambio.
    } finally {
      running = false;
    }
  }

  void schedule() {
    timer?.cancel();
    timer = Timer(const Duration(seconds: 3), () => unawaited(run()));
  }

  const watched = {Tables.reviewLogs, Tables.examSessions, Tables.settings};
  final sub = db.changes.listen((tables) {
    if (tables.any(watched.contains)) schedule();
  });
  ref.onDispose(() {
    timer?.cancel();
    unawaited(sub.cancel());
  });
  schedule();
  return true;
});
