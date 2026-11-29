import 'package:repasa_core/repasa_core.dart';
import 'package:sqlite3/sqlite3.dart' as s3;

/// Implementación de [SqlExecutor] sobre `package:sqlite3` para pruebas.
/// Las transacciones anidadas usan SAVEPOINT, como Drift.
class SqliteTestExecutor implements SqlExecutor {
  SqliteTestExecutor.memory() : _db = s3.sqlite3.openInMemory();
  SqliteTestExecutor.file(String path) : _db = s3.sqlite3.open(path);

  final s3.Database _db;
  int _depth = 0;

  @override
  Future<List<Map<String, Object?>>> select(String sql,
      [List<Object?> args = const []]) async {
    return [
      for (final row in _db.select(sql, args)) Map<String, Object?>.from(row),
    ];
  }

  @override
  Future<void> execute(String sql, [List<Object?> args = const []]) async {
    _db.execute(sql, args);
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    final savepoint = 'sp$_depth';
    if (_depth == 0) {
      _db.execute('BEGIN');
    } else {
      _db.execute('SAVEPOINT $savepoint');
    }
    _depth++;
    try {
      final result = await action();
      _depth--;
      _db.execute(_depth == 0 ? 'COMMIT' : 'RELEASE $savepoint');
      return result;
    } catch (_) {
      _depth--;
      if (_depth == 0) {
        _db.execute('ROLLBACK');
      } else {
        _db.execute('ROLLBACK TO $savepoint');
        _db.execute('RELEASE $savepoint');
      }
      rethrow;
    }
  }

  void close() => _db.close();
}
