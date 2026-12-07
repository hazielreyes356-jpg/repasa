import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../config/env.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'sync_controller.dart';

/// Fase 1B: los datos del dispositivo pertenecen a la cuenta con la que se
/// sincronizaron por primera vez. Si la sesión abierta no es esa cuenta (se
/// cerró sesión o entró otra persona), los datos se quedan guardados pero
/// ocultos: la app solo muestra la pantalla de bloqueo hasta que vuelva a
/// entrar la misma cuenta o se borren los datos de este dispositivo.
bool accountLocked({
  required bool cloudEnabled,
  required String? userId,
  required String? boundUserId,
}) =>
    cloudEnabled && boundUserId != null && userId != boundUserId;

/// Ruta de la pantalla de bloqueo.
const lockPath = '/bloqueado';

/// Redirección del router: con los datos bloqueados solo se puede ver la
/// pantalla de bloqueo y la de cuenta (para iniciar sesión).
String? lockRedirect(String path, {required bool locked}) {
  if (locked) return path == lockPath || path == '/cuenta' ? null : lockPath;
  return path == lockPath ? '/' : null;
}

class AccountLock extends ChangeNotifier {
  AccountLock({
    required RepasaDatabase db,
    required this.cloudEnabled,
    String? Function()? currentUserId,
    String? Function()? currentUserEmail,
    Future<void> Function()? signOut,
    Stream<Object?>? authChanges,
    String? initialBoundUserId,
    bool knownBound = false,
  })  : _db = db,
        _currentUserId = currentUserId,
        _currentUserEmail = currentUserEmail,
        _signOut = signOut,
        _bound = initialBoundUserId {
    _sub = authChanges?.listen((_) => unawaited(refresh()), onError: (Object _) {});
    if (!knownBound) unawaited(refresh());
  }

  /// Para la app: usa la sesión de Supabase si hay nube configurada.
  factory AccountLock.forApp(
    RepasaDatabase db, {
    String? initialBoundUserId,
    bool knownBound = false,
  }) {
    if (!Env.hasBackend) return AccountLock(db: db, cloudEnabled: false, knownBound: true);
    final auth = Supabase.instance.client.auth;
    return AccountLock(
      db: db,
      cloudEnabled: true,
      currentUserId: () => auth.currentUser?.id,
      currentUserEmail: () => auth.currentUser?.email,
      signOut: auth.signOut,
      authChanges: auth.onAuthStateChange,
      initialBoundUserId: initialBoundUserId,
      knownBound: knownBound,
    );
  }

  final RepasaDatabase _db;
  final bool cloudEnabled;
  final String? Function()? _currentUserId;
  final String? Function()? _currentUserEmail;
  final Future<void> Function()? _signOut;
  StreamSubscription<Object?>? _sub;
  String? _bound;
  bool _disposed = false;

  String? get userId => _currentUserId?.call();
  String? get userEmail => _currentUserEmail?.call();
  bool get signedIn => userId != null;

  bool get locked => accountLocked(cloudEnabled: cloudEnabled, userId: userId, boundUserId: _bound);

  /// Vuelve a leer de quién son los datos (tras sincronizar, borrar o
  /// cambiar de sesión) y avisa al router.
  Future<void> refresh() async {
    _bound = await _db.getMeta(SyncEngine.boundUserKey);
    if (!_disposed) notifyListeners();
  }

  /// Antes de cerrar sesión: si los datos aún no tenían dueño (nunca se
  /// llegaron a sincronizar), quedan ligados a esta cuenta para ocultarse.
  Future<void> bindBeforeSignOut() async {
    final id = userId;
    if (id == null) return;
    if (await _db.getMeta(SyncEngine.boundUserKey) == null) {
      await _db.setMeta(SyncEngine.boundUserKey, id);
    }
    _bound = await _db.getMeta(SyncEngine.boundUserKey);
  }

  Future<void> signOut() async {
    await _signOut?.call();
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_sub?.cancel());
    super.dispose();
  }
}

final accountLockProvider = Provider<AccountLock>((ref) {
  final lock = AccountLock.forApp(ref.watch(databaseProvider));
  ref.onDispose(lock.dispose);
  return lock;
});

/// Cerrar sesión: primero intenta sincronizar y avisa de lo que falte por
/// subir. Nada se borra: los datos se quedan ocultos en el dispositivo.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final db = ref.read(databaseProvider);
  final lock = ref.read(accountLockProvider);
  await ref.read(syncControllerProvider.notifier).syncNow();
  final pending = await SyncEngine.unsyncedCount(db);
  if (!context.mounted) return;
  final ok = await confirmDialog(
    context,
    title: 'Cerrar sesión',
    message: pending == 0
        ? 'Tus datos están sincronizados. Se quedarán guardados y ocultos en este '
            'dispositivo hasta que vuelvas a entrar con esta cuenta.'
        : 'Hay $pending ${pending == 1 ? 'cambio que aún no se sube' : 'cambios que aún no se suben'} '
            'a la nube. No se pierden: se quedan guardados y ocultos en este dispositivo '
            'y se subirán cuando vuelvas a entrar con esta cuenta.',
    confirmLabel: 'Cerrar sesión',
  );
  if (!ok) return;
  await lock.bindBeforeSignOut();
  await lock.signOut();
}
