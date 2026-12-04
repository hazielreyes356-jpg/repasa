import 'dart:typed_data';

import 'paste_drop_stub.dart' if (dart.library.js_interop) 'paste_drop_web.dart' as impl;

/// Archivo pegado o soltado.
class IncomingFile {
  const IncomingFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

typedef IncomingFilesCallback = void Function(List<IncomingFile> files);

/// `true` en la web: Ctrl+V con una captura y arrastrar imágenes a la página.
bool get pasteAndDropSupported => impl.supported;

/// Escucha, mientras la pantalla está abierta, las imágenes pegadas (Ctrl+V)
/// y las soltadas sobre la página. Devuelve la función que deja de escuchar.
/// El texto pegado no se toca.
void Function() listenForPastedImages(IncomingFilesCallback onFiles) => impl.listen(onFiles);

/// Botón «Pegar imagen»: lee una imagen del portapapeles (el navegador puede
/// pedir permiso). Lanza [UnsupportedError] si el navegador no lo permite.
Future<List<IncomingFile>> readClipboardImages() => impl.readClipboardImages();
