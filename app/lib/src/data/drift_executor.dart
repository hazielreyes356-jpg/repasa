import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:repasa_core/repasa_core.dart';

/// Base Drift sin tablas generadas: el esquema y las migraciones los gestiona
/// `repasa_core` con SQL propio (ver `Schema`). Drift aporta lo difícil de
/// hacer bien en todas las plataformas: abrir SQLite nativo en móvil y
/// escritorio, SQLite WASM en la web (OPFS/IndexedDB), aislar el acceso en un
/// isolate/worker y las transacciones anidadas.
class AppDriftDatabase extends GeneratedDatabase {
  AppDriftDatabase(super.executor);

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  int get schemaVersion => 1;
}

/// Adaptador de Drift a la interfaz [SqlExecutor] del núcleo.
class DriftSqlExecutor implements SqlExecutor {
  DriftSqlExecutor(this.db);

  final AppDriftDatabase db;

  @override
  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object?> args = const [],
  ]) async {
    final rows = await db
        .customSelect(sql, variables: [for (final a in args) Variable<Object>(a)])
        .get();
    return [for (final r in rows) r.data];
  }

  @override
  Future<void> execute(String sql, [List<Object?> args = const []]) =>
      db.customStatement(sql, args);

  @override
  Future<T> transaction<T>(Future<T> Function() action) => db.transaction(action);
}

/// Abre (o crea) la base local de la app en la plataforma actual.
///
/// Web: requiere `web/sqlite3.wasm` y `web/drift_worker.js` de la misma
/// versión de drift (ver `tools/fetch_web_assets.sh`).
Future<RepasaDatabase> openLocalDatabase() {
  final drift = AppDriftDatabase(
    driftDatabase(
      name: 'repasa',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    ),
  );
  return RepasaDatabase.open(DriftSqlExecutor(drift));
}
