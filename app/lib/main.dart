import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repasa_core/repasa_core.dart' show SyncEngine;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'src/app.dart';
import 'src/input/gamepad_input.dart';
import 'src/config/env.dart';
import 'src/data/drift_executor.dart';
import 'src/state/providers.dart';
import 'src/sync/account_lock.dart';
import 'src/util/persistent_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Env.hasBackend) {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabasePublishableKey,
      );
    }
    final db = await openLocalDatabase();
    // De quién son los datos, antes de mostrar nada: si la sesión no es esa
    // cuenta, la app arranca en la pantalla de bloqueo.
    final bound = await db.getMeta(SyncEngine.boundUserKey);
    // Web: pedir que el navegador no borre la base por falta de espacio.
    unawaited(requestPersistentStorage());
    await initializeGamepads();
    runApp(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        accountLockProvider.overrideWith((ref) {
          final lock = AccountLock.forApp(db, initialBoundUserId: bound, knownBound: true);
          ref.onDispose(lock.dispose);
          return lock;
        }),
      ],
      child: const RepasaApp(),
    ));
  } on Object catch (e, st) {
    runApp(_StartupError(error: e, stack: st));
  }
}

/// Pantalla mínima si la base local no se puede abrir (p. ej. faltan
/// `sqlite3.wasm` / `drift_worker.js` en la compilación web).
class _StartupError extends StatelessWidget {
  const _StartupError({required this.error, required this.stack});

  final Object error;
  final StackTrace stack;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                const Text('No se pudo iniciar Repasa',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SelectableText('$error'),
                const SizedBox(height: 12),
                const Text(
                  'Si es la versión web, comprueba que web/sqlite3.wasm y '
                  'web/drift_worker.js existen (tools/fetch_web_assets.sh).',
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
