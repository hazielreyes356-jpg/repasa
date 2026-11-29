// Servidor local mínimo para la versión web compilada de Repasa.
//
// Sirve app/build/web SIEMPRE en la misma dirección (http://localhost:8642).
// Así el navegador guarda los datos de Repasa en el mismo sitio cada vez
// (IndexedDB/OPFS dependen del origen: esquema + host + PUERTO). Con
// `flutter run` el puerto y el perfil del navegador cambian en cada arranque.
//
// Uso:  dart tools/serve_web.dart [carpeta] [puerto]
// Solo escucha en 127.0.0.1 (no es accesible desde otros equipos).
import 'dart:io';

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'css': 'text/css; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'gif': 'image/gif',
  'svg': 'image/svg+xml',
  'ico': 'image/x-icon',
  'webp': 'image/webp',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
  'woff': 'font/woff',
  'woff2': 'font/woff2',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'ogg': 'audio/ogg',
  'txt': 'text/plain; charset=utf-8',
  'map': 'application/json',
  'symbols': 'application/octet-stream',
};

Future<void> main(List<String> args) async {
  final root = Directory(args.isNotEmpty ? args[0] : 'app/build/web').absolute;
  final port = args.length > 1 ? int.parse(args[1]) : 8642;
  if (!File('${root.path}/index.html').existsSync()) {
    stderr.writeln('No encuentro ${root.path}/index.html. Compila primero: flutter build web --release');
    exit(2);
  }
  final rootPath = root.resolveSymbolicLinksSync();
  final HttpServer server;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  } on SocketException catch (e) {
    stderr.writeln('El puerto $port está ocupado (¿Repasa ya está abierto?): $e');
    exit(3);
  }
  stdout.writeln('Repasa disponible en http://localhost:$port  (cierra esta ventana para detenerlo)');
  await for (final req in server) {
    try {
      await _handle(req, rootPath);
    } on Object catch (e) {
      try {
        req.response.statusCode = HttpStatus.internalServerError;
        req.response.write('Error: $e');
        await req.response.close();
      } on Object {
        // La conexión ya se cerró.
      }
    }
  }
}

Future<void> _handle(HttpRequest req, String rootPath) async {
  final res = req.response;
  if (req.method != 'GET' && req.method != 'HEAD') {
    res.statusCode = HttpStatus.methodNotAllowed;
    await res.close();
    return;
  }
  var rel = Uri.decodeComponent(req.uri.path);
  if (rel.endsWith('/')) rel = '${rel}index.html';
  final sep = Platform.pathSeparator;
  final candidate = File('$rootPath${rel.replaceAll('/', sep)}');
  File file;
  if (candidate.existsSync()) {
    final real = candidate.resolveSymbolicLinksSync();
    // Nunca servir nada fuera de la carpeta de la app.
    if (!real.startsWith(rootPath)) {
      res.statusCode = HttpStatus.forbidden;
      await res.close();
      return;
    }
    file = File(real);
  } else if (!rel.split('/').last.contains('.')) {
    // Rutas de la app (p. ej. /mazos): las resuelve el router de Flutter.
    file = File('$rootPath${sep}index.html');
  } else {
    res.statusCode = HttpStatus.notFound;
    await res.close();
    return;
  }
  final ext = file.path.split('.').last.toLowerCase();
  final length = await file.length();
  res.headers
    ..set(HttpHeaders.contentTypeHeader, _types[ext] ?? 'application/octet-stream')
    ..set(HttpHeaders.acceptRangesHeader, 'bytes')
    ..set('X-Content-Type-Options', 'nosniff')
    // Sin caché: al compilar una versión nueva, el navegador la usa al
    // recargar (en local la descarga es instantánea).
    ..set(HttpHeaders.cacheControlHeader, 'no-cache, no-store, must-revalidate');
  // Rangos de bytes: los navegadores los usan para avanzar en el audio.
  final range = req.headers.value(HttpHeaders.rangeHeader);
  final m = range == null ? null : RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range.trim());
  if (m != null && length > 0) {
    var start = m.group(1)!.isEmpty ? null : int.parse(m.group(1)!);
    var end = m.group(2)!.isEmpty ? null : int.parse(m.group(2)!);
    if (start == null && end != null) {
      start = length - end;
      end = length - 1;
    }
    start ??= 0;
    end ??= length - 1;
    if (end >= length) end = length - 1;
    if (start < 0 || start > end) {
      res.statusCode = HttpStatus.requestedRangeNotSatisfiable;
      res.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$length');
      await res.close();
      return;
    }
    res.statusCode = HttpStatus.partialContent;
    res.headers
      ..set(HttpHeaders.contentRangeHeader, 'bytes $start-$end/$length')
      ..contentLength = end - start + 1;
    if (req.method == 'HEAD') {
      await res.close();
      return;
    }
    await res.addStream(file.openRead(start, end + 1));
    await res.close();
    return;
  }
  res.contentLength = length;
  if (req.method == 'HEAD') {
    await res.close();
    return;
  }
  await res.addStream(file.openRead());
  await res.close();
}
