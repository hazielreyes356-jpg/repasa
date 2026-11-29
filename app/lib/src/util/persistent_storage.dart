import 'persistent_storage_stub.dart'
    if (dart.library.js_interop) 'persistent_storage_web.dart' as impl;

/// En la web pide al navegador que no borre los datos de Repasa cuando falte
/// espacio (`navigator.storage.persist()`). En el resto de plataformas no hace
/// nada: los datos ya viven en un archivo de la app.
Future<bool> requestPersistentStorage() => impl.requestPersistentStorage();
