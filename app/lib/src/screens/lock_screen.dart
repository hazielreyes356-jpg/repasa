import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart';

import '../state/providers.dart';
import '../sync/account_lock.dart';
import '../sync/sync_controller.dart';
import '../widgets/common.dart';

/// Pantalla de bloqueo (Fase 1B): los datos de este dispositivo son de una
/// cuenta que no tiene la sesión abierta. Siguen guardados, pero ocultos,
/// hasta que vuelva a entrar esa cuenta o se borren de este dispositivo.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _busy = false;
  late final AccountLock _lock = ref.read(accountLockProvider);

  @override
  void initState() {
    super.initState();
    // La sesión puede cambiar con esta pantalla abierta.
    _lock.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _lock.removeListener(_changed);
    super.dispose();
  }

  Future<void> _wipe() async {
    final db = ref.read(databaseProvider);
    final lock = _lock;
    final pending = await SyncEngine.unsyncedCount(db);
    if (!mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Borrar los datos de este dispositivo',
      message: 'Se borrarán de este dispositivo los mazos, tarjetas, historial, exámenes e '
          'imágenes, y la música e imágenes importadas aquí. Lo que ya está en la nube de '
          'esa cuenta no se toca.'
          '${pending > 0 ? '\n\nAtención: hay $pending ${pending == 1 ? 'cambio que nunca se subió' : 'cambios que nunca se subieron'} '
              'a la nube y se perderán.' : ''}',
      confirmLabel: 'Borrar',
      destructive: true,
      typeToConfirm: 'BORRAR',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await db.wipeAllData();
      await lock.refresh();
      // Con otra cuenta abierta, sus datos se descargan ahora.
      if (lock.signedIn) unawaited(ref.read(syncControllerProvider.notifier).syncNow());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _lock.signOut();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = _lock;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final email = lock.signedIn ? lock.userEmail : null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.lock_outline, size: 48, color: scheme.primary, semanticLabel: 'Datos ocultos'),
                      const SizedBox(height: 12),
                      Text('Datos guardados y ocultos', textAlign: TextAlign.center, style: text.titleLarge),
                      const SizedBox(height: 12),
                      Text(
                        lock.signedIn
                            ? 'Iniciaste sesión${email == null ? '' : ' con $email'}, pero los datos de '
                                'este dispositivo son de otra cuenta. Siguen guardados y ocultos: '
                                'vuelven a aparecer cuando entra esa cuenta.'
                            : 'Este dispositivo guarda los datos de una cuenta que cerró sesión. '
                                'Siguen guardados y ocultos: vuelven a aparecer cuando se inicia '
                                'sesión con esa misma cuenta.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      if (lock.signedIn)
                        FilledButton.icon(
                          onPressed: _busy ? null : () => unawaited(_signOut()),
                          icon: const Icon(Icons.logout),
                          label: const Text('Cerrar sesión'),
                        )
                      else
                        FilledButton.icon(
                          onPressed: _busy ? null : () => context.go('/cuenta'),
                          icon: const Icon(Icons.login),
                          label: const Text('Iniciar sesión'),
                        ),
                      const SizedBox(height: 8),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: scheme.error),
                        onPressed: _busy ? null : () => unawaited(_wipe()),
                        child: Text(
                          lock.signedIn
                              ? 'Borrar los datos de este dispositivo y usar esta cuenta'
                              : 'Borrar los datos de este dispositivo',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
