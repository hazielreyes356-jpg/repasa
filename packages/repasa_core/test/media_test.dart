import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/sqlite_executor.dart';

Uint8List bytes(List<int> b, [int padTo = 0]) {
  final out = List<int>.from(b);
  while (out.length < padTo) {
    out.add(0);
  }
  return Uint8List.fromList(out);
}

List<int> be32(int v) => [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
List<int> le16(int v) => [v & 0xFF, (v >> 8) & 0xFF];
List<int> le24(int v) => [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF];
List<int> le32(int v) => [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF];

Uint8List png(int w, int h) => bytes([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
      0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, ...be32(w), ...be32(h),
    ], 40);

Uint8List jpeg(int w, int h) => bytes([
      0xFF, 0xD8, //
      0xFF, 0xE0, 0x00, 0x10, ...List.filled(14, 0), // APP0 de 16 bytes
      0xFF, 0xC0, 0x00, 0x11, 0x08, (h >> 8) & 0xFF, h & 0xFF, (w >> 8) & 0xFF, w & 0xFF,
    ], 60);

final riff = [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50];

void main() {
  group('Cabecera de imagen', () {
    test('PNG, JPEG, GIF y BMP', () {
      expect(ImageHeader.read(png(3000, 2000))!.width, 3000);
      expect(ImageHeader.read(png(3000, 2000))!.height, 2000);
      final j = ImageHeader.read(jpeg(4032, 3024))!;
      expect((j.mime, j.width, j.height), ('image/jpeg', 4032, 3024));
      final g = ImageHeader.read(bytes([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, ...le16(320), ...le16(240)], 20))!;
      expect((g.mime, g.width, g.height), ('image/gif', 320, 240));
      // BMP guardado de arriba abajo: alto negativo.
      final bmp = ImageHeader.read(bytes([0x42, 0x4D, ...List.filled(16, 0), ...le32(800), ...le32(-600 & 0xFFFFFFFF)], 40))!;
      expect((bmp.mime, bmp.width, bmp.height), ('image/bmp', 800, 600));
    });

    test('WebP con y sin pérdida', () {
      final x = ImageHeader.read(bytes([...riff, ...'VP8X'.codeUnits, ...le32(10), 0, 0, 0, 0, ...le24(1919), ...le24(1079)], 40))!;
      expect((x.mime, x.width, x.height), ('image/webp', 1920, 1080));
      final bits = (1599) | (899 << 14);
      final l = ImageHeader.read(bytes([...riff, ...'VP8L'.codeUnits, ...le32(10), 0x2F, ...le32(bits)], 40))!;
      expect((l.width, l.height), (1600, 900));
      final v = ImageHeader.read(bytes([...riff, ...'VP8 '.codeUnits, ...le32(10), 0, 0, 0, 0x9D, 0x01, 0x2A, ...le16(640), ...le16(480)], 40))!;
      expect((v.width, v.height), (640, 480));
    });

    test('HEIC del iPhone se reconoce aunque no se lean sus medidas', () {
      final h = ImageHeader.read(bytes([0, 0, 0, 0x18, ...'ftypheic'.codeUnits], 32))!;
      expect(h.mime, 'image/heic');
      expect(h.width, isNull);
      expect(MediaRepository.sniffMime(bytes([0, 0, 0, 0x18, ...'ftypmif1'.codeUnits], 32)), 'image/heic');
    });

    test('no es imagen', () {
      expect(ImageHeader.read(bytes('hola, esto es texto'.codeUnits)), isNull);
      expect(ImageHeader.read(Uint8List(0)), isNull);
    });
  });

  group('Validación del original', () {
    const tenMb = 10 * 1024 * 1024;

    test('acepta una imagen normal y devuelve su cabecera', () {
      final h = MediaRepository.validateInput(jpeg(4032, 3024), maxInputBytes: tenMb);
      expect(h.megapixels, closeTo(12.2, 0.1));
    });

    test('rechaza por tipo real, peso, megapíxeles y GIF demasiado grande', () {
      expect(() => MediaRepository.validateInput(bytes('%PDF-1.7'.codeUnits, 40), maxInputBytes: tenMb),
          throwsA(isA<MediaValidationException>()));
      expect(() => MediaRepository.validateInput(Uint8List(0), maxInputBytes: tenMb),
          throwsA(isA<MediaValidationException>()));
      final big = MediaRepository.validateInput;
      expect(() => big(png(800, 600), maxInputBytes: 10),
          throwsA(predicate((e) => e is MediaValidationException && e.message.contains('Ajustes'))));
      expect(() => big(png(10000, 6000), maxInputBytes: tenMb),
          throwsA(predicate((e) => e is MediaValidationException && e.message.contains('megapíxeles'))));
      final gif = Uint8List(8 * 1024 * 1024 + 1)..setAll(0, [0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 1, 0, 1, 0]);
      expect(() => big(gif, maxInputBytes: 20 * 1024 * 1024),
          throwsA(predicate((e) => e is MediaValidationException && e.message.contains('GIF'))));
    });

    test('preferencias: valores fuera de la lista vuelven a 10 MB', () {
      expect(MediaPreferences.fromJson({'maxInputMb': 20}).maxInputMb, 20);
      expect(MediaPreferences.fromJson({'maxInputMb': 999}).maxInputMb, 10);
      expect(MediaPreferences.fromJson({}).maxInputBytes, 10 * 1024 * 1024);
    });
  });

  group('Política de procesamiento', () {
    test('lado largo de 1600 px (3200 en alta definición) sin ampliar las pequeñas', () {
      expect(ImagePolicy.targetSize(4032, 3024, hd: false), (1600, 1200));
      expect(ImagePolicy.targetSize(3024, 4032, hd: false), (1200, 1600));
      expect(ImagePolicy.targetSize(4032, 3024, hd: true), (3200, 2400));
      expect(ImagePolicy.targetSize(800, 600, hd: false), (800, 600));
      expect(ImagePolicy.targetSize(1600, 10, hd: false), (1600, 10));
    });

    EncodedImage v(String mime, int size) =>
        EncodedImage(mime: mime, bytes: Uint8List(size), width: 10, height: 10);

    test('PNG para texto y trazos; con pérdida para fotos y radiografías', () {
      // Captura de texto o ECG: el PNG pesa poco más que el JPEG.
      expect(ImagePolicy.choose([v('image/png', 120), v('image/jpeg', 100)], hasAlpha: false).mime,
          'image/png');
      // Foto: el PNG pesa mucho más.
      expect(ImagePolicy.choose([v('image/png', 900), v('image/jpeg', 100)], hasAlpha: false).mime,
          'image/jpeg');
      // Si el navegador produjo WebP, se usa en vez de JPEG.
      expect(
          ImagePolicy.choose([v('image/png', 900), v('image/webp', 80), v('image/jpeg', 100)], hasAlpha: false)
              .mime,
          'image/webp');
    });

    test('con transparencia nunca JPEG', () {
      expect(ImagePolicy.choose([v('image/png', 900), v('image/jpeg', 10)], hasAlpha: true).mime,
          'image/png');
      expect(ImagePolicy.choose([v('image/png', 900), v('image/webp', 100)], hasAlpha: true).mime,
          'image/webp');
    });

    test('si la mejor no cabe en 8 MB se usa otra que sí; si ninguna, null', () {
      final big = ImagePolicy.maxOutputBytes + 1;
      expect(ImagePolicy.chooseWithinLimit([v('image/png', big), v('image/jpeg', 100)], hasAlpha: false)!.mime,
          'image/jpeg');
      expect(ImagePolicy.chooseWithinLimit([v('image/png', big), v('image/jpeg', big)], hasAlpha: false), isNull);
      expect(ImagePolicy.chooseWithinLimit([v('image/png', big), v('image/jpeg', 10)], hasAlpha: true), isNull);
    });

    test('nombre con la extensión del formato final', () {
      expect(ImagePolicy.fileNameFor('Captura ECG.PNG', 'image/jpeg'), 'Captura ECG.jpg');
      expect(ImagePolicy.fileNameFor('', 'image/png'), 'imagen.png');
      expect(ImagePolicy.fileNameFor('foto.heic', 'image/webp'), 'foto.webp');
    });

    test('los GIF se guardan tal cual', () {
      expect(ImagePolicy.keepsOriginal('image/gif'), isTrue);
      expect(ImagePolicy.keepsOriginal('image/png'), isFalse);
    });
  });

  group('Base local', () {
    test('ajustes de imágenes se guardan', () async {
      final db = await RepasaDatabase.open(SqliteTestExecutor.memory());
      expect((await db.settings.media()).maxInputMb, 10);
      await db.settings.saveMedia(const MediaPreferences(maxInputMb: 20));
      expect((await db.settings.media()).maxInputMb, 20);
    });

    test('una versión más nueva que solo agrega deja volver atrás', () async {
      final x = SqliteTestExecutor.memory();
      await Schema.migrate(x);
      Future<void> setMeta(String key, String? value) => value == null
          ? x.execute('DELETE FROM sync_meta WHERE key = ?', [key])
          : x.execute(
              'INSERT INTO sync_meta (key, value) VALUES (?, ?) '
              'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
              [key, value]);
      final newer = '${Schema.latestVersion + 1}';
      await setMeta('schema_version', newer);
      await setMeta(Schema.minReaderKey, '${Schema.latestVersion}');
      await Schema.migrate(x); // compatible: no falla
      await setMeta(Schema.minReaderKey, newer);
      await expectLater(Schema.migrate(x), throwsStateError);
      await setMeta(Schema.minReaderKey, null);
      await expectLater(Schema.migrate(x), throwsStateError);
    });
  });
}
