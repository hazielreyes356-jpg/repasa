import 'dart:typed_data';

import 'package:repasa_core/repasa_core.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

Uint8List _mp3() => Uint8List.fromList([0x49, 0x44, 0x33, 3, 0, 0, 0, 0, 0, 10, ...List.filled(64, 7)]);
Uint8List _png() => Uint8List.fromList(
    [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List.filled(32, 1)]);

void main() {
  group('preferencias (puras)', () {
    test('personalización: valores por defecto, ida y vuelta y datos inválidos', () {
      const d = PersonalizationPreferences();
      expect(d.visualTheme, VisualTheme.district);
      expect(d.tributeName, 'Tributo');
      final p = d.copyWith(
        visualTheme: VisualTheme.classic,
        background: SceneBackground.citadel,
        companion: 'teo',
        accent: AccentColor.gold,
        heartStyle: HeartStyle.flame,
        motion: MotionLevel.reduced,
        particles: false,
        cardStyle: CardStyle.slate,
        sidebarCollapsed: true,
        tributeName: 'Haziel',
      );
      final back = PersonalizationPreferences.fromJson(p.toJson());
      expect(back.toJson(), p.toJson());
      expect(back, p);
      expect(back.hashCode, p.hashCode);
      expect(back == d, isFalse);
      final bad = PersonalizationPreferences.fromJson({
        'visualTheme': 'neón',
        'motion': 42,
        'particles': 'sí',
        'tributeName': '   ',
      });
      expect(bad.visualTheme, VisualTheme.district);
      expect(bad.motion, MotionLevel.full);
      expect(bad.particles, isTrue);
      expect(bad.tributeName, 'Tributo');
    });

    test('acompañantes con aspecto propio: ida y vuelta, límites y datos inválidos', () {
      const d = PersonalizationPreferences();
      expect(d.companionLooks, isEmpty);
      expect(d.toJson().containsKey('companionLooks'), isFalse);
      final p = d
          .withCompanionLook('teo', const CompanionLook(imageId: 'img-1', name: 'Teo'))
          .withCompanionLook('lia', const CompanionLook(bio: 'Mi guía'));
      final back = PersonalizationPreferences.fromJson(p.toJson());
      expect(back, p);
      expect(back.hashCode, p.hashCode);
      expect(back.companionLooks['teo']!.imageId, 'img-1');
      expect(back.companionLooks['lia']!.bio, 'Mi guía');
      expect(back == d, isFalse);
      expect(p.referencedMediaIds, {'img-1'});
      expect(
        p.copyWith(customAvatarId: 'avatar-1').referencedMediaIds,
        {'img-1', 'avatar-1'},
      );
      // Quitar la imagen conserva el resto; un aspecto vacío se elimina.
      final noImage = p.withCompanionLook('teo', p.companionLooks['teo']!.withImage(null));
      expect(noImage.companionLooks['teo'], const CompanionLook(name: 'Teo'));
      expect(noImage.referencedMediaIds, isEmpty);
      expect(p.withCompanionLook('lia', const CompanionLook()).companionLooks.keys, ['teo']);
      expect(p.withCompanionLook('teo', null).companionLooks.keys, ['lia']);
      // Datos inválidos o demasiado largos.
      final bad = PersonalizationPreferences.fromJson({
        'companionLooks': {
          'teo': {'name': 'x' * 100, 'imageId': 5, 'bio': '   '},
          'mara': 'basura',
          'lia': {'name': '  '},
          7: {'name': 'clave no válida'},
        },
      });
      expect(bad.companionLooks.keys, ['teo']);
      expect(bad.companionLooks['teo']!.name, 'x' * CompanionLook.maxName);
      expect(bad.companionLooks['teo']!.imageId, isNull);
      expect(bad.companionLooks['teo']!.bio, isNull);
      expect(PersonalizationPreferences.fromJson({'companionLooks': [1, 2]}).companionLooks,
          isEmpty);
    });

    test('materias: se deducen del nombre y se pueden cambiar', () {
      expect(DeckSubject.guess('URGENCIAS'), DeckSubject.urgencias);
      expect(DeckSubject.guess('Cardiología II'), DeckSubject.cardiologia);
      expect(DeckSubject.guess('Neurología'), DeckSubject.neurologia);
      expect(DeckSubject.guess('Cirugía clínica'), DeckSubject.cirugia);
      expect(DeckSubject.guess('Farmacocinética'), DeckSubject.farmacologia);
      expect(DeckSubject.guess('Biología'), DeckSubject.biologia);
      expect(DeckSubject.guess('Derecho'), DeckSubject.derecho);
      expect(DeckSubject.guess('Historia'), DeckSubject.general);
      // Materias añadidas con los medallones del dueño.
      expect(DeckSubject.guess('OBSTETRICIA'), DeckSubject.obstetricia);
      expect(DeckSubject.guess('Ordi de obstetricia'), DeckSubject.obstetricia);
      expect(DeckSubject.guess('Ginecología'), DeckSubject.ginecologia);
      expect(DeckSubject.guess('Histología'), DeckSubject.histologia);
      expect(DeckSubject.guess('Fisiopatología'), DeckSubject.fisiopatologia);
      expect(DeckSubject.guess('Medicina interna'), DeckSubject.medicinaInterna);
      expect(DeckSubject.guess('Anatomía'), DeckSubject.anatomia);
      var v = const DeckVisuals();
      expect(v.subjectFor('a', 'Derecho'), DeckSubject.derecho);
      v = v.withSubject('a', DeckSubject.cardiologia);
      expect(v.subjectFor('a', 'Derecho'), DeckSubject.cardiologia);
      final back = DeckVisuals.fromJson(v.toJson());
      expect(back.subjectFor('a', 'x'), DeckSubject.cardiologia);
      expect(DeckVisuals.fromJson({'subjects': {'b': 'inventada', 3: 'cirugia'}}).subjects, isEmpty);
      expect(back.withSubject('a', null).subjectFor('a', 'Derecho'), DeckSubject.derecho);
    });

    test('mazos favoritos: se marcan, se guardan y no se pierden al cambiar la materia', () {
      var v = const DeckVisuals().withFavorite('a', true).withFavorite('b', true);
      expect(v.isFavorite('a'), isTrue);
      v = v.withSubject('a', DeckSubject.cirugia).withFavorite('b', false);
      final back = DeckVisuals.fromJson(v.toJson());
      expect(back.favorites, {'a'});
      expect(back.subjects['a'], DeckSubject.cirugia);
      // Datos antiguos (sin favoritos) o raros: se ignoran sin fallar.
      expect(DeckVisuals.fromJson({'subjects': {'x': 'urgencias'}}).favorites, isEmpty);
      expect(DeckVisuals.fromJson({'favorites': [1, '', 'z']}).favorites, {'z'});
      expect(const DeckVisuals().toJson().containsKey('favorites'), isFalse);
    });

    test('música: volúmenes acotados, listas válidas y repetición', () {
      final m = MusicPreferences.fromJson({
        'musicVolume': 3,
        'sfxVolume': -1,
        'repeat': 'one',
        'playlists': [
          {'id': 'p1', 'name': 'Guardia', 'trackIds': ['builtin:lofi-01', 5, '']},
          {'name': 'sin id'},
          'basura',
        ],
        'favorites': ['builtin:lofi-02', 9],
      });
      expect(m.musicVolume, 1.0);
      expect(m.sfxVolume, 0.0);
      expect(m.repeat, MusicRepeatMode.one);
      expect(m.playlists, hasLength(1));
      expect(m.playlists.single.trackIds, ['builtin:lofi-01']);
      expect(m.favorites, ['builtin:lofi-02']);
      final back = MusicPreferences.fromJson(m.toJson());
      expect(back.toJson(), m.toJson());
    });
  });

  group('persistencia', () {
    late TestDevice d;
    setUp(() async => d = await TestDevice.open());

    test('el esquema llega a la versión 8 y una app con el esquema 3 aún la abre', () async {
      expect(Schema.latestVersion, 8);
      final rows = await d.executor.select(
          "SELECT value FROM sync_meta WHERE key = 'schema_version'");
      expect(rows.single['value'], '${Schema.latestVersion}');
      final min = await d.executor.select(
          "SELECT value FROM sync_meta WHERE key = '${Schema.minReaderKey}'");
      expect(min.single['value'], '3');
    });

    test('personalización, música y mazos se guardan y se restauran', () async {
      await d.db.settings.savePersonalization(
          const PersonalizationPreferences(companion: 'mara', accent: AccentColor.fire));
      await d.db.settings.saveMusic(const MusicPreferences(musicVolume: 0.25, shuffle: true));
      await d.db.settings
          .saveDeckVisuals(const DeckVisuals().withSubject('x', DeckSubject.neurologia));
      expect((await d.db.settings.personalization()).companion, 'mara');
      expect((await d.db.settings.personalization()).accent, AccentColor.fire);
      expect((await d.db.settings.music()).musicVolume, 0.25);
      expect((await d.db.settings.music()).shuffle, isTrue);
      expect((await d.db.settings.deckVisuals()).subjects['x'], DeckSubject.neurologia);
    });

    test('biblioteca local: importar, listar, editar, validar y borrar', () async {
      final a = await d.db.localAssets.add(
        kind: LocalAssetKind.audio,
        bytes: _mp3(),
        category: 'anthem',
        fileName: 'mi_himno_autorizado.mp3',
      );
      expect(a.mime, 'audio/mpeg');
      expect(a.title, 'mi himno autorizado');
      final list = await d.db.localAssets.list(kind: LocalAssetKind.audio, category: 'anthem');
      expect(list.single.id, a.id);
      expect(await d.db.localAssets.bytes(a.id), _mp3());
      await d.db.localAssets.update(a.id, title: 'Himno', category: 'mine');
      expect((await d.db.localAssets.byId(a.id))!.category, 'mine');
      await d.db.localAssets.setDuration(a.id, 123000);
      expect((await d.db.localAssets.byId(a.id))!.durationMs, 123000);
      await expectLater(
        d.db.localAssets.add(
            kind: LocalAssetKind.audio, bytes: _png(), category: 'lofi', fileName: 'x.mp3'),
        throwsA(isA<MediaValidationException>()),
      );
      await expectLater(
        d.db.localAssets.add(kind: LocalAssetKind.audio, bytes: _mp3(), category: 'pirata'),
        throwsA(isA<MediaValidationException>()),
      );
      final img = await d.db.localAssets
          .add(kind: LocalAssetKind.image, bytes: _png(), category: 'background');
      expect(img.mime, 'image/png');
      await d.db.localAssets.delete(a.id);
      expect(await d.db.localAssets.byId(a.id), isNull);
      expect(await d.db.localAssets.list(), hasLength(1));
    });

    test('limpiar imágenes sin usar respeta el avatar y los acompañantes', () async {
      final teo = await d.db.media.addImage(_png(), fileName: 'teo.gif');
      final avatar = await d.db.media.addImage(_png(), fileName: 'yo.png');
      final unused = await d.db.media.addImage(_png(), fileName: 'suelta.png');
      await d.db.settings.savePersonalization(const PersonalizationPreferences()
          .copyWith(avatar: 'custom', customAvatarId: avatar.id)
          .withCompanionLook('teo', CompanionLook(imageId: teo.id)));
      expect(await d.db.media.collectGarbage(), 1);
      expect(await d.db.media.bytes(teo.id), _png());
      expect(await d.db.media.bytes(avatar.id), _png());
      expect(await d.db.media.byId(unused.id), isNull);
    });

    test('la biblioteca local no entra en la sincronización ni en las copias', () async {
      await d.db.localAssets.add(kind: LocalAssetKind.audio, bytes: _mp3(), category: 'lofi');
      expect(SyncTables.ordered.map((s) => s.name), isNot(contains('local_assets')));
    });

    test('progreso real por mazo: estudiadas y maduras (con submazos)', () async {
      final root = await d.deck('Medicina');
      final sub = await d.deck('Cardiología', parentId: root.id);
      final n1 = await d.basic(root.id, 'a', '1');
      final n2 = await d.basic(sub.id, 'b', '2');
      await d.basic(sub.id, 'c', '3');
      await d.basic(sub.id, 'e', '4');
      final c1 = (await d.cardsOf(n1.note.id)).single;
      final c2 = (await d.cardsOf(n2.note.id)).single;
      await d.db.reviews.answer(
          cardId: c1.id, rating: ReviewRating.good, scheduler: RepasaScheduler());
      // Una tarjeta en repaso con intervalo de 30 días cuenta como madura.
      final now = d.clock.nowUtc().millisecondsSinceEpoch;
      await d.executor.execute(
          'UPDATE cards SET state = 2, last_review = ?, due = ? WHERE id = ?',
          [now, now + 30 * 86400000, c2.id]);
      final ov = await d.db.decks.overview(
          prefs: const StudyPreferences(), nowUtc: d.clock.nowUtc());
      final r = ov.firstWhere((o) => o.node.deck.id == root.id);
      final s = ov.firstWhere((o) => o.node.deck.id == sub.id);
      expect(r.counts.total, 4);
      expect(r.seen, 2);
      expect(r.mature, 1);
      expect(r.progress, 0.5);
      expect(s.seen, 1);
      expect(s.mastery, closeTo(1 / 3, 1e-9));
    });
  });
}
