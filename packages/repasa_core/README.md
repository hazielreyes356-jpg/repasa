# repasa_core

Núcleo de Repasa en Dart puro (sin Flutter): dominio, esquema SQLite y migraciones, repositorios,
programación FSRS-6 (`package:fsrs`), sesión de estudio, formato de texto seguro, cloze, CSV,
copias de seguridad, estadísticas y motor de sincronización offline-first.

```bash
dart pub get
dart analyze
dart test
```

Las pruebas usan SQLite real en memoria (`package:sqlite3`). Ver `../../docs/ARQUITECTURA.md`.
