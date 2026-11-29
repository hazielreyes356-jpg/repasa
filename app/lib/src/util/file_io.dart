import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Archivo elegido por el usuario.
class PickedFile {
  const PickedFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

/// Abre el selector de archivos del sistema (todas las plataformas).
Future<PickedFile?> pickFile({List<String>? extensions, bool image = false}) async {
  final f = await FilePicker.pickFile(
    type: image
        ? FileType.image
        : (extensions == null ? FileType.any : FileType.custom),
    allowedExtensions: image ? null : extensions,
  );
  if (f == null) return null;
  return PickedFile(f.name, await f.readAsBytes());
}

/// Guarda bytes con el diálogo del sistema (en la web, los descarga).
/// Devuelve `false` si el usuario canceló.
Future<bool> saveBytes(String fileName, Uint8List bytes, {String mime = 'application/octet-stream'}) async {
  final uri = await FilePicker.saveFile(
    fileName: fileName,
    bytes: bytes,
    mimeType: mime,
    dialogTitle: 'Guardar $fileName',
  );
  return uri != null || kIsWeb;
}

Future<bool> saveTextFile(String fileName, String text, {String mime = 'text/plain'}) =>
    saveBytes(fileName, Uint8List.fromList(utf8.encode(text)), mime: mime);
