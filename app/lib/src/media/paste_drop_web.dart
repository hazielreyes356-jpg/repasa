import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'paste_drop.dart';

const supported = true;

void Function() listen(IncomingFilesCallback onFiles) {
  final onPaste = ((web.ClipboardEvent e) {
    final images = _imagesIn(e.clipboardData?.files);
    if (images.isEmpty) return;
    e.preventDefault();
    unawaited(_readAll(images).then(onFiles));
  }).toJS;
  final onDragOver = ((web.DragEvent e) {
    if (_carriesFiles(e.dataTransfer)) e.preventDefault();
  }).toJS;
  final onDrop = ((web.DragEvent e) {
    if (!_carriesFiles(e.dataTransfer)) return;
    // Evita que el navegador abra el archivo en lugar de la app.
    e.preventDefault();
    final images = _imagesIn(e.dataTransfer?.files);
    if (images.isNotEmpty) unawaited(_readAll(images).then(onFiles));
  }).toJS;
  final capture = true.toJS;
  web.document.addEventListener('paste', onPaste, capture);
  web.document.addEventListener('dragover', onDragOver);
  web.document.addEventListener('drop', onDrop);
  return () {
    web.document.removeEventListener('paste', onPaste, capture);
    web.document.removeEventListener('dragover', onDragOver);
    web.document.removeEventListener('drop', onDrop);
  };
}

Future<List<IncomingFile>> readClipboardImages() async {
  final items = (await web.window.navigator.clipboard.read().toDart).toDart;
  final out = <IncomingFile>[];
  var n = 0;
  for (final item in items) {
    for (final type in item.types.toDart.map((t) => t.toDart)) {
      if (!type.startsWith('image/')) continue;
      final blob = await item.getType(type).toDart;
      final buffer = await blob.arrayBuffer().toDart;
      n++;
      out.add(IncomingFile('pegada-$n.${type.substring(6)}', buffer.toDart.asUint8List()));
      break;
    }
  }
  return out;
}

bool _carriesFiles(web.DataTransfer? t) {
  if (t == null) return false;
  return t.types.toDart.any((s) => s.toDart == 'Files');
}

List<web.File> _imagesIn(web.FileList? files) {
  if (files == null) return const [];
  return [
    for (var i = 0; i < files.length; i++)
      if (files.item(i) case final f? when f.type.startsWith('image/') || f.type.isEmpty) f,
  ];
}

Future<List<IncomingFile>> _readAll(List<web.File> files) async {
  final out = <IncomingFile>[];
  for (final f in files) {
    final buffer = await f.arrayBuffer().toDart;
    out.add(IncomingFile(f.name.isEmpty ? 'pegada.png' : f.name, buffer.toDart.asUint8List()));
  }
  return out;
}
