import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:web/web.dart' as web;

import 'image_processing.dart';

/// Web: el navegador decodifica, endereza (EXIF), reduce y codifica en un Web
/// Worker con OffscreenCanvas, sin bloquear la interfaz. Se piden PNG, WebP
/// (si el navegador sabe producirlo) y JPEG; la política elige.
Future<ProcessedImageSet> processImageBytes(
  Uint8List input, {
  required String mime,
  required int maxSide,
  required double quality,
  StageCallback? onStage,
}) {
  final worker = _ensureWorker();
  final id = _nextId++;
  final job = _Job(onStage);
  _jobs[id] = job;
  final msg = JSObject()
    ..['id'] = id.toJS
    ..['bytes'] = input.toJS
    ..['mime'] = mime.toJS
    ..['maxSide'] = maxSide.toJS
    ..['quality'] = quality.toJS;
  worker.postMessage(msg);
  return job.done.future.whenComplete(() => _jobs.remove(id));
}

class _Job {
  _Job(this.onStage);
  final StageCallback? onStage;
  final done = Completer<ProcessedImageSet>();
}

@JS('Worker')
extension type _Worker._(JSObject _) implements JSObject {
  external factory _Worker(String url);
  external void postMessage(JSAny? message);
  external set onmessage(JSFunction? handler);
  external set onerror(JSFunction? handler);
}

_Worker? _worker;
var _nextId = 0;
final _jobs = <int, _Job>{};

_Worker _ensureWorker() {
  final existing = _worker;
  if (existing != null) return existing;
  final blob = web.Blob(<JSAny>[_workerSource.toJS].toJS, web.BlobPropertyBag(type: 'text/javascript'));
  final url = web.URL.createObjectURL(blob);
  final w = _Worker(url);
  w.onmessage = ((JSObject event) => _onMessage(event['data'] as JSObject)).toJS;
  w.onerror = ((JSObject _) {
    for (final job in _jobs.values) {
      if (!job.done.isCompleted) {
        job.done.completeError(const MediaValidationException(
            'El navegador no pudo procesar la imagen. Actualízalo o prueba con otro.'));
      }
    }
    _jobs.clear();
    _worker = null;
  }).toJS;
  _worker = w;
  return w;
}

void _onMessage(JSObject data) {
  final id = (data['id'] as JSNumber).toDartInt;
  final job = _jobs[id];
  if (job == null || job.done.isCompleted) return;
  final kind = (data['kind'] as JSString).toDart;
  switch (kind) {
    case 'stage':
      final stage = ImageStage.byName((data['stage'] as JSString).toDart);
      if (stage != null) job.onStage?.call(stage);
    case 'done':
      final versions = <EncodedImage>[];
      final list = (data['versions'] as JSArray<JSObject>).toDart;
      final w = (data['width'] as JSNumber).toDartInt;
      final h = (data['height'] as JSNumber).toDartInt;
      for (final v in list) {
        versions.add(EncodedImage(
          mime: (v['mime'] as JSString).toDart,
          bytes: (v['bytes'] as JSArrayBuffer).toDart.asUint8List(),
          width: w,
          height: h,
        ));
      }
      job.done.complete(ProcessedImageSet(
        sourceWidth: (data['sourceWidth'] as JSNumber).toDartInt,
        sourceHeight: (data['sourceHeight'] as JSNumber).toDartInt,
        hasAlpha: (data['hasAlpha'] as JSBoolean).toDart,
        versions: versions,
      ));
    default:
      final message = (data['message'] as JSString?)?.toDart ?? '';
      job.done.completeError(MediaValidationException(message == 'unsupported'
          ? 'Este navegador no puede procesar imágenes sin bloquear la app. '
              'Actualízalo (Safari 16.4 o posterior, Chrome, Edge o Firefox recientes).'
          : 'No se pudo leer la imagen: el archivo está dañado o el navegador no '
              'admite ese formato.'));
  }
}

const _workerSource = r'''
'use strict';
const supported = typeof OffscreenCanvas !== 'undefined' && typeof createImageBitmap !== 'undefined';

async function decode(bytes, mime) {
  const blob = new Blob([bytes], { type: mime });
  try {
    return await createImageBitmap(blob, { imageOrientation: 'from-image' });
  } catch (e) {
    return await createImageBitmap(blob);
  }
}

function usesAlpha(bitmap) {
  const s = Math.min(1, 256 / Math.max(bitmap.width, bitmap.height));
  const w = Math.max(1, Math.round(bitmap.width * s));
  const h = Math.max(1, Math.round(bitmap.height * s));
  const c = new OffscreenCanvas(w, h);
  const x = c.getContext('2d');
  x.drawImage(bitmap, 0, 0, w, h);
  const d = x.getImageData(0, 0, w, h).data;
  for (let i = 3; i < d.length; i += 4) {
    if (d[i] < 255) return true;
  }
  return false;
}

async function encode(canvas, type, quality) {
  const blob = await canvas.convertToBlob(type === 'image/png' ? { type } : { type, quality });
  // Si el navegador no sabe producir ese formato devuelve otro (p. ej. PNG).
  if (blob.type !== type) return null;
  return { mime: type, bytes: await blob.arrayBuffer() };
}

self.onmessage = async (e) => {
  const m = e.data;
  const id = m.id;
  const stage = (s) => self.postMessage({ id, kind: 'stage', stage: s });
  try {
    if (!supported) throw new Error('unsupported');
    stage('decoding');
    const bmp = await decode(m.bytes, m.mime);
    const sw = bmp.width;
    const sh = bmp.height;
    const alpha = m.mime === 'image/jpeg' ? false : usesAlpha(bmp);
    stage('resizing');
    const scale = Math.min(1, m.maxSide / Math.max(sw, sh));
    const tw = Math.max(1, Math.round(sw * scale));
    const th = Math.max(1, Math.round(sh * scale));
    const canvas = new OffscreenCanvas(tw, th);
    const ctx = canvas.getContext('2d');
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(bmp, 0, 0, tw, th);
    if (bmp.close) bmp.close();
    stage('encoding');
    const versions = [];
    const png = await encode(canvas, 'image/png');
    if (png) versions.push(png);
    const webp = await encode(canvas, 'image/webp', m.quality);
    if (webp) versions.push(webp);
    if (!alpha) {
      const flat = new OffscreenCanvas(tw, th);
      const fx = flat.getContext('2d');
      fx.fillStyle = '#ffffff';
      fx.fillRect(0, 0, tw, th);
      fx.drawImage(canvas, 0, 0);
      const jpg = await encode(flat, 'image/jpeg', m.quality);
      if (jpg) versions.push(jpg);
    }
    if (versions.length === 0) throw new Error('encode');
    self.postMessage(
      { id, kind: 'done', sourceWidth: sw, sourceHeight: sh, width: tw, height: th, hasAlpha: alpha, versions },
      versions.map((v) => v.bytes),
    );
  } catch (err) {
    self.postMessage({ id, kind: 'error', message: String((err && err.message) || err) });
  }
};
''';
