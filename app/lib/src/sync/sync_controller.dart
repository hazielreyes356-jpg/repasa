import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../official/official_providers.dart';
import '../state/providers.dart';
import 'account_lock.dart';
import 'supabase_transport.dart';

enum SyncPhase {
  /// No hay backend configurado: la app funciona solo en local.
  disabled,
  signedOut,
  idle,
  syncing,

  /// El último intento falló; se reintentará automáticamente.
  error,

  /// El dispositivo tiene datos de otra cuenta.
  accountMismatch,
}

class SyncStatus {
  const SyncStatus({
    required this.phase,
    this.lastSync,
    this.message,
    this.pending = 0,
    this.lastReport,
    this.nextRetry,
  });

  final SyncPhase phase;
  final DateTime? lastSync;
  final String? message;
  final int pending;
  final SyncReport? lastReport;
  final DateTime? nextRetry;

  SyncStatus copyWith({
    SyncPhase? phase,
    DateTime? lastSync,
    String? message,
    int? pending,
    SyncReport? lastReport,
    DateTime? nextRetry,
  }) =>
      SyncStatus(
        phase: phase ?? this.phase,
        lastSync: lastSync ?? this.lastSync,
        message: message,
        pending: pending ?? this.pending,
        lastReport: lastReport ?? this.lastReport,
        nextRetry: nextRetry,
      );

  String get label => switch (phase) {
        SyncPhase.disabled => 'Solo en este dispositivo',
        SyncPhase.signedOut => 'Sin sesión',
        SyncPhase.idle => pending > 0 ? '$pending cambios pendientes' : 'Sincronizado',
        SyncPhase.syncing => 'Sincronizando…',
        SyncPhase.error => 'Sin conexión · se reintentará',
        SyncPhase.accountMismatch => 'Datos de otra cuenta',
      };
}

/// Orquesta la sincronización en segundo plano:
///  * al iniciar sesión y al volver a la app;
///  * unos segundos después de cada cambio local;
///  * cada 5 minutos;
///  * tras un error, con reintentos exponenciales (5 s → 5 min).
class SyncController extends Notifier<SyncStatus> {
  SyncEngine? _engine;
  Timer? _debounce;
  Timer? _periodic;
  Timer? _retry;
  int _failures = 0;

  @override
  SyncStatus build() {
    if (!Env.hasBackend) return const SyncStatus(phase: SyncPhase.disabled);
    final db = ref.watch(databaseProvider);
    final client = Supabase.instance.client;
    _engine = SyncEngine(
      db: db,
      transport: SupabaseSyncTransport(client),
      media: SupabaseMediaTransport(client),
    );
    final authSub = client.auth.onAuthStateChange.listen((auth) {
      switch (auth.event) {
        case AuthChangeEvent.signedIn || AuthChangeEvent.initialSession:
          if (auth.session != null) unawaited(syncNow());
        case AuthChangeEvent.signedOut:
          _cancelTimers();
          state = const SyncStatus(phase: SyncPhase.signedOut);
        default:
          break;
      }
    }, onError: (Object _) {
      // Error de un enlace de correo (caducado o ya usado): no afecta a la
      // sincronización; la pantalla de cuenta lo explica.
    });
    final changesSub = db.changes.listen((_) => _scheduleSoon());
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => unawaited(syncNow()));
    ref.onDispose(() {
      authSub.cancel();
      changesSub.cancel();
      _cancelTimers();
      _periodic?.cancel();
    });
    return SyncStatus(
      phase: client.auth.currentUser == null ? SyncPhase.signedOut : SyncPhase.idle,
    );
  }

  void _cancelTimers() {
    _debounce?.cancel();
    _retry?.cancel();
  }

  void _scheduleSoon() {
    if (state.phase == SyncPhase.syncing || state.phase == SyncPhase.disabled) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 8), () async {
      final engine = _engine;
      if (engine == null) return;
      final pending = await engine.pendingChanges();
      if (!ref.mounted) return;
      state = state.copyWith(pending: pending);
      if (pending > 0) await syncNow();
    });
  }

  /// Sincroniza ahora (no hace nada si ya hay una sincronización en curso).
  Future<void> syncNow() async {
    final engine = _engine;
    if (engine == null || !Env.hasBackend) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      state = const SyncStatus(phase: SyncPhase.signedOut);
      return;
    }
    if (state.phase == SyncPhase.syncing || engine.isRunning) return;
    _retry?.cancel();
    state = state.copyWith(phase: SyncPhase.syncing);
    try {
      final report = await engine.sync(userId: user.id);
      _failures = 0;
      await _refreshOfficial(user.id);
      final pending = await engine.pendingChanges();
      if (!ref.mounted) return;
      state = SyncStatus(
        phase: SyncPhase.idle,
        lastSync: DateTime.now(),
        pending: pending,
        lastReport: report,
        message: report.warnings.isEmpty ? null : report.warnings.join('\n'),
      );
    } on AccountMismatchException catch (e) {
      if (!ref.mounted) return;
      state = SyncStatus(phase: SyncPhase.accountMismatch, message: e.toString());
    } on Object catch (e) {
      _failures++;
      final delay = Duration(
          seconds: math.min(300, 5 * math.pow(2, math.min(_failures - 1, 6)).toInt()));
      _retry = Timer(delay, () => unawaited(syncNow()));
      if (!ref.mounted) return;
      state = state.copyWith(
        phase: SyncPhase.error,
        message: 'No se pudo sincronizar: $e',
        nextRetry: DateTime.now().add(delay),
      );
    }
  }

  /// Casos oficiales del Distrito: trae solo lo que cambió. Si falla (sin
  /// conexión o el servidor aún no tiene la migración), la sincronización
  /// normal no se ve afectada; se reintenta en la siguiente.
  Future<void> _refreshOfficial(String userId) async {
    try {
      await refreshOfficialCatalog(ref.read(databaseProvider), ref.read(officialSourceProvider), userId);
    } on Object {
      // Se reintenta en la siguiente sincronización.
    }
  }

  /// Resuelve el conflicto de cuenta borrando los datos locales y
  /// descargando los de la cuenta actual.
  Future<void> wipeLocalAndResync() async {
    await ref.read(databaseProvider).wipeAllData();
    await ref.read(accountLockProvider).refresh();
    state = const SyncStatus(phase: SyncPhase.idle);
    await syncNow();
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncStatus>(SyncController.new);
